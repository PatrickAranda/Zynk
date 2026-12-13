import 'package:flutter_test/flutter_test.dart';
import 'package:zynk/core/utils/date_format.dart';

void main() {
  test('parseDmy accepts real dates and rejects impossible ones', () {
    expect(EsDate.parseDmy('30/04/1998'), DateTime(1998, 4, 30));
    expect(EsDate.parseDmy('1-2-2000'), DateTime(2000, 2, 1));
    expect(EsDate.parseDmy('31/02/2000'), isNull);
    expect(EsDate.parseDmy('29/02/2001'), isNull);
    expect(EsDate.parseDmy('1998/04/30'), isNull);
    expect(EsDate.parseDmy('01/01/2030', last: DateTime(2026, 12, 13)), isNull);
    expect(EsDate.dmy(DateTime(1998, 4, 3)), '03/04/1998');
  });

  test('weekday labels are unambiguous', () {
    expect(EsDate.weekdayShort, ['Lu', 'Ma', 'Mi', 'Ju', 'Vi', 'Sá', 'Do']);
  });
}
