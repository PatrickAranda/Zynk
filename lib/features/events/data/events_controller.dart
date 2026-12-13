import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sync/synced_collection.dart';
import '../domain/planned_event.dart';

/// Events created in Zynk (`calendar_events` table), synced with Realtime.
class EventsController extends SyncedCollection<PlannedEvent> {
  @override
  String get table => 'calendar_events';

  @override
  PlannedEvent fromRow(Map<String, Object?> row) => PlannedEvent.fromRow(row);

  @override
  int compare(PlannedEvent a, PlannedEvent b) => a.start.compareTo(b.start);

  Future<void> toggleChecklist(PlannedEvent event, int index) {
    final list = [...event.checklist];
    final c = list[index];
    list[index] = ChecklistItem(title: c.title, done: !c.done);
    return put(event.copyWith(checklist: list));
  }
}

final eventsProvider = NotifierProvider<EventsController, List<PlannedEvent>>(
  EventsController.new,
);
