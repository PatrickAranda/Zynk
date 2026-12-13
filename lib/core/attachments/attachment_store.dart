import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/auth/data/auth_snapshot.dart';
import '../../features/auth/domain/auth_gate.dart';
import '../services/local_store.dart';
import '../services/supabase_service.dart';
import '../utils/ids.dart';
import '../utils/image_resize.dart';

/// Photos attached to tasks, events and supplements.
///
/// A photo is resized, written to the device right away and uploaded to the
/// private `attachments` bucket in the background (retried later if the
/// device is offline). Other devices download it the first time they show
/// it and keep a copy.
class AttachmentStore {
  AttachmentStore(
    this._client,
    this._prefs, {
    required this.owner,
    Future<Directory> Function()? baseDir,
  }) : _baseDir = baseDir ?? getApplicationSupportDirectory;

  static const bucket = 'attachments';
  static const _pendingKey = 'attachments.pending.v1';

  final SupabaseClient? _client;
  final SharedPreferences _prefs;
  final Future<Directory> Function() _baseDir;

  /// Auth user id, or `local`.
  final String owner;

  Future<File> _fileFor(String path) async {
    final dir = await _baseDir();
    final safe = path.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return File(
      '${dir.path}${Platform.pathSeparator}attachments'
      '${Platform.pathSeparator}$safe',
    );
  }

  /// Resizes [raw], stores it on the device and starts the upload.
  /// Returns the path to save in the item's `photo_path`.
  Future<String> add(Uint8List raw) async {
    final png = await resizeToPng(raw, maxSide: 1280);
    final path = '$owner/${newUuid()}.png';
    final file = await _fileFor(path);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(png, flush: true);
    if (_client != null) {
      await _markPending(path, true);
      unawaited(_upload(path, png));
    }
    return path;
  }

  /// Photo bytes from the device, downloading them if needed.
  Future<Uint8List?> read(String path) async {
    final file = await _fileFor(path);
    if (await file.exists()) return file.readAsBytes();
    final client = _client;
    if (client == null) return null;
    final bytes = await client.storage.from(bucket).download(path);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
    return bytes;
  }

  /// Deletes the photo locally and in Supabase (best effort).
  Future<void> remove(String path) async {
    try {
      final file = await _fileFor(path);
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // Leftover cache files only cost space.
    }
    await _markPending(path, false);
    final client = _client;
    if (client == null || !path.startsWith('$owner/')) return;
    try {
      await client.storage.from(bucket).remove([path]);
    } catch (e) {
      debugPrint('Attachment delete failed: $e');
    }
  }

  /// Retries uploads that could not finish earlier.
  Future<void> retryPending() async {
    if (_client == null) return;
    for (final path in _prefs.getStringList(_pendingKey) ?? const <String>[]) {
      if (!path.startsWith('$owner/')) continue;
      final file = await _fileFor(path);
      if (!await file.exists()) {
        await _markPending(path, false);
        continue;
      }
      await _upload(path, await file.readAsBytes());
    }
  }

  Future<void> _upload(String path, Uint8List png) async {
    try {
      await _client!.storage
          .from(bucket)
          .uploadBinary(
            path,
            png,
            fileOptions: const FileOptions(
              contentType: 'image/png',
              upsert: true,
            ),
          );
      await _markPending(path, false);
    } catch (e) {
      debugPrint('Attachment upload failed (will retry): $e');
    }
  }

  Future<void> _markPending(String path, bool pending) async {
    final list = {...?_prefs.getStringList(_pendingKey)};
    pending ? list.add(path) : list.remove(path);
    await _prefs.setStringList(_pendingKey, list.toList());
  }
}

final attachmentStoreProvider = Provider<AttachmentStore>((ref) {
  final snap = ref.watch(authSnapshotProvider);
  final ready = snap.gate == AuthGate.ready && snap.userId != null;
  final store = AttachmentStore(
    ready ? ref.watch(supabaseClientProvider) : null,
    ref.watch(sharedPreferencesProvider),
    owner: snap.userId ?? 'local',
  );
  if (ready) Future.microtask(store.retryPending);
  return store;
});

/// Bytes of one attached photo, cached for the session.
final attachmentBytesProvider = FutureProvider.family<Uint8List?, String>(
  (ref, path) => ref.watch(attachmentStoreProvider).read(path),
);
