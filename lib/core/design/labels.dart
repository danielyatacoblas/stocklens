import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Human names for detector labels shown to store staff.
String productName(String label, {int count = 2}) {
  final names = <String, (String, String)>{
    'bottle': ('Bottle', 'Bottles'),
    'cup': ('Cup', 'Cups'),
    'wine glass': ('Wine glass', 'Wine glasses'),
    'bowl': ('Bowl', 'Bowls'),
    'banana': ('Banana', 'Bananas'),
    'apple': ('Apple', 'Apples'),
    'orange': ('Orange', 'Oranges'),
    'broccoli': ('Broccoli', 'Broccoli'),
    'carrot': ('Carrot', 'Carrots'),
    'vase': ('Vase', 'Vases'),
    'clock': ('Clock', 'Clocks'),
    'book': ('Book', 'Books'),
  };
  final n = names[label];
  if (n == null) {
    return label.isEmpty ? label : label[0].toUpperCase() + label.substring(1);
  }
  return count == 1 ? n.$1 : n.$2;
}

/// Stable, pleasant color per label (fixed palette for common products,
/// hashed hue for the rest).
Color labelColor(String label) {
  const fixed = <String, Color>{
    'bottle': Color(0xFF0E9AA7),
    'cup': Color(0xFF3E7BFA),
    'wine glass': Color(0xFF8B5CF6),
    'bowl': Color(0xFFFF8A3D),
    'banana': Color(0xFFFFC83D),
    'apple': Color(0xFFE5484D),
    'orange': Color(0xFFFF9F1C),
    'broccoli': Color(0xFF1F9D6B),
    'carrot': Color(0xFFF97316),
    'vase': Color(0xFFDB2777),
    'clock': Color(0xFF64748B),
    'book': Color(0xFF7C3AED),
    'person': Brand.inkSoft,
  };
  final f = fixed[label];
  if (f != null) return f;
  final hue =
      (label.codeUnits.fold(7, (a, b) => (a * 31 + b) & 0x7fffffff) % 360)
          .toDouble();
  return HSLColor.fromAHSL(1, hue, 0.62, 0.5).toColor();
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
const monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// "Today", "Yesterday" or "Mon 3 Dec"-style short date.
String relativeDay(DateTime t, DateTime now) {
  final d = DateTime(t.year, t.month, t.day);
  final n = DateTime(now.year, now.month, now.day);
  final diff = n.difference(d).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return '${t.day} ${_months[t.month - 1]}';
}

/// "1 h 12 min", "8 min", "45 s".
String humanDuration(Duration d) {
  if (d.inHours > 0) return '${d.inHours} h ${d.inMinutes % 60} min';
  if (d.inMinutes > 0) return '${d.inMinutes} min';
  return '${d.inSeconds} s';
}
