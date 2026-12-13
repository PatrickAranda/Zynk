import 'package:material_ui/material_ui.dart';

/// Icons the user can pick for a task, event or supplement. Stored by key
/// (`icon` column) so every device draws the same one; a value starting
/// with `emoji:` holds an emoji instead.
abstract final class ItemIcons {
  static const Map<String, IconData> catalog = {
    'check': Icons.check_circle_outline,
    'star': Icons.star_outline,
    'flag': Icons.flag_outlined,
    'bolt': Icons.bolt_outlined,
    'work': Icons.work_outline,
    'school': Icons.school_outlined,
    'book': Icons.menu_book_outlined,
    'code': Icons.code,
    'call': Icons.call_outlined,
    'mail': Icons.mail_outline,
    'cart': Icons.shopping_cart_outlined,
    'money': Icons.payments_outlined,
    'home': Icons.home_outlined,
    'clean': Icons.cleaning_services_outlined,
    'plant': Icons.local_florist_outlined,
    'pet': Icons.pets_outlined,
    'car': Icons.directions_car_outlined,
    'flight': Icons.flight_takeoff,
    'gym': Icons.fitness_center,
    'run': Icons.directions_run,
    'bike': Icons.directions_bike,
    'swim': Icons.pool,
    'yoga': Icons.self_improvement,
    'heart': Icons.favorite_outline,
    'pill': Icons.medication_outlined,
    'liquid': Icons.medication_liquid_outlined,
    'vaccine': Icons.vaccines_outlined,
    'water': Icons.water_drop_outlined,
    'food': Icons.restaurant_outlined,
    'coffee': Icons.coffee_outlined,
    'sleep': Icons.bedtime_outlined,
    'doctor': Icons.medical_services_outlined,
    'cake': Icons.cake_outlined,
    'party': Icons.celebration_outlined,
    'music': Icons.music_note_outlined,
    'movie': Icons.movie_outlined,
    'game': Icons.sports_esports_outlined,
    'people': Icons.groups_outlined,
    'idea': Icons.lightbulb_outline,
    'pin': Icons.place_outlined,
  };

  static const emojiPrefix = 'emoji:';

  /// Quick emoji picks shown next to the icons.
  static const emojis = [
    '🔥',
    '💪',
    '📚',
    '💊',
    '🧠',
    '🎯',
    '💼',
    '🏠',
    '🛒',
    '🎉',
    '❤️',
    '🌱',
    '☕',
    '🎓',
    '✈️',
    '⚽',
  ];

  static IconData? iconFor(String? key) => key == null ? null : catalog[key];

  static String? emojiFor(String? key) =>
      key != null && key.startsWith(emojiPrefix)
      ? key.substring(emojiPrefix.length)
      : null;
}

/// Colors offered for items (stored as `#AARRGGBB` in the `color` column).
abstract final class ItemColors {
  static const palette = [
    Color(0xFF3F51B5),
    Color(0xFF1E88E5),
    Color(0xFF00897B),
    Color(0xFF43A047),
    Color(0xFFF9A825),
    Color(0xFFF2994A),
    Color(0xFFE53935),
    Color(0xFFD81B60),
    Color(0xFF8E24AA),
    Color(0xFF6D4C41),
    Color(0xFF546E7A),
  ];

  static String toHex(Color c) =>
      '#${c.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';

  static Color? parse(String? hex) {
    if (hex == null || !hex.startsWith('#')) return null;
    final v = hex.substring(1);
    final value = int.tryParse(v.length == 6 ? 'FF$v' : v, radix: 16);
    return value == null ? null : Color(value);
  }
}

/// Icon, color and optional photo shared by tasks, events and supplements.
@immutable
class ItemLook {
  const ItemLook({this.icon, this.color, this.photoPath});

  /// Catalog key or `emoji:<char>`.
  final String? icon;

  /// `#AARRGGBB`.
  final String? color;

  /// Object path in the `attachments` bucket (`<user_id>/<id>.png`), or
  /// `local/<id>.png` in local mode.
  final String? photoPath;

  Color? get colorValue => ItemColors.parse(color);

  ItemLook copyWith({
    String? icon,
    String? color,
    String? photoPath,
    bool clearPhoto = false,
    bool clearIcon = false,
  }) => ItemLook(
    icon: clearIcon ? null : icon ?? this.icon,
    color: color ?? this.color,
    photoPath: clearPhoto ? null : photoPath ?? this.photoPath,
  );

  Map<String, Object?> toRow() => {
    'icon': icon,
    'color': color,
    'photo_path': photoPath,
  };

  factory ItemLook.fromRow(Map<String, Object?> row) => ItemLook(
    icon: row['icon'] as String?,
    color: row['color'] as String?,
    photoPath: row['photo_path'] as String?,
  );

  @override
  bool operator ==(Object other) =>
      other is ItemLook &&
      other.icon == icon &&
      other.color == color &&
      other.photoPath == photoPath;

  @override
  int get hashCode => Object.hash(icon, color, photoPath);
}

/// Rounded badge with the item's emoji or icon in its color.
class ItemBadge extends StatelessWidget {
  const ItemBadge({
    super.key,
    required this.look,
    required this.fallbackIcon,
    required this.fallbackColor,
    this.size = 40,
    this.done = false,
  });

  final ItemLook look;
  final IconData fallbackIcon;
  final Color fallbackColor;
  final double size;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final color = look.colorValue ?? fallbackColor;
    final emoji = ItemIcons.emojiFor(look.icon);
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: done ? 0.45 : 1,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(size * 0.32),
        ),
        child: emoji != null
            ? Text(emoji, style: TextStyle(fontSize: size * 0.5))
            : Icon(
                ItemIcons.iconFor(look.icon) ?? fallbackIcon,
                color: color,
                size: size * 0.55,
              ),
      ),
    );
  }
}
