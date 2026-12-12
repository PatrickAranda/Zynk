import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/data/auth_repository.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authRepositoryProvider);
    final email = auth.currentSession?.user.email;

    return Scaffold(
      appBar: AppBar(title: const Text('Perfil')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            leading: const Icon(Icons.account_circle_outlined),
            title: Text(email ?? 'Modo local (sin cuenta)'),
            subtitle: Text(
              auth.isEnabled
                  ? 'Sincronizado con Supabase'
                  : 'Configura Supabase en config/dev.json para sincronizar',
            ),
          ),
          const ListTile(
            leading: Icon(Icons.tune),
            title: Text('Estilo de vida y modos temporales'),
            subtitle: Text('Próximamente: Descanso, Enfoque y Viaje'),
          ),
          if (auth.currentSession != null)
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Cerrar sesión'),
              onTap: auth.signOut,
            ),
        ],
      ),
    );
  }
}
