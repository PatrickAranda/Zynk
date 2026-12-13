import 'package:flutter_test/flutter_test.dart';
import 'package:zynk/core/sync/synced_collection.dart';

void main() {
  Map<String, Object?> row(String id, String title) => {
    'id': id,
    'title': title,
  };

  test('rows follow the server unless they have a pending local change', () {
    final merged = mergeRows(
      local: [row('a', 'local A'), row('b', 'local B'), row('c', 'new C')],
      remote: [row('a', 'server A'), row('b', 'server B')],
      pending: {'b': PendingOp.upsert, 'c': PendingOp.upsert},
    );
    final byId = {for (final r in merged) r['id']: r['title']};
    expect(byId, {'a': 'server A', 'b': 'local B', 'c': 'new C'});
  });

  test('deletions on another device remove the row; local deletes win', () {
    final merged = mergeRows(
      local: [row('a', 'A'), row('b', 'B')],
      remote: [row('b', 'B'), row('x', 'X')],
      pending: {'x': PendingOp.delete},
    );
    expect(merged.map((r) => r['id']), ['b']);
  });
}
