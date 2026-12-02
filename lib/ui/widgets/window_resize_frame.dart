import 'package:material_ui/material_ui.dart';

/// Legacy wrapper kept as a passthrough now that the Windows runner preserves
/// native DWM frame insets (`AdjustWindowRectExForDpi`) and handles all edge
/// and corner resizing directly via `DefWindowProcW`.
class WindowResizeFrame extends StatelessWidget {
  const WindowResizeFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
