import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../state/app_scope.dart';

class CustomDrugSetsPanel extends StatefulWidget {
  const CustomDrugSetsPanel({super.key, required this.ctrl});

  final ValenceAppController ctrl;

  @override
  State<CustomDrugSetsPanel> createState() => _CustomDrugSetsPanelState();
}

class _CustomDrugSetsPanelState extends State<CustomDrugSetsPanel> {
  bool _importing = false;
  bool _deleting = false;

  Future<void> _importSet() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      const typeGroup = XTypeGroup(label: 'JSON', extensions: ['json']);
      final file = await openFile(acceptedTypeGroups: [typeGroup]);
      if (file == null) return;
      final text = await file.readAsString();
      final name = file.name.replaceFirst(
        RegExp(r'\.json$', caseSensitive: false),
        '',
      );
      final count = await widget.ctrl.engine.importCustomDrugSet(name, text);
      if (!mounted) return;
      widget.ctrl.toast.show(
        '已导入 $count 个药物到「$name」',
        tone: VlToastTone.success,
      );
      setState(() {});
    } catch (e) {
      if (!mounted) return;
      widget.ctrl.toast.show('导入失败：$e', tone: VlToastTone.error);
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _deleteSet(String name) async {
    if (_deleting) return;
    final ok = await showVlDialog<bool>(
      context: context,
      title: '删除自定义药物集？',
      description: '将删除「$name」及其中的自定义药物记录。',
      tone: VlDialogTone.danger,
      builder: (_) => const Text('此操作不可撤销，但不会删除已有的用药记录。'),
      footerBuilder: (ctx) => Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          VlButton(
            variant: VlButtonVariant.neutral,
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          const SizedBox(width: 8),
          VlButton(
            variant: VlButtonVariant.danger,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _deleting = true);
    try {
      await widget.ctrl.engine.deleteCustomDrugSet(name);
      if (mounted) setState(() {});
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final t = context.vl;
    final scale = context.vlScale;
    final sets = ctrl.engine.customDrugSetNames;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '自定义药物集',
                style: TextStyle(
                  color: t.textPrimary,
                  fontSize: scale.fontMd,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            VlButton(
              variant: VlButtonVariant.secondary,
              shape: VlButtonShape.pill,
              icon: 'upload',
              disabled: _importing,
              onPressed: _importSet,
              child: Text(_importing ? '导入中…' : '导入 JSON'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          '支持与 assets/data 中相同的扁平 JSON 数组格式；文件名作为药物集名称。',
          style: TextStyle(
            color: t.textMuted,
            fontSize: scale.fontSm,
            height: 1.4,
          ),
        ),
        if (sets.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              '尚未导入自定义药物集',
              style: TextStyle(color: t.textMuted, fontSize: scale.fontSm),
            ),
          )
        else
          for (final name in sets) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 7),
              child: Row(
                children: [
                  const VlIcon('layers', size: 14),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: scale.fontMd,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  VlIconButton(
                    icon: 'trash',
                    size: VlIconButtonSize.md,
                    tone: VlIconButtonTone.danger,
                    disabled: _deleting,
                    onPressed: () => _deleteSet(name),
                  ),
                ],
              ),
            ),
            Container(height: 1, color: t.dividerHairline),
          ],
      ],
    );
  }
}
