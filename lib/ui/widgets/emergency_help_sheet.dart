import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:valance_ui/valance_ui.dart';

import '../../state/app_scope.dart';

class HotlineEntry {
  const HotlineEntry({
    required this.label,
    required this.number,
    required this.note,
    this.isEmergency = false,
  });

  final String label;
  final String number;
  final String note;
  final bool isEmergency;
}

class HotlineRegion {
  const HotlineRegion({
    required this.id,
    required this.name,
    required this.entries,
  });

  final String id;
  final String name;
  final List<HotlineEntry> entries;
}

List<HotlineRegion> buildLocalizedHotlineRegions(VlLocale loc) {
  final isEn = loc == VlLocale.en;
  final isTw = loc == VlLocale.zhTW;
  final isJa = loc == VlLocale.ja;

  String t(String cn, String tw, String en, String ja) =>
      isEn ? en : (isTw ? tw : (isJa ? ja : cn));

  final cn = HotlineRegion(
    id: 'cn',
    name: t('中国大陆', '中國大陸', 'Mainland China', '中国本土'),
    entries: [
      HotlineEntry(
        label: t('医疗急救', '醫療急救', 'Medical Emergency (EMS)', '救急医療'),
        number: '120',
        note: t('全国 24 小时院前急救与救护车调度', '全國 24 小時院前急救與救護車調度', '24/7 ambulance & emergency medical dispatch', '24時間救急車・医療出動'),
        isEmergency: true,
      ),
      HotlineEntry(
        label: t('紧急报警 / 联合救援', '緊急報警 / 聯合救援', 'Police / Integrated Emergency', '警察・緊急通報'),
        number: '110',
        note: t('公安紧急报警求助', '公安緊急報警求助', 'Emergency police assistance', '緊急警察通報'),
        isEmergency: true,
      ),
      HotlineEntry(
        label: t('全国卫生健康心理援助热线', '全國衛生健康心理援助熱線', 'National Mental Health Hotline', '全国メンタルヘルス相談'),
        number: '12356',
        note: t('国家卫健委统一心理健康与危机干预热线', '國家衛健委統一心理健康與危機干預熱線', 'National Health Commission mental health support', '国家衛生健康委員会公式相談窓口'),
      ),
      HotlineEntry(
        label: t('希望 24 热线（生命教育与危机干预）', '希望 24 熱線（生命教育與危機干預）', 'Hope 24 Crisis Hotline', '希望24時間ホットライン'),
        number: '400-161-9995',
        note: t('24 小时全国心理危机干预热线', '24 小時全國心理危機干預熱線', '24/7 national crisis intervention', '24時間心理危機介入ライン'),
      ),
      HotlineEntry(
        label: t('北京心理危机研究与干预中心', '北京心理危機研究與干預中心', 'Beijing Suicide Research & Prevention Center', '北京心理危機研究・介入センター'),
        number: '010-82951332',
        note: t('24 小时心理危机干预专线', '24 小時心理危機干預專線', '24/7 crisis support hotline', '24時間危機介入専用回線'),
      ),
    ],
  );

  final tw = HotlineRegion(
    id: 'tw',
    name: t('中国台湾', '台灣', 'Taiwan', '台湾'),
    entries: [
      HotlineEntry(
        label: t('消防急救救护', '緊急救護 (119)', 'Emergency Ambulance / Fire', '救急・消防'),
        number: '119',
        note: t('24 小时紧急救护与医疗后送', '24 小時緊急救護車派遣', '24/7 emergency ambulance', '24時間救急搬送'),
        isEmergency: true,
      ),
      HotlineEntry(
        label: t('紧急报案', '緊急報案', 'Police Emergency', '警察緊急通報'),
        number: '110',
        note: t('24 小时警政紧急协助', '24 小時警政緊急協助', '24/7 police emergency', '24時間警察緊急通報'),
        isEmergency: true,
      ),
      HotlineEntry(
        label: t('卫福部 1925 安心专线', '衛福部 1925 安心專線', 'MOHW 1925 Peace-of-Mind Line', '衛福部 1925 安心ライン'),
        number: '1925',
        note: t('24 小时免费心理咨询与危机援助', '24 小時免費心理諮詢與危機協助', '24/7 toll-free crisis counseling', '24時間無料心理・危機相談'),
      ),
      HotlineEntry(
        label: t('生命线协谈专线', '生命線協談專線', 'Lifeline Taiwan', 'いのちの電話 (台湾)'),
        number: '1995',
        note: t('24 小时情绪危机协谈', '24 小時情緒危機協談', '24/7 emotional crisis helpline', '24時間危機カウンセリング'),
      ),
      HotlineEntry(
        label: t('张老师辅导专线', '張老師輔導專線', 'Teacher Chang Youth & Counseling Line', '張老師相談ライン'),
        number: '1980',
        note: t('心理辅导与支持热线', '心理輔導與支持熱線', 'Counseling & emotional support', '心理カウンセリング窓口'),
      ),
    ],
  );

  final hk = HotlineRegion(
    id: 'hk',
    name: t('中国香港', '香港', 'Hong Kong', '香港'),
    entries: [
      HotlineEntry(
        label: t('紧急求助电话', '緊急求助熱線', 'Emergency Services', '緊急通報'),
        number: '999',
        note: t('救护车 / 警务 / 消防紧急服务', '救護車 / 警務 / 消防緊急服務', '24/7 ambulance, police & fire', '救急・警察・消防'),
        isEmergency: true,
      ),
      HotlineEntry(
        label: t('情绪通 24 小时精神健康热线', '「情緒通」18111 支援熱線', 'Shall We Talk Mental Health Hotline', '24時間メンタルサポート 18111'),
        number: '18111',
        note: t('政府 24 小时情绪与精神健康支持', '政府 24 小時情緒及精神健康支援', '24/7 HKSAR mental health hotline', '24時間メンタルヘルス支援'),
      ),
      HotlineEntry(
        label: t('香港撒玛利亚防止自杀会', '香港撒瑪利亞防止自殺會', 'Samaritans Hong Kong / SBHK', 'サマリタンズ香港'),
        number: '2389-2222',
        note: t('24 小时情绪危机热线（多语种 2896 0000）', '24 小時情緒危機熱線（多語種 2896 0000）', '24/7 hotline (multilingual: 2896 0000)', '24時間危機相談'),
      ),
    ],
  );

  final mo = HotlineRegion(
    id: 'mo',
    name: t('中国澳门', '澳門', 'Macau', 'マカオ'),
    entries: [
      HotlineEntry(
        label: t('紧急求助电话', '緊急求助熱線', 'Emergency Services', '緊急通報'),
        number: '999',
        note: t('医疗救护 / 治安警察 / 消防', '醫療救護 / 治安警察 / 消防', '24/7 emergency dispatch', '救急・警察・消防'),
        isEmergency: true,
      ),
      HotlineEntry(
        label: t('明爱生命热线', '明愛生命熱線', 'Caritas Macau Life Hope Hotline', 'カリタス・マカオ ライフライン'),
        number: '2852-5222',
        note: t('24 小时情绪辅导与危机支持', '24 小時情緒輔導與危機支援', '24/7 emotional crisis helpline', '24時間危機相談窓口'),
      ),
    ],
  );

  final jp = HotlineRegion(
    id: 'jp',
    name: t('日本', '日本', 'Japan', '日本'),
    entries: [
      HotlineEntry(
        label: t('急救医疗 / 救护车', '急救醫療 / 救護車', 'Ambulance & Fire Emergency', '救急車・消防'),
        number: '119',
        note: t('急诊救护车与中毒急救调度', '急診救護車與中毒急救調度', '24/7 emergency ambulance', '24時間救急要請'),
        isEmergency: true,
      ),
      HotlineEntry(
        label: t('紧急报警', '緊急報警', 'Police Emergency', '警察緊急通報'),
        number: '110',
        note: t('警察紧急出动热线', '警察緊急出動熱線', '24/7 emergency police', '24時間警察通報'),
        isEmergency: true,
      ),
      HotlineEntry(
        label: t('Yorisoi 多语种热线 (よりそい)', 'Yorisoi 多語種熱線 (よりそい)', 'Yorisoi 24h Multilingual Hotline', 'よりそいホットライン（24時間・多言語対応）'),
        number: '0120-279-338',
        note: t('24 小时免费心理与生活危机支持（含外语通道）', '24 小時免費心理與生活危機支援', '24/7 toll-free crisis support', '24時間無料相談・外国語ガイダンスあり'),
      ),
      HotlineEntry(
        label: t('心理健康统一咨询热线 (こころの健康相談)', '心理健康統一諮詢熱線', 'Kokoro Mental Health Dial', 'こころの健康相談統一ダイヤル'),
        number: '0570-064-556',
        note: t('日本全国精神健康与危机咨询专线', '日本全國精神健康與危機諮詢專線', 'Nationwide prefectural mental health line', '全国の精神保健福祉センター相談窓口'),
      ),
    ],
  );

  final usCa = HotlineRegion(
    id: 'us',
    name: t('美国 / 加拿大', '美國 / 加拿大', 'United States & Canada', 'アメリカ・カナダ'),
    entries: [
      HotlineEntry(
        label: t('911 紧急急救', '911 緊急急救', '911 Emergency (EMS / Fire / Police)', '911 緊急通報'),
        number: '911',
        note: t('危及生命的急性症状请立即拨打', '危及生命的急性症狀請立即撥打', 'Call immediately for life-threatening symptoms', '生命に関わる症状の際は直ちに発信'),
        isEmergency: true,
      ),
      HotlineEntry(
        label: t('美国中毒控制中心 (Poison Control)', '美國中毒控制中心', 'US Poison Help Line', '米国中毒管理センター'),
        number: '1-800-222-1222',
        note: t('24 小时免费药物过量与相互作用急诊指导', '24 小時免費藥物過量與交互作用急診指導', '24/7 confidential toxicology & overdose guidance', '24時間無料・薬物過剰摂取/相互作用相談'),
        isEmergency: true,
      ),
      HotlineEntry(
        label: t('988 心理危机与自杀预防热线', '988 心理危機援助熱線', '988 Suicide & Crisis Lifeline', '988 メンタルヘルス・危機ライン'),
        number: '988',
        note: t('24 小时免费精神心理危机支持（美加通用）', '24 小時免費精神心理危機支援', '24/7 free & confidential crisis support', '24時間無料メンタル危機相談'),
      ),
    ],
  );

  final uk = HotlineRegion(
    id: 'uk',
    name: t('英国', '英國', 'United Kingdom', 'イギリス'),
    entries: [
      HotlineEntry(
        label: t('999 紧急急救', '999 緊急急救', '999 Emergency Services', '999 緊急通報'),
        number: '999',
        note: t('医疗急症 / 救护车调度', '醫療急症 / 救護車調度', '24/7 ambulance & life-threatening emergencies', '24時間救急車・緊急対応'),
        isEmergency: true,
      ),
      HotlineEntry(
        label: t('NHS 111 医疗指导', 'NHS 111 醫療指導', 'NHS 111 Non-Emergency Medical Advice', 'NHS 111 医療相談'),
        number: '111',
        note: t('24 小时国民医疗体系专业分诊咨询', '24 小時國民醫療體系專業分診諮詢', '24/7 urgent clinical triage & mental health', '24時間医療トリアージ・受診相談'),
      ),
      HotlineEntry(
        label: t('Samaritans 心理援助热线', 'Samaritans 心理援助熱線', 'Samaritans Helpline', 'サマリタンズ英国'),
        number: '116-123',
        note: t('24 小时免费情绪与危机倾听支持', '24 小時免費情緒與危機傾聽支持', '24/7 free confidential emotional support', '24時間無料メンタルサポート'),
      ),
    ],
  );

  final euAu = HotlineRegion(
    id: 'eu_au',
    name: t('欧盟 / 澳大利亚', '歐盟 / 澳洲', 'Europe & Australia', '欧州・オーストラリア'),
    entries: [
      HotlineEntry(
        label: t('欧盟统一急救号码', '歐盟統一急救號碼', 'EU-wide Emergency (112)', 'EU共通緊急通報 (112)'),
        number: '112',
        note: t('欧洲全境医疗急救与救援调度', '歐洲全境醫療急救與救援調度', '24/7 pan-European emergency dispatch', '欧州全域24時間緊急通報'),
        isEmergency: true,
      ),
      HotlineEntry(
        label: t('澳大利亚 000 急救', '澳洲 000 急救', 'Australia Emergency (000)', 'オーストラリア緊急 (000)'),
        number: '000',
        note: t('澳大利亚全国急救与救护车', '澳洲全國急救與救護車', '24/7 ambulance, fire & police', 'オーストラリア救急通報'),
        isEmergency: true,
      ),
      HotlineEntry(
        label: t('澳大利亚 Lifeline 心理热线', '澳洲 Lifeline 心理熱線', 'Lifeline Australia Crisis Support', 'ライフライン・オーストラリア'),
        number: '13-11-14',
        note: t('24 小时危机介入与心理支持', '24 小時危機介入與心理支援', '24/7 crisis support & suicide prevention', '24時間危機サポート'),
      ),
    ],
  );

  return switch (loc) {
    VlLocale.zhTW => [tw, hk, mo, cn, jp, usCa, uk, euAu],
    VlLocale.ja => [jp, usCa, cn, tw, hk, uk, euAu, mo],
    VlLocale.en => [usCa, uk, euAu, cn, tw, hk, jp, mo],
    VlLocale.zhCN => [cn, hk, mo, tw, jp, usCa, uk, euAu],
  };
}

class HighRiskMedicalPromptBar extends StatelessWidget {
  const HighRiskMedicalPromptBar({
    super.key,
    this.compact = false,
  });

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ctrl = ValenceScope.of(context);
    final t = context.vl;
    final scale = context.vlScale;
    final eMsg = ctrl.messages.emergency;
    const dangerColor = Color(0xFFDC2626);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => showEmergencyHelpSheet(context),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 9 : 11,
          vertical: compact ? 7 : 9,
        ),
        decoration: BoxDecoration(
          color: dangerColor.withValues(alpha: 0.12),
          border: Border.all(color: dangerColor.withValues(alpha: 0.55)),
        ),
        child: Row(
          children: [
            const VlIcon('phone', size: 14, color: dangerColor),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    eMsg.promptTitle,
                    style: TextStyle(
                      color: dangerColor,
                      fontSize: compact ? scale.fontXs : scale.fontSm,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    eMsg.promptSub,
                    style: TextStyle(
                      color: t.textSecondary,
                      fontSize: scale.fontXs,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const VlIcon('chevron-right', size: 13, color: dangerColor),
          ],
        ),
      ),
    );
  }
}

Future<void> showEmergencyHelpSheet(BuildContext context) async {
  final ctrl = ValenceScope.of(context);
  final regions = buildLocalizedHotlineRegions(ctrl.locale.locale);

  Future<void> dialOrCopy(BuildContext ctx, String rawNumber) async {
    final eMsg = ctrl.messages.emergency;
    final cleaned = rawNumber.replaceAll(RegExp(r'[^0-9+]'), '');
    final uri = Uri(scheme: 'tel', path: cleaned);
    var launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }
    if (!launched) {
      await Clipboard.setData(ClipboardData(text: rawNumber));
      ctrl.toast.show(
        eMsg.copiedToast(rawNumber),
        tone: VlToastTone.info,
      );
    }
  }

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) {
      final t = sheetCtx.vl;
      final scale = sheetCtx.vlScale;
      final eMsg = ctrl.messages.emergency;
      final maxH = MediaQuery.sizeOf(sheetCtx).height * 0.86;
      const dangerColor = Color(0xFFDC2626);

      return Center(
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 560, maxHeight: maxH),
          child: Container(
            decoration: BoxDecoration(
              color: t.bgBase,
              border: Border(
                top: BorderSide(color: t.dividerStrong),
                left: BorderSide(color: t.dividerStrong),
                right: BorderSide(color: t.dividerStrong),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(height: 3, color: dangerColor),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
                  decoration: BoxDecoration(
                    color: t.bgSurface,
                    border: Border(
                      bottom: BorderSide(color: t.dividerHairline),
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 34,
                        height: 3,
                        margin: const EdgeInsets.only(bottom: 8),
                        color: t.dividerStrong,
                      ),
                      Row(
                        children: [
                          const VlIcon('phone', size: 15, color: dangerColor),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              eMsg.sheetTitle,
                              style: TextStyle(
                                color: t.textPrimary,
                                fontSize: scale.fontLg,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          VlIconButton(
                            icon: 'close',
                            size: VlIconButtonSize.sm,
                            morphOnHover: true,
                            onPressed: () => Navigator.of(sheetCtx).pop(),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: VlScrollArea(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: dangerColor.withValues(alpha: 0.09),
                            border: const Border(
                              left: BorderSide(color: dangerColor, width: 3),
                            ),
                          ),
                          child: Text(
                            eMsg.sheetBanner,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: scale.fontSm,
                              height: 1.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        for (final region in regions) ...[
                          Container(
                            decoration: BoxDecoration(
                              color: t.bgSurface,
                              border: Border.all(color: t.dividerHairline),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 7,
                                  ),
                                  color: t.bgActivity,
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 3,
                                        height: 12,
                                        color: t.primary.base,
                                      ),
                                      const SizedBox(width: 7),
                                      Expanded(
                                        child: Text(
                                          region.name,
                                          style: TextStyle(
                                            color: t.textPrimary,
                                            fontSize: scale.fontSm,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                for (var i = 0;
                                    i < region.entries.length;
                                    i++) ...[
                                  if (i > 0)
                                    Divider(
                                      height: 1,
                                      thickness: 1,
                                      color: t.dividerHairline,
                                    ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 9,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                region.entries[i].label,
                                                style: TextStyle(
                                                  color: t.textPrimary,
                                                  fontSize: scale.fontSm,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                region.entries[i].note,
                                                style: TextStyle(
                                                  color: t.textMuted,
                                                  fontSize: scale.fontXs,
                                                  height: 1.35,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        GestureDetector(
                                          onTap: () => dialOrCopy(
                                            sheetCtx,
                                            region.entries[i].number,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: region.entries[i].isEmergency
                                                  ? dangerColor
                                                  : t.primary.base,
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const VlIcon(
                                                  'phone',
                                                  size: 12,
                                                  color: Colors.white,
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  region.entries[i].number,
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: scale.fontXs,
                                                    fontWeight: FontWeight.w800,
                                                    fontFeatures: const [
                                                      FontFeature.tabularFigures(),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
