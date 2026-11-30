import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../services/platform_bridge.dart';
import '../../state/app_scope.dart';

/// Shows an informational dialog on Android reminding the user to disable
/// battery optimization / enable background keep-alive so scheduled reminders
/// fire reliably.
Future<void> showAndroidKeepAliveDialog(
  BuildContext context,
  ValenceAppController ctrl,
) async {
  final sMsg = ctrl.messages.settings;
  await showVlDialog<void>(
    context: context,
    title: sMsg.androidKeepAliveTitle,
    maxWidth: 420,
    builder: (ctx) {
      final t = ctx.vl;
      final scale = ctx.vlScale;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              VlIcon('bell', size: 18, color: t.primary.text),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  sMsg.androidKeepAliveDesc,
                  style: TextStyle(
                    color: t.textSecondary,
                    fontSize: scale.fontSm,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: VlButton(
                  variant: VlButtonVariant.neutral,
                  shape: VlButtonShape.morph,
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(sMsg.androidKeepAliveDismissBtn),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: VlButton(
                  variant: VlButtonVariant.primary,
                  shape: VlButtonShape.morph,
                  icon: 'settings',
                  onPressed: () async {
                    await PlatformBridge.instance.openBatterySettings();
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                  child: Text(sMsg.androidBatterySettingsBtn),
                ),
              ),
            ],
          ),
        ],
      );
    },
  );
}
