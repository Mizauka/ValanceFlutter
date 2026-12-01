import 'package:material_ui/material_ui.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../engine/index.dart';
import '../../state/app_scope.dart';

class JournalCategoryCopy {
  const JournalCategoryCopy({
    required this.label,
    required this.subtitle,
    required this.points,
  });

  final String label;
  final String subtitle;
  final List<String> points;

  static JournalCategoryCopy forLocale(VlLocale locale, JournalGroup group) {
    final zh = locale == VlLocale.zhCN || locale == VlLocale.zhTW;
    final ja = locale == VlLocale.ja;
    return switch (group) {
      JournalGroup.common => JournalCategoryCopy(
        label: zh
            ? '常规精神活性物质'
            : ja
            ? '一般向精神活性物質'
            : 'General psychoactive substances',
        subtitle: zh
            ? '咖啡因、酒精、尼古丁等日常精神活性物质。'
            : ja
            ? 'カフェイン、アルコール、ニコチンなど。'
            : 'Caffeine, alcohol, nicotine and similar everyday substances.',
        points: zh
            ? [
                '本分类只用于个人记录与危害降低，不构成使用建议。',
                '酒精与镇静剂、阿片类合并使用可能造成致命呼吸抑制。',
                '驾驶、操作机械或孕期/哺乳期使用前请咨询专业人员。',
              ]
            : ja
            ? [
                '個人的な記録とハームリダクションのみを目的とし、使用を推奨するものではありません。',
                'アルコールと鎮静剤・オピオイドの併用は致死的な呼吸抑制を起こす可能性があります。',
                '運転・機械操作・妊娠中・授乳中は専門家に相談してください。',
              ]
            : [
                'For personal logging and harm reduction only; not usage advice.',
                'Alcohol combined with sedatives or opioids can cause fatal respiratory depression.',
                'Consult a professional before driving, operating machinery, pregnancy or breastfeeding.',
              ],
      ),
      JournalGroup.prescription => JournalCategoryCopy(
        label: zh
            ? '一般处方精神类药物'
            : ja
            ? '一般処方向精神薬'
            : 'Prescription psychiatric medicines',
        subtitle: zh
            ? '加巴喷丁类、抗抑郁药、抗精神病药等处方药物。'
            : ja
            ? 'ガバペンチノイド、抗うつ薬、抗精神病薬など。'
            : 'Gabapentinoids, antidepressants, antipsychotics and related prescriptions.',
        points: zh
            ? [
                '必须由具备处方权的医生评估、开具并随访，不可自行调整剂量。',
                '突然停药可能导致反跳、癫痫或撤药反应；请遵循医嘱减量。',
                '本数据仅作药代动力学记录，不替代处方说明书与临床监测。',
              ]
            : ja
            ? [
                '処方権を持つ医師の評価・処方・フォローアップが必要で、自己判断で用量を変更しないでください。',
                '急な中止は反跳・けいれん・離脱を起こすことがあります。医師の指示に従って減量してください。',
                'このデータは PK 記録用であり、添付文書や臨床モニタリングの代替ではありません。',
              ]
            : [
                'Requires a licensed prescriber, evaluation and follow-up; never adjust doses yourself.',
                'Abrupt discontinuation can cause rebound, seizures or withdrawal; taper under medical advice.',
                'This pharmacokinetic data does not replace the label or clinical monitoring.',
              ],
      ),
      JournalGroup.chinaClass1 => JournalCategoryCopy(
        label: zh
            ? '一类物质'
            : ja
            ? '第一類物質'
            : 'Class I substances',
        subtitle: zh
            ? '第一类精神药品参考分组；具体以最新法规为准。'
            : ja
            ? '第一類精神薬の参考分類です。最新法令を確認してください。'
            : 'Reference grouping for Class I psychotropic substances; always check current regulations.',
        points: zh
            ? [
                '本分组仅为参考，不构成法律意见；不同司法辖区、版本和个案认定可能不同。',
                '第一类精神药品通常受到严格管制，非法持有、交易或使用可能承担刑事责任。',
                '如存在依赖、过量或精神危机，请立即联系当地急救与专业机构。',
              ]
            : ja
            ? [
                '参考分類であり法的助言ではありません。地域・法令・個別判断により異なります。',
                '第一類精神薬は厳格な規制対象で、不法所持・取引・使用は刑事責任を負う場合があります。',
                '依存・過量・精神危機がある場合は地域の救急・専門機関へ連絡してください。',
              ]
            : [
                'Reference grouping only, not legal advice; rules vary by jurisdiction and date.',
                'Class I psychotropics are tightly controlled; possession, trade or use can be criminal.',
                'Contact local emergency and professional services for dependence, overdose or crisis.',
              ],
      ),
      JournalGroup.chinaClass2 => JournalCategoryCopy(
        label: zh
            ? '二类物质'
            : ja
            ? '第二類物質'
            : 'Class II substances',
        subtitle: zh
            ? '第二类精神药品参考分组；具体以最新法规为准。'
            : ja
            ? '第二類精神薬の参考分類です。最新法令を確認してください。'
            : 'Reference grouping for Class II psychotropic substances; always check current regulations.',
        points: zh
            ? [
                '本分组仅为参考，不构成法律意见；处方、携带和跨境运输均可能受限。',
                '第二类精神药品仍需凭处方使用，禁止转售、分享或自行加量。',
                '与酒精、阿片类或其他镇静剂合用会增加呼吸抑制和跌倒风险。',
              ]
            : ja
            ? [
                '参考分類であり法的助言ではありません。処方・携帯・越境輸送に制限があります。',
                '第二類精神薬も処方が必要で、転売・共有・自己判断の増量は禁止です。',
                'アルコール、オピオイド、他の鎮静剤との併用は呼吸抑制や転倒リスクを高めます。',
              ]
            : [
                'Reference grouping only, not legal advice; prescriptions, carrying and border transport may be restricted.',
                'Class II psychotropics still require a prescription; do not resell, share or self-escalate doses.',
                'Combining with alcohol, opioids or other sedatives increases respiratory depression and fall risk.',
              ],
      ),
      JournalGroup.blackZone => JournalCategoryCopy(
        label: zh
            ? '未分类'
            : ja
            ? 'ブラックゾーン'
            : 'Undefined',
        subtitle: zh
            ? '包含未分类、研究化学品及高风险物质。'
            : ja
            ? '未分類・研究用化学物質・高リスク物質を含みます。'
            : 'Contains unclassified, research-chemical and high-risk entries.',
        points: zh
            ? [
                '本分组包含缺乏可靠人体数据、法律状态复杂或高风险的物质。',
                '不提供剂量建议、使用指导、采购渠道或法律规避建议；任何使用决定均由你自己承担。',
                '本应用不保证条目分类、法律状态、药代参数或安全性信息的完整性或准确性。',
                '如出现意识改变、胸痛、呼吸困难、抽搐或自杀念头，请立即联系急救服务。',
                '继续开启即表示你理解并自行承担全部风险。',
              ]
            : ja
            ? [
                '信頼できる人体データが乏しい、法的地位が複雑、または高リスクな物質を含みます。',
                '用量・使用・入手・法的回避の助言は提供しません。使用の判断と責任はすべて利用者にあります。',
                '分類・法的地位・PK パラメータ・安全性情報の完全性や正確性は保証されません。',
                '意識変容、胸痛、呼吸困難、けいれん、自殺念慮がある場合は直ちに救急へ連絡してください。',
                '有効化を続けることで、上記を理解し全リスクを負うことに同意したものとみなします。',
              ]
            : [
                'This group contains substances with limited human data, complex legal status or high risk.',
                'No dosing, usage, sourcing or legal-avoidance advice is provided; every decision and consequence is yours.',
                'Classification, legal status, PK parameters and safety information are not guaranteed complete or accurate.',
                'Seek emergency care immediately for altered consciousness, chest pain, breathing difficulty, seizures or suicidal thoughts.',
                'Enabling this group confirms that you understand and accept all risks.',
              ],
      ),
    };
  }
}

Future<bool> confirmJournalGroupDisclaimer(
  BuildContext context,
  ValenceAppController ctrl,
  JournalGroup group,
) async {
  final copy = JournalCategoryCopy.forLocale(ctrl.locale.locale, group);
  final locale = ctrl.locale.locale;
  final isZh = locale == VlLocale.zhCN || locale == VlLocale.zhTW;
  final acceptLabel = isZh
      ? '我理解并继续'
      : locale == VlLocale.ja
      ? '理解して続行'
      : 'I understand and continue';
  final cancelLabel = isZh
      ? '取消'
      : locale == VlLocale.ja
      ? 'キャンセル'
      : 'Cancel';
  final result = await showVlDialog<bool>(
    context: context,
    title: copy.label,
    tone: group == JournalGroup.blackZone
        ? VlDialogTone.danger
        : VlDialogTone.primary,
    builder: (dialogContext) {
      final t = dialogContext.vl;
      final scale = dialogContext.vlScale;
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              copy.subtitle,
              style: TextStyle(
                color: t.textMuted,
                fontSize: scale.fontBase,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 12),
            for (final point in copy.points)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 3),
                      child: VlIcon(
                        'warning',
                        size: 16,
                        color: Color(0xFFD97706),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        point,
                        style: TextStyle(
                          height: 1.55,
                          fontSize: scale.fontBase,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    },
    footerBuilder: (dialogContext) => Wrap(
      alignment: WrapAlignment.end,
      spacing: 8,
      runSpacing: 6,
      children: [
        VlButton(
          variant: VlButtonVariant.neutral,
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(cancelLabel),
        ),
        VlButton(
          variant: group == JournalGroup.blackZone
              ? VlButtonVariant.danger
              : VlButtonVariant.primary,
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(acceptLabel),
        ),
      ],
    ),
  );
  if (result == true) ctrl.prefs.acceptJournalGroupDisclaimer(group);
  return result == true;
}

class JournalLibrarySettings extends StatefulWidget {
  const JournalLibrarySettings({super.key, required this.ctrl});

  final ValenceAppController ctrl;

  @override
  State<JournalLibrarySettings> createState() => _JournalLibrarySettingsState();
}

class _JournalLibrarySettingsState extends State<JournalLibrarySettings> {
  Future<void> _toggle(JournalGroup group, bool value) async {
    final prefs = widget.ctrl.prefs;
    if (!value) {
      prefs.setJournalGroupEnabled(group, false);
      return;
    }
    final accepted =
        prefs.isJournalGroupAccepted(group) ||
        await confirmJournalGroupDisclaimer(context, widget.ctrl, group);
    if (!accepted) return;
    final loaded = await widget.ctrl.engine.ensureJournalGroupLoaded(group);
    if (!loaded) {
      if (mounted) {
        widget.ctrl.toast.show('无法载入该分类的数据文件', tone: VlToastTone.error);
      }
      return;
    }
    prefs.setJournalGroupEnabled(group, true);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final prefs = ctrl.prefs;
    final t = context.vl;
    final scale = context.vlScale;
    final copyLocale = ctrl.locale.locale;
    final visibleGroups = <JournalGroup>[
      JournalGroup.common,
      JournalGroup.prescription,
      JournalGroup.chinaClass2,
      JournalGroup.chinaClass1,
      if (prefs.blackZoneUnlocked) JournalGroup.blackZone,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '分类按现行法规参考分组；日常使用形态与药品原料/单方制剂的管制可能不同，不构成法律或医疗建议。每个分类需要单独确认风险声明。',
          style: TextStyle(
            color: t.textMuted,
            fontSize: scale.fontSm,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < visibleGroups.length; i++)
          _GroupRow(
            group: visibleGroups[i],
            copy: JournalCategoryCopy.forLocale(copyLocale, visibleGroups[i]),
            enabled: prefs.isJournalGroupEnabled(visibleGroups[i]),
            last: i == visibleGroups.length - 1,
            danger: visibleGroups[i] == JournalGroup.blackZone,
            onChanged: (value) => _toggle(visibleGroups[i], value),
            onDisclaimer: () =>
                confirmJournalGroupDisclaimer(context, ctrl, visibleGroups[i]),
          ),
      ],
    );
  }
}

class _GroupRow extends StatelessWidget {
  const _GroupRow({
    required this.group,
    required this.copy,
    required this.enabled,
    required this.onChanged,
    required this.onDisclaimer,
    this.danger = false,
    this.last = false,
  });

  final JournalGroup group;
  final JournalCategoryCopy copy;
  final bool enabled;
  final ValueChanged<bool> onChanged;
  final VoidCallback onDisclaimer;
  final bool danger;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final t = context.vl;
    final scale = context.vlScale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      copy.label,
                      style: TextStyle(
                        color: danger ? t.danger.text : t.textPrimary,
                        fontSize: scale.fontBase,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  VlSwitch(
                    value: enabled,
                    size: scale.isPhone ? VlSwitchSize.md : VlSwitchSize.sm,
                    tone: danger ? VlTone.danger : VlTone.primary,
                    onChanged: onChanged,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                copy.subtitle,
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: scale.fontSm,
                  height: 1.4,
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: VlButton(
                  size: VlButtonSize.md,
                  variant: VlButtonVariant.ghost,
                  icon: 'alert-circle',
                  onPressed: onDisclaimer,
                  child: const Text('查看免责声明'),
                ),
              ),
            ],
          ),
        ),
        if (!last) Container(height: 1, color: t.dividerHairline),
      ],
    );
  }
}
