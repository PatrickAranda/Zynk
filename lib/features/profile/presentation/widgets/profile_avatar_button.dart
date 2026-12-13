import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/routes.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../profile_controller.dart';

/// The user's photo as a button that opens the profile.
class ProfileAvatarButton extends ConsumerWidget {
  const ProfileAvatarButton({super.key, this.radius = 18});

  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(profileControllerProvider);
    return Tooltip(
      message: 'Perfil',
      child: InkResponse(
        onTap: () => context.push(Routes.profile),
        radius: radius + 8,
        child: UserAvatar(
          name: state.displayName,
          bytes: state.avatarBytes,
          url: state.googleAvatarUrl,
          radius: radius,
        ),
      ),
    );
  }
}
