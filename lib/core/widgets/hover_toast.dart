import 'dart:async';

import 'package:flutter/material.dart';

/// Floating hover-style notifications.
///
/// Replaces the bottom SnackBar bar with toasts that slide in from the top of
/// the screen, stack vertically, and hover above whatever screen is open.
/// Works on every surface (consumer app, admin console, desktop web): the
/// overlay lives in the root [Overlay], so a toast stays visible over pushed
/// routes and dialogs.
///
/// Behaviour:
///  * auto-dismisses after [HoverToast.show]'s `duration`;
///  * hovering a toast (desktop/web) pauses its dismiss timer;
///  * tapping the body fires `onTap` (deep-link) and dismisses;
///  * optionally renders one or more [HoverToastAction] buttons (e.g. Accept /
///    Reject on a new store order);
///  * a close button dismisses immediately;
///  * at most three toasts are visible; the oldest is dropped beyond that.
class HoverToast {
  HoverToast._();

  static final List<_HoverToastViewState> _active = <_HoverToastViewState>[];
  static OverlayEntry? _entry;

  /// Shows a hover toast at the top of the screen.
  ///
  /// Pass [overlay] when the caller already has one (e.g. FCM, which only
  /// holds a navigator key and therefore has no in-route context to look the
  /// overlay up from); otherwise it is resolved from [context].
  static void show(
    BuildContext context, {
    OverlayState? overlay,
    required String title,
    String? body,
    VoidCallback? onTap,
    String? actionLabel,
    List<HoverToastAction> actions = const <HoverToastAction>[],
    Duration duration = const Duration(seconds: 4),
    IconData icon = Icons.notifications_none_rounded,
    Color? accent,
  }) {
    overlay ??= Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) {
      // No overlay available (e.g. bare test harness) — fall back to the bar.
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(body != null && body.isNotEmpty ? '$title\n$body' : title),
        ),
      );
      return;
    }

    final scheme = Theme.of(context).colorScheme;
    final item = _HoverToastItem(
      title: title,
      body: (body == null || body.isEmpty) ? null : body,
      onTap: onTap,
      actionLabel: actionLabel,
      actions: actions,
      duration: duration,
      icon: icon,
      accent: accent ?? scheme.primary,
    );

    final layer = _HoverToastLayerState.of;
    if (layer != null) {
      layer.add(item);
      return;
    }

    // The entry builds one frame after insertion — queue the toast so the
    // very first one is not dropped.
    _HoverToastLayerState.pending.add(item);
    final existing = _entry;
    if (existing == null || !existing.mounted) {
      // No entry, or the previous one was torn down with its tree.
      _entry = OverlayEntry(builder: (_) => const _HoverToastLayer());
      overlay.insert(_entry!);
    }
  }

  static void _register(_HoverToastViewState state) => _active.add(state);

  static void _unregister(_HoverToastViewState state) {
    _active.remove(state);
    if (_active.isNotEmpty || _entry == null) return;
    final entry = _entry;
    _entry = null;
    if (entry != null && entry.mounted) entry.remove();
  }
}

@immutable
class _HoverToastItem {
  const _HoverToastItem({
    required this.title,
    required this.body,
    required this.onTap,
    required this.actionLabel,
    required this.actions,
    required this.duration,
    required this.icon,
    required this.accent,
  });

  final String title;
  final String? body;
  final VoidCallback? onTap;
  final String? actionLabel;
  final List<HoverToastAction> actions;
  final Duration duration;
  final IconData icon;
  final Color accent;
}

/// A button rendered inside a [HoverToast].
///
/// Tapping it runs [onPressed] and dismisses the toast — used for one-tap
/// actions such as Accept / Reject on a new store order.
@immutable
class HoverToastAction {
  const HoverToastAction({
    required this.label,
    required this.onPressed,
    this.destructive = false,
  });

  final String label;
  final VoidCallback onPressed;

  /// Renders the button in the danger color (e.g. Reject).
  final bool destructive;
}

/// Hosts the toast column inside the root overlay. The state is reachable
/// through [_HoverToastLayerState.of] so [HoverToast.show] can push items in
/// without a BuildContext of its own.
class _HoverToastLayer extends StatefulWidget {
  const _HoverToastLayer();

  @override
  State<_HoverToastLayer> createState() => _HoverToastLayerState();
}

class _HoverToastLayerState extends State<_HoverToastLayer> {
  /// Maximum simultaneously visible toasts; older ones are dropped.
  static const int _maxToasts = 3;

  /// Toasts requested before this layer finished mounting.
  static final List<_HoverToastItem> pending = <_HoverToastItem>[];

  /// The mounted layer, if any. Null between teardown and the next insert.
  static _HoverToastLayerState? of;

  final List<_HoverToastItem> _items = <_HoverToastItem>[];

  @override
  void initState() {
    super.initState();
    of = this;
    if (pending.isNotEmpty) {
      _items.addAll(pending);
      pending.clear();
    }
  }

  @override
  void dispose() {
    if (of == this) of = null;
    // Any toast still queued against this (now dead) layer must not leak into
    // the next one.
    pending.clear();
    super.dispose();
  }

  void add(_HoverToastItem item) {
    if (!mounted) return;
    setState(() {
      _items.add(item);
      while (_items.length > _maxToasts) {
        _items.removeAt(0);
      }
    });
  }

  void remove(_HoverToastItem item) {
    if (!mounted) return;
    setState(() => _items.remove(item));
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) return const SizedBox.shrink();

    final media = MediaQuery.of(context);
    final wide = media.size.width >= 700;

    return Positioned(
      top: media.padding.top + 8,
      left: wide ? null : 16,
      right: wide ? 24 : null,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? 400 : media.size.width - 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final item in List<_HoverToastItem>.of(_items))
              _HoverToastView(
                key: ValueKey<_HoverToastItem>(item),
                item: item,
                onDismissed: () => remove(item),
              ),
          ],
        ),
      ),
    );
  }
}

class _HoverToastView extends StatefulWidget {
  const _HoverToastView({super.key, required this.item, required this.onDismissed});

  final _HoverToastItem item;
  final VoidCallback onDismissed;

  @override
  State<_HoverToastView> createState() => _HoverToastViewState();
}

class _HoverToastViewState extends State<_HoverToastView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    reverseDuration: const Duration(milliseconds: 180),
  );
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, -1),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

  Timer? _timer;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    HoverToast._register(this);
    _controller.forward();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer(widget.item.duration, dismiss);
  }

  /// Hovering keeps the toast alive so the user can read or click it.
  void _pauseTimer() => _timer?.cancel();

  void _resumeTimer() {
    if (!_closing) _startTimer();
  }

  void dismiss() {
    if (_closing || !mounted) return;
    _closing = true;
    _timer?.cancel();
    _controller.reverse().whenComplete(() {
      HoverToast._unregister(this);
      widget.onDismissed();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    HoverToast._unregister(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final item = widget.item;
    final emphasized = item.actions.isNotEmpty;

    return FadeTransition(
      opacity: _controller,
      child: SlideTransition(
        position: _slide,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: MouseRegion(
            cursor: item.onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
            onEnter: (_) => _pauseTimer(),
            onExit: (_) => _resumeTimer(),
            child: Material(
              color: scheme.surface,
              elevation: 6,
              shadowColor: scheme.shadow.withValues(alpha: 0.25),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: scheme.outlineVariant),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: item.onTap == null
                    ? null
                    : () {
                        item.onTap!();
                        dismiss();
                      },
                child: Padding(
                  padding: EdgeInsets.fromLTRB(14, emphasized ? 14 : 10, 6, emphasized ? 12 : 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Container(
                            padding: EdgeInsets.all(emphasized ? 9 : 7),
                            decoration: BoxDecoration(
                              color: item.accent.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(item.icon, size: emphasized ? 22 : 18, color: item.accent),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  item.title,
                                  style: TextStyle(
                                    color: scheme.onSurface,
                                    fontSize: emphasized ? 15.5 : 14,
                                    fontWeight: FontWeight.w700,
                                    height: 1.3,
                                  ),
                                ),
                                if (item.body != null) ...<Widget>[
                                  const SizedBox(height: 2),
                                  Text(
                                    item.body!,
                                    style: TextStyle(
                                      color: scheme.onSurfaceVariant,
                                      fontSize: 13,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (!emphasized && item.onTap != null && item.actionLabel != null)
                            Padding(
                              padding: const EdgeInsets.only(left: 4, top: 2),
                              child: Text(
                                item.actionLabel!,
                                style: TextStyle(
                                  color: item.accent,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            iconSize: 18,
                            icon: Icon(Icons.close, size: 18, color: scheme.outline),
                            onPressed: dismiss,
                          ),
                        ],
                      ),
                      if (emphasized) ...<Widget>[
                        const SizedBox(height: 12),
                        Row(
                          children: <Widget>[
                            for (var i = 0; i < item.actions.length; i++) ...<Widget>[
                              if (i > 0) const SizedBox(width: 8),
                              Expanded(child: _actionButton(item.actions[i])),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// A toast button. Non-destructive actions use the toast accent as a filled
  /// button; destructive ones (e.g. Reject) are outlined in the danger color.
  Widget _actionButton(HoverToastAction action) {
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
    if (action.destructive) {
      return SizedBox(
        height: 40,
        child: OutlinedButton(
          onPressed: () {
            action.onPressed();
            dismiss();
          },
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFEF4444),
            side: const BorderSide(color: Color(0xFFEF4444)),
            shape: shape,
          ),
          child: Text(
            action.label,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      );
    }
    return SizedBox(
      height: 40,
      child: FilledButton(
        onPressed: () {
          action.onPressed();
          dismiss();
        },
        style: FilledButton.styleFrom(
          backgroundColor: widget.item.accent,
          foregroundColor: Colors.white,
          shape: shape,
        ),
        child: Text(
          action.label,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
