import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'adaptive_shell.dart';

/// Visual weight of a toast.
enum ToastKind {
  success(Icons.check_circle),
  info(Icons.info_outline),
  warning(Icons.cloud_off_outlined),
  error(Icons.error_outline);

  const ToastKind(this.icon);

  final IconData icon;
}

/// One short message shown above every screen.
@immutable
class ToastData {
  const ToastData({
    required this.id,
    required this.message,
    required this.kind,
    this.actionLabel,
    this.onAction,
  });

  final int id;
  final String message;
  final ToastKind kind;
  final String? actionLabel;
  final VoidCallback? onAction;
}

/// Queue of visible toasts. Usable from widgets and from controllers, so
/// background work (sync, reminders) can report back too.
class ToastController extends Notifier<List<ToastData>> {
  static const maxVisible = 3;

  int _nextId = 0;
  final _timers = <int, Timer>{};

  @override
  List<ToastData> build() {
    ref.onDispose(() {
      for (final t in _timers.values) {
        t.cancel();
      }
    });
    return const [];
  }

  void show(
    String message, {
    ToastKind kind = ToastKind.info,
    String? actionLabel,
    VoidCallback? onAction,
    Duration? duration,
  }) {
    // Same message already on screen: don't stack duplicates.
    if (state.any((t) => t.message == message && t.kind == kind)) return;
    final toast = ToastData(
      id: _nextId++,
      message: message,
      kind: kind,
      actionLabel: actionLabel,
      onAction: onAction,
    );
    final next = [...state, toast];
    state = next.length > maxVisible
        ? next.sublist(next.length - maxVisible)
        : next;
    _timers[toast.id] = Timer(
      duration ??
          (actionLabel != null
              ? const Duration(seconds: 6)
              : const Duration(milliseconds: 3200)),
      () => dismiss(toast.id),
    );
  }

  void success(String message, {String? actionLabel, VoidCallback? onAction}) =>
      show(
        message,
        kind: ToastKind.success,
        actionLabel: actionLabel,
        onAction: onAction,
      );

  void info(String message) => show(message);

  void warning(String message) => show(message, kind: ToastKind.warning);

  void error(String message) => show(message, kind: ToastKind.error);

  void dismiss(int id) {
    _timers.remove(id)?.cancel();
    if (!ref.mounted) return;
    state = [
      for (final t in state)
        if (t.id != id) t,
    ];
  }
}

final toastProvider = NotifierProvider<ToastController, List<ToastData>>(
  ToastController.new,
);

/// Shorthand: `ref.toast.success('Guardado')`.
extension ToastRefX on Ref {
  ToastController get toast => read(toastProvider.notifier);
}

extension ToastWidgetRefX on WidgetRef {
  ToastController get toast => read(toastProvider.notifier);
}

/// Draws the toasts over the whole app (above dialogs and sheets): at the
/// top on phones, so the floating nav bar never hides them, and at the
/// bottom right on wide windows.
class ToastHost extends ConsumerWidget {
  const ToastHost({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final toasts = ref.watch(toastProvider);
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.compact;
    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: wide
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.stretch,
      children: [
        for (final t in toasts)
          _ToastCard(
            key: ValueKey(t.id),
            toast: t,
            fromTop: !wide,
            onDismiss: () => ref.read(toastProvider.notifier).dismiss(t.id),
          ),
      ],
    );
    return Stack(
      children: [
        child,
        Positioned(
          left: wide ? null : 12,
          right: wide ? 24 : 12,
          top: wide ? null : 0,
          bottom: wide ? 24 : null,
          child: SafeArea(
            bottom: wide,
            top: !wide,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: wide ? 380 : 600),
              child: column,
            ),
          ),
        ),
      ],
    );
  }
}

class _ToastCard extends StatefulWidget {
  const _ToastCard({
    super.key,
    required this.toast,
    required this.fromTop,
    required this.onDismiss,
  });

  final ToastData toast;
  final bool fromTop;
  final VoidCallback onDismiss;

  @override
  State<_ToastCard> createState() => _ToastCardState();
}

class _ToastCardState extends State<_ToastCard>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final t = widget.toast;
    final (Color bg, Color fg) = switch (t.kind) {
      ToastKind.success => (scheme.inverseSurface, scheme.onInverseSurface),
      ToastKind.info => (scheme.inverseSurface, scheme.onInverseSurface),
      ToastKind.warning => (
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
      ),
      ToastKind.error => (scheme.errorContainer, scheme.onErrorContainer),
    };
    final iconColor = switch (t.kind) {
      ToastKind.success => scheme.inversePrimary,
      _ => fg,
    };
    final curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: FadeTransition(
        opacity: curve,
        child: SlideTransition(
          position: Tween(
            begin: Offset(0, widget.fromTop ? -0.4 : 0.4),
            end: Offset.zero,
          ).animate(curve),
          child: Semantics(
            liveRegion: true,
            child: Dismissible(
              key: ValueKey('toast-${t.id}'),
              direction: widget.fromTop
                  ? DismissDirection.up
                  : DismissDirection.horizontal,
              onDismissed: (_) => widget.onDismiss(),
              child: Material(
                color: bg,
                elevation: 6,
                shadowColor: Colors.black38,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: widget.onDismiss,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(t.kind.icon, color: iconColor, size: 22),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            t.message,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: fg,
                            ),
                          ),
                        ),
                        if (t.actionLabel != null)
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: iconColor,
                            ),
                            onPressed: () {
                              t.onAction?.call();
                              widget.onDismiss();
                            },
                            child: Text(t.actionLabel!),
                          )
                        else
                          const SizedBox(width: 6),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
