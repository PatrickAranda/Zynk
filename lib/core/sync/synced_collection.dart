import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/auth/data/auth_snapshot.dart';
import '../../features/auth/domain/auth_gate.dart';
import '../services/local_store.dart';
import '../services/supabase_service.dart';
import '../widgets/toast.dart';
import 'sync_status.dart';

/// A row that can be cached on the device and synced to a Supabase table.
abstract interface class SyncRecord {
  String get id;

  /// Row for the table in snake_case, without `user_id`.
  Map<String, Object?> toRow();
}

/// Pending local change for one row, waiting to reach Supabase.
enum PendingOp { upsert, delete }

/// Merges the rows Realtime reports with the device's own state.
///
/// Rows with a pending local change keep the local version (it is pushed
/// next); every other row follows the server, including deletions made on
/// another device.
List<Map<String, Object?>> mergeRows({
  required List<Map<String, Object?>> local,
  required List<Map<String, Object?>> remote,
  required Map<String, PendingOp> pending,
}) {
  final localById = {for (final r in local) '${r['id']}': r};
  final result = <String, Map<String, Object?>>{};
  for (final r in remote) {
    final id = '${r['id']}';
    switch (pending[id]) {
      case PendingOp.delete:
        continue;
      case PendingOp.upsert:
        result[id] = localById[id] ?? r;
      case null:
        result[id] = r;
    }
  }
  for (final entry in pending.entries) {
    if (entry.value == PendingOp.upsert && !result.containsKey(entry.key)) {
      final row = localById[entry.key];
      if (row != null) result[entry.key] = row;
    }
  }
  return result.values.toList();
}

/// Offline-first list of rows from one Supabase table.
///
/// * Reads the device cache synchronously, so the UI never waits on the
///   network.
/// * Every change is applied at once (optimistic), saved on the device and
///   queued; the queue is pushed to Supabase whenever it can.
/// * Supabase Realtime keeps Android and Windows in step: a change on one
///   device shows up on the other within seconds.
///
/// In local mode (no Supabase config) it simply stores on the device.
abstract class SyncedCollection<T extends SyncRecord>
    extends Notifier<List<T>> {
  /// Supabase table name.
  String get table;

  /// Column used for `onConflict` when upserting.
  String get conflictTarget => 'id';

  T fromRow(Map<String, Object?> row);

  /// Sort order of [state].
  int compare(T a, T b);

  /// Optional filter for which rows to stream (e.g. recent logs only).
  SupabaseStreamBuilder? streamQuery(SupabaseClient client) => null;

  late String _owner;
  SupabaseClient? _client;
  StreamSubscription<List<Map<String, dynamic>>>? _sub;
  Timer? _reconnectTimer;
  Timer? _retryTimer;
  int _reconnectAttempts = 0;
  int _retryAttempts = 0;
  bool _flushing = false;
  SyncProblem? _warned;

  /// Columns this app writes that the database doesn't have yet (a
  /// migration not applied). They are left out of pushes so everything else
  /// keeps syncing; checked again on every app start.
  final Set<String> _missingColumns = {};

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);
  String get _cacheKey => 'sync.v1.$table.$_owner';
  String get _pendingKey => 'sync.v1.$table.$_owner.pending';

  /// Whether this collection is connected to Supabase.
  bool get isRemote => _client != null;

  @override
  List<T> build() {
    final (gate, userId) = ref.watch(
      authSnapshotProvider.select((s) => (s.gate, s.userId)),
    );
    final client = ref.watch(supabaseClientProvider);
    _owner = userId ?? 'local';
    _client = gate == AuthGate.ready && userId != null ? client : null;
    _warned = null;
    _reconnectAttempts = 0;
    _retryAttempts = 0;
    ref.onDispose(() {
      _sub?.cancel();
      _sub = null;
      _reconnectTimer?.cancel();
      _retryTimer?.cancel();
    });

    final rows = _readCache();
    if (_client != null) {
      Future.microtask(_connect);
    } else {
      Future.microtask(() {
        if (ref.mounted) ref.read(syncStatusProvider.notifier).forget(table);
      });
    }
    return _toItems(rows);
  }

  // --- Public API -------------------------------------------------------------

  T? byId(String id) {
    for (final item in state) {
      if (item.id == id) return item;
    }
    return null;
  }

  /// Creates or replaces [item].
  Future<void> put(T item) async {
    final rows = [
      for (final r in _rows())
        if (r['id'] != item.id) r,
      _withMeta(item.toRow()),
    ];
    await _commit(rows, {item.id: PendingOp.upsert});
  }

  /// Creates or replaces several items at once.
  Future<void> putAll(Iterable<T> items) async {
    final ids = {for (final i in items) i.id};
    if (ids.isEmpty) return;
    final rows = [
      for (final r in _rows())
        if (!ids.contains(r['id'])) r,
      for (final i in items) _withMeta(i.toRow()),
    ];
    await _commit(rows, {for (final id in ids) id: PendingOp.upsert});
  }

  Future<void> delete(String id) async {
    final rows = [
      for (final r in _rows())
        if (r['id'] != id) r,
    ];
    await _commit(rows, {id: PendingOp.delete});
  }

  /// Pushes queued changes now (e.g. when the app comes back online).
  Future<void> flush() => _flush();

  /// Reloads everything from Supabase and pushes queued changes: used when
  /// the app returns to the foreground, since the live connection may have
  /// been dropped while it was in the background.
  Future<void> refresh() async {
    if (_client == null || !ref.mounted) return;
    _reconnectTimer?.cancel();
    await _sub?.cancel();
    _sub = null;
    _reconnectAttempts = 0;
    await _connect();
  }

  // --- Internals --------------------------------------------------------------

  Map<String, Object?> _withMeta(Map<String, Object?> row) => {
    ...row,
    'updated_at': DateTime.now().toUtc().toIso8601String(),
  };

  List<Map<String, Object?>> _rows() => [for (final i in state) i.toRow()];

  List<T> _toItems(List<Map<String, Object?>> rows) {
    final items = <T>[];
    for (final r in rows) {
      try {
        items.add(fromRow(r));
      } catch (e) {
        debugPrint('Skipping unreadable $table row ${r['id']}: $e');
      }
    }
    return items..sort(compare);
  }

  Future<void> _commit(
    List<Map<String, Object?>> rows,
    Map<String, PendingOp> ops,
  ) async {
    state = _toItems(rows);
    await _writeCache(rows);
    final pending = _readPending()..addAll(ops);
    await _writePending(pending);
    _report((s) => s.copyWith(pending: pending.length));
    unawaited(_flush());
  }

  List<Map<String, Object?>> _readCache() {
    final raw = _prefs.getString(_cacheKey);
    if (raw == null) return [];
    try {
      return [
        for (final r in jsonDecode(raw) as List)
          (r as Map).cast<String, Object?>(),
      ];
    } on FormatException {
      return [];
    }
  }

  Future<void> _writeCache(List<Map<String, Object?>> rows) =>
      _prefs.setString(_cacheKey, jsonEncode(rows));

  Map<String, PendingOp> _readPending() {
    final raw = _prefs.getString(_pendingKey);
    if (raw == null) return {};
    try {
      return {
        for (final e in (jsonDecode(raw) as Map).entries)
          '${e.key}': e.value == 'delete' ? PendingOp.delete : PendingOp.upsert,
      };
    } on FormatException {
      return {};
    }
  }

  Future<void> _writePending(Map<String, PendingOp> pending) => pending.isEmpty
      ? _prefs.remove(_pendingKey)
      : _prefs.setString(
          _pendingKey,
          jsonEncode({for (final e in pending.entries) e.key: e.value.name}),
        );

  Future<void> _connect() async {
    final client = _client;
    if (client == null || !ref.mounted || _sub != null) return;
    // Supabase only hands the socket a new token on sign-in or refresh, not
    // after the MFA step, so the socket may still carry the aal1 token that
    // RLS rejects. Give it the current one before subscribing.
    final token = client.auth.currentSession?.accessToken;
    if (token != null) {
      try {
        await client.realtime.setAuth(token);
      } catch (e) {
        debugPrint('$table realtime auth failed: $e');
      }
    }
    if (!ref.mounted || _client != client || _sub != null) return;
    final query =
        streamQuery(client) ?? client.from(table).stream(primaryKey: ['id']);
    _sub = query.listen(_onRemote, onError: _onStreamError);
    _report((s) => s.copyWith(pending: _readPending().length));
    unawaited(_flush());
  }

  void _onStreamError(Object error) {
    debugPrint('$table realtime error: $error');
    _report((s) => s.copyWith(live: false));
    unawaited(_sub?.cancel());
    _sub = null;
    _reconnectTimer?.cancel();
    final seconds = (5 * (1 << _reconnectAttempts.clamp(0, 4))).clamp(5, 60);
    _reconnectAttempts++;
    _reconnectTimer = Timer(Duration(seconds: seconds), () {
      if (ref.mounted) unawaited(_connect());
    });
  }

  Future<void> _onRemote(List<Map<String, dynamic>> remote) async {
    if (!ref.mounted) return;
    _reconnectAttempts = 0;
    final merged = mergeRows(
      local: _rows(),
      remote: [for (final r in remote) r.cast<String, Object?>()],
      pending: _readPending(),
    );
    state = _toItems(merged);
    await _writeCache(merged);
    final pending = _readPending();
    _report(
      (s) => s.copyWith(
        live: true,
        pending: pending.length,
        lastSyncedAt: DateTime.now(),
      ),
    );
    if (pending.isNotEmpty) unawaited(_flush());
  }

  Future<void> _flush() async {
    final client = _client;
    if (client == null || _flushing || !ref.mounted) return;
    _flushing = true;
    final owner = _owner;
    try {
      final pending = _readPending();
      if (pending.isEmpty) return;
      final rowsById = {for (final r in _rows()) '${r['id']}': r};
      final upserts = [
        for (final e in pending.entries)
          if (e.value == PendingOp.upsert && rowsById[e.key] != null)
            {...rowsById[e.key]!, 'user_id': owner},
      ];
      final deletes = [
        for (final e in pending.entries)
          if (e.value == PendingOp.delete) e.key,
      ];
      if (upserts.isNotEmpty) await _upsert(client, upserts);
      if (deletes.isNotEmpty) {
        await client.from(table).delete().inFilter('id', deletes);
      }
      if (!ref.mounted || _owner != owner) return;
      // Drop only what was sent; newer edits made meanwhile stay queued.
      // Upserts whose row vanished locally were dropped from the batch above
      // and are cleared too.
      final now = _readPending();
      for (final e in pending.entries) {
        if (now[e.key] == e.value) now.remove(e.key);
      }
      await _writePending(now);
      _retryTimer?.cancel();
      _retryAttempts = 0;
      if (_warned != null && now.isEmpty) {
        ref.toast.success('${syncTableLabel(table)}: sincronizado');
      }
      if (_missingColumns.isNotEmpty) {
        _reportMissingColumns(now.length);
        return;
      }
      _warned = null;
      _report(
        (s) => s.copyWith(
          pending: now.length,
          clearProblem: true,
          lastSyncedAt: DateTime.now(),
        ),
      );
    } catch (e) {
      debugPrint('$table push failed: $e');
      if (ref.mounted) _onPushFailed(e);
    } finally {
      _flushing = false;
    }
  }

  /// Upserts [rows], dropping columns the database reports as unknown.
  Future<void> _upsert(
    SupabaseClient client,
    List<Map<String, Object?>> rows,
  ) async {
    for (var attempt = 0; ; attempt++) {
      final payload = [
        for (final r in rows)
          {
            for (final e in r.entries)
              if (!_missingColumns.contains(e.key)) e.key: e.value,
          },
      ];
      try {
        await client.from(table).upsert(payload, onConflict: conflictTarget);
        return;
      } on PostgrestException catch (e) {
        final column = missingColumnOf(e);
        if (column == null || attempt >= 8 || column == 'id') rethrow;
        debugPrint('$table has no "$column" column yet; syncing without it');
        _missingColumns.add(column);
      }
    }
  }

  void _reportMissingColumns(int pending) {
    final columns = _missingColumns.join(', ');
    _report(
      (s) => s.copyWith(
        pending: pending,
        problem: SyncProblem.schema,
        detail:
            'Supabase no tiene la columna $columns: se sincroniza lo demás. '
            'Aplica la última migración.',
        lastSyncedAt: DateTime.now(),
      ),
    );
    if (_warned != SyncProblem.schema) {
      _warned = SyncProblem.schema;
      ref.toast.warning(
        '${syncTableLabel(table)}: falta aplicar la última migración de '
        'Supabase ($columns). Lo demás sí se sincroniza.',
      );
    }
  }

  void _onPushFailed(Object error) {
    final problem = classifySyncError(error);
    final detail = describeSyncError(error);
    _report(
      (s) => s.copyWith(
        pending: _readPending().length,
        problem: problem,
        detail: detail,
      ),
    );
    if (_warned != problem) {
      _warned = problem;
      final label = syncTableLabel(table);
      switch (problem) {
        case SyncProblem.offline:
          ref.toast.warning(
            'Sin conexión: guardado en este dispositivo, se sincronizará luego.',
          );
        case SyncProblem.schema:
          ref.toast.error(
            '$label no se sincroniza: falta aplicar la última migración de '
            'Supabase. Revisa Ajustes → Sincronización.',
          );
        case SyncProblem.rejected:
          ref.toast.error(
            '$label no se sincroniza: Supabase rechazó el cambio ($detail).',
          );
      }
    }
    // Keep trying in the background, slower each time (20 s up to 5 min).
    _retryTimer?.cancel();
    final seconds = (20 * (1 << _retryAttempts.clamp(0, 4))).clamp(20, 300);
    _retryAttempts++;
    _retryTimer = Timer(Duration(seconds: seconds), () {
      if (ref.mounted) unawaited(_flush());
    });
  }

  void _report(SyncTableStatus Function(SyncTableStatus) change) {
    if (!ref.mounted || _client == null) return;
    ref.read(syncStatusProvider.notifier).update(table, change);
  }
}

// --- Row helpers shared by the entities ----------------------------------------

/// Parses a timestamptz column into local time.
DateTime? readInstant(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toLocal() : null;

/// Stores a calendar date (no time) as UTC midnight so it lands on the same
/// day on every device, whatever its time zone.
String writeDateOnly(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).toIso8601String();

/// Reads a date written by [writeDateOnly] back as a local calendar date.
DateTime? readDateOnly(Object? value) {
  if (value is! String) return null;
  final t = DateTime.tryParse(value)?.toUtc();
  return t == null ? null : DateTime(t.year, t.month, t.day);
}

/// 'HH:MM[:SS]' -> TimeOfDay.
TimeOfDay? readTime(Object? value) {
  if (value is! String) return null;
  final parts = value.split(':');
  if (parts.length < 2) return null;
  final h = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  if (h == null || m == null || h > 23 || m > 59) return null;
  return TimeOfDay(hour: h, minute: m);
}

/// TimeOfDay -> 'HH:MM'.
String writeTime(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

List<int> readIntList(Object? value) => [
  for (final v in (value is List ? value : const []))
    if (v is num) v.toInt() else if (int.tryParse('$v') case final int i) i,
];

List<String> readStringList(Object? value) => [
  for (final v in (value is List ? value : const [])) '$v',
];
