import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/user_avatar.dart';
import '../profile_controller.dart';

/// Large avatar with a camera badge: pick from gallery/files, take a photo
/// (Android) or remove the uploaded photo.
class AvatarPicker extends ConsumerWidget {
  const AvatarPicker({super.key, this.radius = 48, this.nameOverride});

  final double radius;

  /// Name used for initials while it is still being typed.
  final String? nameOverride;

  Future<void> _pick(
    BuildContext context,
    WidgetRef ref,
    ImageSource source,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final file = await ImagePicker().pickImage(source: source);
      if (file == null) return;
      await ref
          .read(profileControllerProvider.notifier)
          .setAvatar(await file.readAsBytes());
    } catch (e) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No se pudo cargar la foto.')),
      );
    }
  }

  Future<void> _openMenu(BuildContext context, WidgetRef ref) async {
    final picker = ImagePicker();
    final canCamera = picker.supportsImageSource(ImageSource.camera);
    final hasPhoto = ref.read(profileControllerProvider).avatarBytes != null;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Elegir una foto'),
              onTap: () => Navigator.pop(context, 'gallery'),
            ),
            if (canCamera)
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Tomar una foto'),
                onTap: () => Navigator.pop(context, 'camera'),
              ),
            if (hasPhoto)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Quitar foto'),
                onTap: () => Navigator.pop(context, 'remove'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    switch (choice) {
      case 'gallery':
        await _pick(context, ref, ImageSource.gallery);
      case 'camera':
        await _pick(context, ref, ImageSource.camera);
      case 'remove':
        await ref.read(profileControllerProvider.notifier).removeAvatar();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(profileControllerProvider);
    final scheme = Theme.of(context).colorScheme;
    final name = nameOverride?.trim().isNotEmpty == true
        ? nameOverride!
        : state.displayName;

    return Semantics(
      button: true,
      label: 'Cambiar foto de perfil',
      child: GestureDetector(
        onTap: () => _openMenu(context, ref),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            UserAvatar(
              name: name,
              bytes: state.avatarBytes,
              url: state.googleAvatarUrl,
              radius: radius,
              ring: true,
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Material(
                color: scheme.primary,
                shape: CircleBorder(
                  side: BorderSide(color: scheme.surface, width: 3),
                ),
                child: Padding(
                  padding: EdgeInsets.all(radius * 0.14),
                  child: Icon(
                    Icons.photo_camera,
                    size: radius * 0.34,
                    color: scheme.onPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
