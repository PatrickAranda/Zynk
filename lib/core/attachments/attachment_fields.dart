import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/toast.dart';
import 'attachment_store.dart';
import 'item_style.dart';

/// Icon + color picker for an item, with a live preview badge.
class ItemLookPicker extends StatelessWidget {
  const ItemLookPicker({
    super.key,
    required this.look,
    required this.fallbackIcon,
    required this.fallbackColor,
    required this.onChanged,
  });

  final ItemLook look;
  final IconData fallbackIcon;
  final Color fallbackColor;
  final ValueChanged<ItemLook> onChanged;

  Future<void> _pickIcon(BuildContext context) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _IconSheet(selected: look.icon),
    );
    if (picked != null) onChanged(look.copyWith(icon: picked));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Tooltip(
          message: 'Cambiar icono',
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => _pickIcon(context),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                ItemBadge(
                  look: look,
                  fallbackIcon: fallbackIcon,
                  fallbackColor: fallbackColor,
                  size: 56,
                ),
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: CircleAvatar(
                    radius: 11,
                    backgroundColor: scheme.primary,
                    child: Icon(Icons.edit, size: 13, color: scheme.onPrimary),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in ItemColors.palette)
                _ColorDot(
                  color: c,
                  selected: look.color == ItemColors.toHex(c),
                  onTap: () =>
                      onChanged(look.copyWith(color: ItemColors.toHex(c))),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      label: 'Color',
      child: InkResponse(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected
                  ? Theme.of(context).colorScheme.onSurface
                  : Colors.transparent,
              width: 3,
            ),
          ),
          child: selected
              ? const Icon(Icons.check, size: 16, color: Colors.white)
              : null,
        ),
      ),
    );
  }
}

class _IconSheet extends StatefulWidget {
  const _IconSheet({this.selected});

  final String? selected;

  @override
  State<_IconSheet> createState() => _IconSheetState();
}

class _IconSheetState extends State<_IconSheet> {
  final _emoji = TextEditingController();

  @override
  void dispose() {
    _emoji.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget cell(String value, Widget child) {
      final selected = widget.selected == value;
      return InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.pop(context, value),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? scheme.primaryContainer
                : scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(14),
          ),
          child: child,
        ),
      );
    }

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.75,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              Text(
                'Elige un icono',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              GridView.extent(
                maxCrossAxisExtent: 56,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final e in ItemIcons.catalog.entries)
                    cell(e.key, Icon(e.value)),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'O un emoji',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              GridView.extent(
                maxCrossAxisExtent: 56,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final e in ItemIcons.emojis)
                    cell(
                      '${ItemIcons.emojiPrefix}$e',
                      Text(e, style: const TextStyle(fontSize: 24)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _emoji,
                maxLength: 8,
                decoration: InputDecoration(
                  labelText: 'Escribe tu propio emoji',
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.check),
                    onPressed: () {
                      final v = _emoji.text.trim();
                      if (v.isNotEmpty) {
                        Navigator.pop(context, '${ItemIcons.emojiPrefix}$v');
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Attach / preview / remove a photo for an item.
class PhotoAttachmentField extends ConsumerStatefulWidget {
  const PhotoAttachmentField({
    super.key,
    required this.path,
    required this.onChanged,
  });

  final String? path;

  /// Called with the new photo path, or null when removed.
  final ValueChanged<String?> onChanged;

  @override
  ConsumerState<PhotoAttachmentField> createState() =>
      _PhotoAttachmentFieldState();
}

class _PhotoAttachmentFieldState extends ConsumerState<PhotoAttachmentField> {
  bool _busy = false;

  Future<void> _pick(ImageSource source) async {
    setState(() => _busy = true);
    try {
      final file = await ImagePicker().pickImage(source: source);
      if (file == null) return;
      final path = await ref
          .read(attachmentStoreProvider)
          .add(await file.readAsBytes());
      widget.onChanged(path);
      ref.toast.success('Foto adjuntada');
    } catch (e) {
      debugPrint('Photo pick failed: $e');
      ref.toast.error('No se pudo adjuntar la foto.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final path = widget.path;
    final canCamera = ImagePicker().supportsImageSource(ImageSource.camera);
    if (path == null) {
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _pick(ImageSource.gallery),
            icon: _busy
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.add_photo_alternate_outlined),
            label: const Text('Adjuntar foto'),
          ),
          if (canCamera)
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _pick(ImageSource.camera),
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('Cámara'),
            ),
        ],
      );
    }
    return Stack(
      children: [
        ItemPhoto(path: path, height: 160),
        Positioned(
          top: 8,
          right: 8,
          child: IconButton.filledTonal(
            tooltip: 'Quitar foto',
            icon: const Icon(Icons.close),
            onPressed: () {
              widget.onChanged(null);
              ref.toast.info('Foto quitada');
            },
          ),
        ),
      ],
    );
  }
}

/// Shows an attached photo (downloads it on first use).
class ItemPhoto extends ConsumerWidget {
  const ItemPhoto({super.key, required this.path, this.height = 180});

  final String path;
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(attachmentBytesProvider(path));
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: switch (bytes) {
          AsyncData(value: final b?) => GestureDetector(
            onTap: () => showDialog<void>(
              context: context,
              builder: (context) => Dialog(
                clipBehavior: Clip.antiAlias,
                child: InteractiveViewer(child: Image.memory(b)),
              ),
            ),
            child: Image.memory(b, fit: BoxFit.cover),
          ),
          AsyncLoading() => ColoredBox(
            color: scheme.surfaceContainerHighest,
            child: const Center(child: CircularProgressIndicator()),
          ),
          _ => ColoredBox(
            color: scheme.surfaceContainerHighest,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.broken_image_outlined, color: scheme.outline),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: () =>
                        ref.invalidate(attachmentBytesProvider(path)),
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          ),
        },
      ),
    );
  }
}
