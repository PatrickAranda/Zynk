import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

/// Circular profile photo with graceful fallbacks: uploaded photo, then the
/// Google photo, then initials on a gradient.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.bytes,
    this.url,
    this.radius = 24,
    this.ring = false,
  });

  final String name;
  final Uint8List? bytes;
  final String? url;
  final double radius;

  /// Draws a palette-colored ring around the photo.
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final image = bytes != null
        ? MemoryImage(bytes!)
        : url != null
        ? NetworkImage(url!) as ImageProvider
        : null;

    final avatar = AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: Container(
        key: ValueKey(bytes?.hashCode ?? url ?? name),
        width: radius * 2,
        height: radius * 2,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [scheme.primaryContainer, scheme.tertiaryContainer],
          ),
          image: image == null
              ? null
              : DecorationImage(
                  image: image,
                  fit: BoxFit.cover,
                  onError: (_, _) {},
                ),
        ),
        alignment: Alignment.center,
        child: image == null && name.trim().isEmpty
            ? Icon(
                Icons.person,
                size: radius * 1.1,
                color: scheme.onPrimaryContainer,
              )
            : image == null
            ? Text(
                initialsOf(name),
                style: TextStyle(
                  fontSize: radius * 0.75,
                  fontWeight: FontWeight.w700,
                  color: scheme.onPrimaryContainer,
                ),
              )
            : null,
      ),
    );

    if (!ring) return avatar;
    return Container(
      padding: EdgeInsets.all(radius * 0.08),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: SweepGradient(
          colors: [scheme.primary, scheme.tertiary, scheme.primary],
        ),
      ),
      child: Container(
        padding: EdgeInsets.all(radius * 0.06),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: scheme.surface,
        ),
        child: avatar,
      ),
    );
  }
}

/// Up to two initials from a name ("Patrick Rodríguez" -> "PR").
String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  if (parts.isEmpty) return '?';
  final letters = parts.take(2).map((p) => p.characters.first.toUpperCase());
  return letters.join();
}
