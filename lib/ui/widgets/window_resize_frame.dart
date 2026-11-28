import 'package:material_ui/material_ui.dart';

import '../../services/window_bridge.dart';

/// Thin edge/corner hit zones that start a native resize on the frameless
/// Windows window. The Flutter child window otherwise covers the whole client
/// area, so the OS never sees the non-client resize border.
class WindowResizeFrame extends StatelessWidget {
  const WindowResizeFrame({super.key, required this.child});

  final Widget child;

  static const double _thickness = 7;
  static const double _corner = 14;

  @override
  Widget build(BuildContext context) {
    if (!WindowBridge.isSupported) return child;
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        child,
        _edge(
          left: _corner,
          right: _corner,
          top: 0,
          height: _thickness,
          edge: WindowResizeEdge.top,
        ),
        _edge(
          left: _corner,
          right: _corner,
          bottom: 0,
          height: _thickness,
          edge: WindowResizeEdge.bottom,
        ),
        _edge(
          left: 0,
          top: _corner,
          bottom: _corner,
          width: _thickness,
          edge: WindowResizeEdge.left,
        ),
        _edge(
          right: 0,
          top: _corner,
          bottom: _corner,
          width: _thickness,
          edge: WindowResizeEdge.right,
        ),
        _edge(
          left: 0,
          top: 0,
          width: _corner,
          height: _corner,
          edge: WindowResizeEdge.topLeft,
        ),
        _edge(
          right: 0,
          top: 0,
          width: _corner,
          height: _corner,
          edge: WindowResizeEdge.topRight,
        ),
        _edge(
          left: 0,
          bottom: 0,
          width: _corner,
          height: _corner,
          edge: WindowResizeEdge.bottomLeft,
        ),
        _edge(
          right: 0,
          bottom: 0,
          width: _corner,
          height: _corner,
          edge: WindowResizeEdge.bottomRight,
        ),
      ],
    );
  }

  Widget _edge({
    double? left,
    double? right,
    double? top,
    double? bottom,
    double? width,
    double? height,
    required WindowResizeEdge edge,
  }) {
    return Positioned(
      left: left,
      right: right,
      top: top,
      bottom: bottom,
      width: width,
      height: height,
      child: MouseRegion(
        cursor: edge.cursor,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (_) => WindowBridge.startResize(edge),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}
