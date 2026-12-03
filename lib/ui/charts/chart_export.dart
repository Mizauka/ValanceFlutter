import 'package:flutter/services.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../services/platform_bridge.dart';

Future<void> saveOrCopyChartExport({
  required String filename,
  required String content,
  required VlToastController toast,
  required String successMessage,
}) async {
  final saved = await PlatformBridge.instance.saveTextFile(filename, content);
  if (!saved) {
    await Clipboard.setData(ClipboardData(text: content));
  }
  toast.show(successMessage, tone: VlToastTone.success);
}
