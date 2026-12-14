import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/services/background_reliability.dart';

/// Android: shows whether reminders can fire with the phone unplugged and
/// asleep, and asks the system to stop optimising Zynk's battery.
class BackgroundReliabilityTile extends ConsumerStatefulWidget {
  const BackgroundReliabilityTile({super.key, this.asBanner = false});

  /// Compact warning card for "Hoy" (hidden when all is fine).
  final bool asBanner;

  @override
  ConsumerState<BackgroundReliabilityTile> createState() =>
      _BackgroundReliabilityTileState();
}

class _BackgroundReliabilityTileState
    extends ConsumerState<BackgroundReliabilityTile> {
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    // Coming back from the system dialog / settings: check again.
    onResume: () => ref.invalidate(unrestrictedBackgroundProvider),
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(backgroundReliabilityProvider);
    if (!service.supported) return const SizedBox.shrink();
    final ok = ref.watch(unrestrictedBackgroundProvider).value;
    final scheme = Theme.of(context).colorScheme;

    if (widget.asBanner) {
      if (ok != false) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Card(
          color: scheme.errorContainer,
          child: ListTile(
            leading: Icon(
              Icons.battery_alert_outlined,
              color: scheme.onErrorContainer,
            ),
            title: Text(
              'Tus avisos pueden fallar con el celular desconectado',
              style: TextStyle(color: scheme.onErrorContainer),
            ),
            subtitle: Text(
              'Android pone a dormir a Zynk para ahorrar batería. Toca para permitir que funcione en segundo plano.',
              style: TextStyle(color: scheme.onErrorContainer),
            ),
            onTap: service.requestUnrestricted,
          ),
        ),
      );
    }

    return ListTile(
      leading: Icon(
        ok == false ? Icons.battery_alert_outlined : Icons.battery_full,
        color: ok == false ? scheme.error : null,
      ),
      title: const Text('Avisos con el celular desconectado'),
      subtitle: Text(switch (ok) {
        true => 'Zynk puede funcionar en segundo plano. Si tu marca tiene ahorro de batería propio (Xiaomi, Samsung, Huawei...), deja Zynk sin restricciones también ahí.',
        false => 'Restringido por ahorro de batería: las alarmas pueden atrasarse o no sonar sin el cargador. Toca para permitir.',
        null => 'Comprobando...',
      }),
      trailing: const Icon(Icons.chevron_right),
      onTap: ok == true ? service.openSettings : service.requestUnrestricted,
    );
  }
}
