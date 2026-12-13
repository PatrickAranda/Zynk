/// Minimal iCalendar (RFC 5545) reader for `VEVENT`s: enough to import a
/// calendar exported from Windows Calendar, Outlook or Google Calendar.
///
/// Handles line unfolding, escaped text, UTC (`Z`), floating and `TZID`
/// times (read as local time) and all-day `VALUE=DATE` events. Recurrence
/// rules are not expanded: only the first occurrence is kept.
library;

/// One parsed `VEVENT`.
class IcsEvent {
  const IcsEvent({
    required this.uid,
    required this.summary,
    required this.start,
    required this.end,
    required this.allDay,
    this.location,
  });

  final String uid;
  final String summary;
  final DateTime start;
  final DateTime end;
  final bool allDay;
  final String? location;
}

/// Parsed calendar: its display name (`X-WR-CALNAME`) and events.
class IcsCalendar {
  const IcsCalendar({this.name, required this.events});

  final String? name;
  final List<IcsEvent> events;
}

IcsCalendar parseIcs(String source) {
  final lines = _unfold(source);
  final events = <IcsEvent>[];
  String? calName;
  Map<String, _Prop>? current;

  for (final line in lines) {
    final prop = _Prop.parse(line);
    if (prop == null) continue;
    if (prop.name == 'BEGIN' && prop.value == 'VEVENT') {
      current = {};
    } else if (prop.name == 'END' && prop.value == 'VEVENT') {
      final event = current == null ? null : _toEvent(current, events.length);
      if (event != null) events.add(event);
      current = null;
    } else if (current != null) {
      current.putIfAbsent(prop.name, () => prop);
    } else if (prop.name == 'X-WR-CALNAME') {
      calName = _unescape(prop.value);
    }
  }
  return IcsCalendar(name: calName, events: events);
}

IcsEvent? _toEvent(Map<String, _Prop> props, int index) {
  final startProp = props['DTSTART'];
  if (startProp == null) return null;
  final start = _parseDate(startProp);
  if (start == null) return null;
  final allDay =
      startProp.params['VALUE'] == 'DATE' || !startProp.value.contains('T');

  DateTime? end;
  final endProp = props['DTEND'];
  if (endProp != null) end = _parseDate(endProp);
  end ??= _parseDuration(props['DURATION']?.value) != null
      ? start.add(_parseDuration(props['DURATION']!.value)!)
      : null;
  end ??= allDay
      ? start.add(const Duration(days: 1))
      : start.add(const Duration(hours: 1));

  return IcsEvent(
    uid: props['UID']?.value ?? 'ics-$index-${start.millisecondsSinceEpoch}',
    summary: _unescape(props['SUMMARY']?.value ?? '').trim().isEmpty
        ? '(Sin título)'
        : _unescape(props['SUMMARY']!.value).trim(),
    start: start,
    end: end,
    allDay: allDay,
    location: props['LOCATION'] == null || props['LOCATION']!.value.isEmpty
        ? null
        : _unescape(props['LOCATION']!.value),
  );
}

List<String> _unfold(String source) {
  final raw = source
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .split('\n');
  final out = <String>[];
  for (final line in raw) {
    if ((line.startsWith(' ') || line.startsWith('\t')) && out.isNotEmpty) {
      out[out.length - 1] += line.substring(1);
    } else if (line.isNotEmpty) {
      out.add(line);
    }
  }
  return out;
}

DateTime? _parseDate(_Prop prop) {
  final v = prop.value.trim();
  final m = RegExp(r'^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})?(Z)?)?$')
      .firstMatch(v);
  if (m == null) return null;
  int g(int i) => int.parse(m.group(i) ?? '0');
  if (m.group(4) == null) return DateTime(g(1), g(2), g(3));
  if (m.group(7) == 'Z') {
    return DateTime.utc(g(1), g(2), g(3), g(4), g(5), g(6)).toLocal();
  }
  // Floating or TZID time: treated as the device's local time.
  return DateTime(g(1), g(2), g(3), g(4), g(5), g(6));
}

Duration? _parseDuration(String? value) {
  if (value == null) return null;
  final m = RegExp(
    r'^[+]?P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$',
  ).firstMatch(value.trim());
  if (m == null) return null;
  int g(int i) => int.tryParse(m.group(i) ?? '') ?? 0;
  return Duration(
    days: g(1) * 7 + g(2),
    hours: g(3),
    minutes: g(4),
    seconds: g(5),
  );
}

String _unescape(String v) => v
    .replaceAll(r'\n', '\n')
    .replaceAll(r'\N', '\n')
    .replaceAll(r'\,', ',')
    .replaceAll(r'\;', ';')
    .replaceAll(r'\\', r'\');

class _Prop {
  const _Prop(this.name, this.params, this.value);

  final String name;
  final Map<String, String> params;
  final String value;

  static _Prop? parse(String line) {
    // The value starts at the first ':' outside a quoted parameter value.
    var inQuotes = false;
    var colon = -1;
    for (var i = 0; i < line.length; i++) {
      final c = line[i];
      if (c == '"') inQuotes = !inQuotes;
      if (c == ':' && !inQuotes) {
        colon = i;
        break;
      }
    }
    if (colon <= 0) return null;
    final head = line.substring(0, colon).split(';');
    final params = <String, String>{};
    for (final p in head.skip(1)) {
      final eq = p.indexOf('=');
      if (eq > 0) {
        params[p.substring(0, eq).toUpperCase()] = p
            .substring(eq + 1)
            .replaceAll('"', '');
      }
    }
    return _Prop(head.first.toUpperCase(), params, line.substring(colon + 1));
  }
}
