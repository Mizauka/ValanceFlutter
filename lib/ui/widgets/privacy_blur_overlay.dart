import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:valance_ui/valance_ui.dart';

/// Full-viewport privacy curtain that blurs the underlying app frame as soon as
/// the app enters the background / task switcher, preventing sensitive health
/// and mood records from appearing in OS recents thumbnails.
///
/// Engages instantaneously (`Duration.zero`) so the first snapshot captured by
/// Android/iOS Recents is already fully blurred, then fades out smoothly over
/// 180ms on resume. Completely removes the [BackdropFilter] when idle so normal
/// foreground rendering pays zero GPU overhead.
class PrivacyBlurOverlay extends StatefulWidget {
  const PrivacyBlurOverlay({
    super.key,
    required this.active,
  });

  final bool active;

  @override
  State<PrivacyBlurOverlay> createState() => _PrivacyBlurOverlayState();
}

class _PrivacyBlurOverlayState extends State<PrivacyBlurOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
      value: widget.active ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant PrivacyBlurOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active == oldWidget.active) return;
    if (widget.active) {
      // Snap to 1.0 immediately so the OS app-switcher snapshot is captured
      // at full blur rather than mid-fade.
      _controller.value = 1.0;
    } else {
      _controller.animateTo(
        0.0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final v = _controller.value;
        if (v <= 0.001) {
          return const SizedBox.shrink();
        }
        final t = context.vl;
        final sigma = 24.0 * v;
        return Positioned.fill(
          child: AbsorbPointer(
            absorbing: widget.active,
            child: ClipRect(
              key: const ValueKey('privacy-blur-overlay'),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                child: ColoredBox(
                  color: t.bgBase.withValues(alpha: 0.72 * v),
                  child: Opacity(
                    opacity: v,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: t.bgSurface.withValues(alpha: 0.9),
                              shape: BoxShape.circle,
                              border: Border.all(color: t.dividerHairline),
                            ),
                            alignment: Alignment.center,
                            child: VlIcon(
                              'lock',
                              size: 24,
                              color: t.primary.base,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'VALENCE',
                            style: TextStyle(
                              color: t.textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 3.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
