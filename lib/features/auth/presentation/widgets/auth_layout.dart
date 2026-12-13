import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/entrance.dart';
import '../../../../core/widgets/zynk_logo.dart';

/// Centered, width-limited column used by every auth screen, so forms read
/// well on a phone and don't stretch on a Windows window.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.title,
    this.subtitle,
    required this.children,
    this.actions,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: actions == null ? null : AppBar(actions: actions),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Entrance(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ZynkLogo(size: 56),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(title, style: textTheme.headlineMedium),
                  if (subtitle != null) ...[
                    const SizedBox(height: 8),
                    Text(subtitle!, style: textTheme.bodyLarge),
                  ],
                  const SizedBox(height: 24),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Error or info line under a form.
class AuthMessage extends StatelessWidget {
  const AuthMessage({super.key, this.error, this.info});

  final String? error;
  final String? info;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = error ?? info;
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        text,
        style: TextStyle(color: error != null ? scheme.error : scheme.primary),
      ),
    );
  }
}
