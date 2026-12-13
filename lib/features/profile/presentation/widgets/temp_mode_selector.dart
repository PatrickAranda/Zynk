import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/toast.dart';

import '../../domain/user_profile.dart';
import '../profile_controller.dart';

/// Chips to switch the temporary mode (rest day, focus, travel) on and off.
class TempModeSelector extends ConsumerWidget {
  const TempModeSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(
      profileControllerProvider.select((s) => s.profile.activeTempMode),
    );
    final controller = ref.read(profileControllerProvider.notifier);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (final m in TempMode.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                avatar: Icon(m.icon, size: 18),
                showCheckmark: false,
                label: Text(m.label),
                selected: active == m,
                onSelected: (on) async {
                  await controller.setTempMode(on ? m : null);
                  ref.toast.info(
                    on
                        ? '${m.label} activado: ajustamos tus avisos'
                        : '${m.label} desactivado',
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
