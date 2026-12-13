import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/platform_info.dart';
import '../../../core/sync/synced_collection.dart';
import '../domain/supplement.dart';

/// Supplements and medication (`supplements` table), synced with Realtime.
class SupplementsController extends SyncedCollection<Supplement> {
  @override
  String get table => 'supplements';

  @override
  Supplement fromRow(Map<String, Object?> row) => Supplement.fromRow(row);

  @override
  int compare(Supplement a, Supplement b) {
    if (a.archived != b.archived) return a.archived ? 1 : -1;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }
}

final supplementsProvider =
    NotifierProvider<SupplementsController, List<Supplement>>(
      SupplementsController.new,
    );

/// Dose history of the last weeks (`supplement_logs`), synced with Realtime.
class SupplementLogsController extends SyncedCollection<SupplementLog> {
  static const window = Duration(days: 35);

  @override
  String get table => 'supplement_logs';

  @override
  SupplementLog fromRow(Map<String, Object?> row) => SupplementLog.fromRow(row);

  @override
  int compare(SupplementLog a, SupplementLog b) =>
      a.scheduledAt.compareTo(b.scheduledAt);

  @override
  SupabaseStreamBuilder? streamQuery(SupabaseClient client) => client
      .from(table)
      .stream(primaryKey: ['id'])
      .gte(
        'scheduled_at',
        DateTime.now().subtract(window).toUtc().toIso8601String(),
      );

  SupplementLog? logFor(String supplementId, DateTime scheduledAt) {
    for (final l in state) {
      if (l.supplementId == supplementId &&
          l.scheduledAt.isAtSameMomentAs(scheduledAt)) {
        return l;
      }
    }
    return null;
  }

  /// Records [status] for one dose; also updates the supplement's stock.
  Future<void> mark(
    Supplement supplement,
    DateTime scheduledAt,
    DoseStatus? status,
  ) async {
    final previous = logFor(supplement.id, scheduledAt);
    final id = SupplementLog.idFor(supplement.id, scheduledAt);
    if (status == null) {
      if (previous != null) await delete(id);
    } else {
      await put(
        SupplementLog(
          id: id,
          supplementId: supplement.id,
          scheduledAt: scheduledAt,
          status: status,
          takenAt: status == DoseStatus.taken ? DateTime.now() : null,
          deviceOrigin: ref.read(deviceOriginProvider),
        ),
      );
    }

    // Stock follows taken doses only.
    final wasTaken = previous?.status == DoseStatus.taken;
    final isTaken = status == DoseStatus.taken;
    final stock = supplement.stock;
    if (stock != null && wasTaken != isTaken) {
      final step = supplement.amount ?? 1;
      final next = (isTaken ? stock - step : stock + step).clamp(
        0.0,
        double.infinity,
      );
      final current =
          ref.read(supplementsProvider.notifier).byId(supplement.id) ??
          supplement;
      await ref
          .read(supplementsProvider.notifier)
          .put(current.copyWith(stock: next));
    }
  }
}

final supplementLogsProvider =
    NotifierProvider<SupplementLogsController, List<SupplementLog>>(
      SupplementLogsController.new,
    );
