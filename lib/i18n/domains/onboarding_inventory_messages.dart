import 'package:valance_ui/valance_ui.dart';

class OnboardingInventoryMessages {
  const OnboardingInventoryMessages({
    // Onboarding flow
    required this.onboardingBrandTag,
    required this.stepCounter,
    required this.stepDisclaimerTitle,
    required this.stepThemeTitle,
    required this.stepFocusTitle,
    required this.stepFeaturesTitle,
    required this.stepLibrariesTitle,
    required this.backBtn,
    required this.nextBtn,
    required this.finishBtn,
    required this.emergencyHotlineBtn,
    // Step 2: Theme
    required this.themeSubtitle,
    required this.paletteSectionLabel,
    // Step 3: Usage Focus
    required this.focusSubtitle,
    required this.focusHrtTitle,
    required this.focusHrtDesc,
    required this.focusMedicationTitle,
    required this.focusMedicationDesc,
    required this.focusComprehensiveTitle,
    required this.focusComprehensiveDesc,
    required this.focusFeelingsOnlyTitle,
    required this.focusFeelingsOnlyDesc,
    required this.usageFocusLabel,
    required this.usageFocusShortHrt,
    required this.usageFocusShortMedication,
    required this.usageFocusShortComprehensive,
    required this.usageFocusShortFeelingsOnly,
    required this.hrtSubModeLabel,
    // Step 4: Feature Toggles
    required this.featuresSubtitle,
    required this.autoDeductTitle,
    required this.autoDeductDesc,
    // Step 5: Substance Libraries
    required this.librariesSubtitle,
    required this.librariesGateNotice,
    required this.coreLibraryTitle,
    required this.coreLibrarySubtitle,
    required this.coreLibraryAlwaysOnBadge,
    required this.coreLibraryDisclaimerPoints,
    required this.viewDisclaimerBtn,
    required this.disclaimerConfirmEnableBtn,
    required this.libraryEnabledBadge,
    required this.libraryDisabledBadge,
    required this.replayOnboardingBtn,
    // Inventory
    required this.inventoryTitle,
    required this.inventorySubtitle,
    required this.inventoryAddBtn,
    required this.inventoryEditTitle,
    required this.inventoryAddTitle,
    required this.inventoryEmptyTitle,
    required this.inventoryEmptyDesc,
    required this.inventoryTotalItems,
    required this.inventoryLowStockCount,
    required this.inventoryExpiringCount,
    required this.inventoryFilterAll,
    required this.inventoryFilterLow,
    required this.inventoryFilterExpiring,
    required this.inventorySearchHint,
    required this.inventoryQuantityLabel,
    required this.inventoryUnitLabel,
    required this.inventoryStrengthLabel,
    required this.inventoryStrengthHint,
    required this.inventoryThresholdLabel,
    required this.inventoryExpiryLabel,
    required this.inventoryExpiryHint,
    required this.inventoryNoteLabel,
    required this.inventoryNoteHint,
    required this.inventoryItemAutoDeductLabel,
    required this.inventorySaveBtn,
    required this.inventoryRestockBtn,
    required this.inventoryRestockTitle,
    required this.inventoryRestockAmountLabel,
    required this.inventoryDeleteBtn,
    required this.inventoryLowStockBadge,
    required this.inventoryExpiredBadge,
    required this.inventoryExpiringSoonBadge,
    required this.inventoryDaysLeft,
    required this.inventoryTotalMass,
    required this.inventoryPickDrugLabel,
    required this.inventoryPickDrugHint,
    required this.inventorySavedToast,
    required this.inventoryDeletedToast,
    required this.inventoryRestockedToast,
    required this.inventoryLowStockToast,
    required this.inventoryUnitTablet,
    required this.inventoryUnitCapsule,
    required this.inventoryUnitVial,
    required this.inventoryUnitPatch,
  });

  final String onboardingBrandTag;
  final String Function(int current, int total) stepCounter;
  final String stepDisclaimerTitle;
  final String stepThemeTitle;
  final String stepFocusTitle;
  final String stepFeaturesTitle;
  final String stepLibrariesTitle;
  final String backBtn;
  final String nextBtn;
  final String finishBtn;
  final String emergencyHotlineBtn;

  final String themeSubtitle;
  final String paletteSectionLabel;

  final String focusSubtitle;
  final String focusHrtTitle;
  final String focusHrtDesc;
  final String focusMedicationTitle;
  final String focusMedicationDesc;
  final String focusComprehensiveTitle;
  final String focusComprehensiveDesc;
  final String focusFeelingsOnlyTitle;
  final String focusFeelingsOnlyDesc;
  final String usageFocusLabel;
  final String usageFocusShortHrt;
  final String usageFocusShortMedication;
  final String usageFocusShortComprehensive;
  final String usageFocusShortFeelingsOnly;
  final String hrtSubModeLabel;

  final String featuresSubtitle;
  final String autoDeductTitle;
  final String autoDeductDesc;

  final String librariesSubtitle;
  final String librariesGateNotice;
  final String coreLibraryTitle;
  final String coreLibrarySubtitle;
  final String coreLibraryAlwaysOnBadge;
  final List<String> coreLibraryDisclaimerPoints;
  final String viewDisclaimerBtn;
  final String disclaimerConfirmEnableBtn;
  final String libraryEnabledBadge;
  final String libraryDisabledBadge;
  final String replayOnboardingBtn;

  final String inventoryTitle;
  final String inventorySubtitle;
  final String inventoryAddBtn;
  final String inventoryEditTitle;
  final String inventoryAddTitle;
  final String inventoryEmptyTitle;
  final String inventoryEmptyDesc;
  final String inventoryTotalItems;
  final String inventoryLowStockCount;
  final String inventoryExpiringCount;
  final String inventoryFilterAll;
  final String inventoryFilterLow;
  final String inventoryFilterExpiring;
  final String inventorySearchHint;
  final String inventoryQuantityLabel;
  final String inventoryUnitLabel;
  final String inventoryStrengthLabel;
  final String inventoryStrengthHint;
  final String inventoryThresholdLabel;
  final String inventoryExpiryLabel;
  final String inventoryExpiryHint;
  final String inventoryNoteLabel;
  final String inventoryNoteHint;
  final String inventoryItemAutoDeductLabel;
  final String inventorySaveBtn;
  final String inventoryRestockBtn;
  final String inventoryRestockTitle;
  final String inventoryRestockAmountLabel;
  final String inventoryDeleteBtn;
  final String inventoryLowStockBadge;
  final String inventoryExpiredBadge;
  final String inventoryExpiringSoonBadge;
  final String Function(int days) inventoryDaysLeft;
  final String Function(String massStr) inventoryTotalMass;
  final String inventoryPickDrugLabel;
  final String inventoryPickDrugHint;
  final String inventorySavedToast;
  final String inventoryDeletedToast;
  final String inventoryRestockedToast;
  final String Function(String drugName, String remaining) inventoryLowStockToast;
  final String inventoryUnitTablet;
  final String inventoryUnitCapsule;
  final String inventoryUnitVial;
  final String inventoryUnitPatch;
}

final Map<VlLocale, OnboardingInventoryMessages> kOnboardingInventoryMessages =
    {
      VlLocale.zhCN: OnboardingInventoryMessages(
        onboardingBrandTag: '首次使用设置向导',
        stepCounter: (cur, tot) => '步骤 $cur / $tot',
        stepDisclaimerTitle: '使用前免责声明',
        stepThemeTitle: '外观与主题',
        stepFocusTitle: '使用倾向',
        stepFeaturesTitle: '功能开关',
        stepLibrariesTitle: '选择物质库',
        backBtn: '上一步',
        nextBtn: '下一步',
        finishBtn: '完成并进入应用',
        emergencyHotlineBtn: '紧急医疗与心理援助热线',
        themeSubtitle: '选择界面语言、深浅模式与主题配色，所有外观改动将实时生效。',
        paletteSectionLabel: '主题配色方案',
        focusSubtitle: '告诉我们你的主要记录场景，我们将为你预设最合适的视图、参考区间与模块开关（随时可在设置修改）。',
        focusHrtTitle: 'HRT 内分泌与激素管理',
        focusHrtDesc: '专注雌二醇 / 睾酮 / 抗雄药物浓度曲线、目标血药区间、注射周期与血检校准。',
        focusMedicationTitle: '常规处方与日常用药',
        focusMedicationDesc: '聚焦每日用药计划、依从性追踪、药物库存提醒与基础相互作用检查。',
        focusComprehensiveTitle: '综合药理与情绪状态追踪',
        focusComprehensiveDesc: '同时启用药代/药效曲线、耐受模型、感受坐标记录、受体负荷与完整洞察。',
        focusFeelingsOnlyTitle: '仅记录感受与情绪节律',
        focusFeelingsOnlyDesc: '不记录药物，专注四象限感受速记、每日情绪波形时间轴与无用药复盘洞察（随时可在设置开启药库）。',
        usageFocusLabel: '使用模式',
        usageFocusShortHrt: 'HRT',
        usageFocusShortMedication: '日常用药',
        usageFocusShortComprehensive: '综合模式',
        usageFocusShortFeelingsOnly: '仅记录感受',
        hrtSubModeLabel: '默认激素目标区间',
        featuresSubtitle: '按需开启或关闭首页卡片与核心自动化功能，保持界面简洁专注。',
        autoDeductTitle: '记录用药时自动扣减库存',
        autoDeductDesc: '开启后，每次记录或应用计划用药时，自动从对应药物库存中扣除相应剂量或片数。',
        librariesSubtitle: '按需开启你需要记录的物质分类库。基础内分泌与常规药库默认可用；扩展精神活性物质库均需逐项阅读并确认风险声明后方可开启。',
        librariesGateNotice: '为保障安全与合规，开启任意扩展物质库前均会展示该分类的专属免责与风险提示，需单独确认后才加载数据。',
        coreLibraryTitle: '基础医疗与内分泌库（HRT / OTC / 常规处方）',
        coreLibrarySubtitle: '包含内分泌激素制剂、常见非处方药、营养补剂及常用临床基础处方药。',
        coreLibraryAlwaysOnBadge: '默认基础库',
        coreLibraryDisclaimerPoints: const [
          '基础库中的药代动力学参数来源于公开文献与药品说明书均值，个体吸收与代谢存在显著差异。',
          'HRT 目标区间与浓度曲线仅作个人记录与与医生沟通的参考，不可替代静脉抽血化验与专科医嘱。',
          '请勿依据本软件模拟曲线自行更改处方剂量或中断治疗。',
        ],
        viewDisclaimerBtn: '查看免责声明',
        disclaimerConfirmEnableBtn: '我已阅读并开启此物质库',
        libraryEnabledBadge: '已开启',
        libraryDisabledBadge: '未开启',
        replayOnboardingBtn: '重新打开初始化设置向导',
        inventoryTitle: '药物库存',
        inventorySubtitle: '管理手头药物余量、每单位规格、低库存预警与效期，记录用药时可自动扣减。',
        inventoryAddBtn: '添加库存',
        inventoryEditTitle: '编辑库存条目',
        inventoryAddTitle: '新增库存条目',
        inventoryEmptyTitle: '暂无药物库存记录',
        inventoryEmptyDesc: '添加你常备的药物规格与余量后，系统可估算剩余可用天数并在低库存时提醒补货。',
        inventoryTotalItems: '在管品种',
        inventoryLowStockCount: '低库存',
        inventoryExpiringCount: '临期/过期',
        inventoryFilterAll: '全部',
        inventoryFilterLow: '低库存',
        inventoryFilterExpiring: '临期',
        inventorySearchHint: '搜索药名或备注...',
        inventoryQuantityLabel: '当前余量',
        inventoryUnitLabel: '库存单位',
        inventoryStrengthLabel: '每单位含量 (mg，选填)',
        inventoryStrengthHint: '例如 2 mg/片 或 40 mg/mL，用于按剂量自动换算扣减',
        inventoryThresholdLabel: '低库存预警线',
        inventoryExpiryLabel: '有效期 (YYYY-MM-DD，选填)',
        inventoryExpiryHint: '例如 2027-06-30',
        inventoryNoteLabel: '包装/批次备注（选填）',
        inventoryNoteHint: '例如 补佳乐 2mg×21片 / 避光冷藏',
        inventoryItemAutoDeductLabel: '该条目参与用药自动扣减',
        inventorySaveBtn: '保存库存',
        inventoryRestockBtn: '补货',
        inventoryRestockTitle: '补充库存',
        inventoryRestockAmountLabel: '新增数量',
        inventoryDeleteBtn: '删除',
        inventoryLowStockBadge: '低库存',
        inventoryExpiredBadge: '已过期',
        inventoryExpiringSoonBadge: '即将过期',
        inventoryDaysLeft: (d) => '约可用 $d 天',
        inventoryTotalMass: (m) => '折合 $m',
        inventoryPickDrugLabel: '关联药物',
        inventoryPickDrugHint: '输入名称选择药物...',
        inventorySavedToast: '库存已保存',
        inventoryDeletedToast: '已删除库存条目',
        inventoryRestockedToast: '补货已完成',
        inventoryLowStockToast: (name, rem) => '$name 库存偏低（剩余 $rem）',
        inventoryUnitTablet: '片',
        inventoryUnitCapsule: '粒',
        inventoryUnitVial: '支',
        inventoryUnitPatch: '贴',
      ),
      VlLocale.zhTW: OnboardingInventoryMessages(
        onboardingBrandTag: '首次使用設定精靈',
        stepCounter: (cur, tot) => '步驟 $cur / $tot',
        stepDisclaimerTitle: '使用前免責聲明',
        stepThemeTitle: '外觀與主題',
        stepFocusTitle: '使用傾向',
        stepFeaturesTitle: '功能開關',
        stepLibrariesTitle: '選擇物質庫',
        backBtn: '上一步',
        nextBtn: '下一步',
        finishBtn: '完成並進入應用',
        emergencyHotlineBtn: '緊急醫療與心理援助熱線',
        themeSubtitle: '選擇介面語言、深淺模式與主題配色，所有外觀改動將即時生效。',
        paletteSectionLabel: '主題配色方案',
        focusSubtitle: '告訴我們你的主要記錄情境，系統將預設合適的檢視、參考區間與模組開關（隨時可於設定修改）。',
        focusHrtTitle: 'HRT 內分泌與荷爾蒙管理',
        focusHrtDesc: '專注雌二醇 / 睪固酮 / 抗雄藥物濃度曲線、目標血藥區間、注射週期與抽血校準。',
        focusMedicationTitle: '常規處方與日常用藥',
        focusMedicationDesc: '聚焦每日用藥計畫、依從性追蹤、藥物庫存提醒與基礎交互作用檢查。',
        focusComprehensiveTitle: '綜合藥理與情緒狀態追蹤',
        focusComprehensiveDesc: '同時啟用藥代/藥效曲線、耐受模型、感受座標記錄、受體負荷與完整洞察。',
        focusFeelingsOnlyTitle: '僅記錄感受與情緒節律',
        focusFeelingsOnlyDesc: '不記錄藥物，專注四象限感受速記、每日情緒波形時間軸與無用藥復盤洞察（隨時可於設定開啟藥庫）。',
        usageFocusLabel: '使用模式',
        usageFocusShortHrt: 'HRT',
        usageFocusShortMedication: '日常用藥',
        usageFocusShortComprehensive: '綜合模式',
        usageFocusShortFeelingsOnly: '僅記錄感受',
        hrtSubModeLabel: '預設荷爾蒙目標區間',
        featuresSubtitle: '依需求開啟或關閉首頁卡片與自動化功能，保持介面清晰專注。',
        autoDeductTitle: '記錄用藥時自動扣減庫存',
        autoDeductDesc: '開啟後，每次記錄或套用計畫用藥時，自動從對應藥物庫存扣除劑量或顆數。',
        librariesSubtitle: '依需求開啟物質分類庫。基礎內分泌與常規藥庫預設可用；擴充精神活性物質庫需逐項確認免責聲明後才可開啟。',
        librariesGateNotice: '為保障安全與合規，開啟任何擴充物質庫前均會顯示該分類的專屬免責與風險提示，確認後方會載入資料。',
        coreLibraryTitle: '基礎醫療與內分泌庫（HRT / OTC / 常規處方）',
        coreLibrarySubtitle: '包含內分泌荷爾蒙製劑、常見非處方藥、保健補充品與常用基礎處方藥。',
        coreLibraryAlwaysOnBadge: '預設基礎庫',
        coreLibraryDisclaimerPoints: const [
          '基礎庫中的藥物動力學參數來自公開文獻與藥品仿單均值，個體吸收與代謝差異顯著。',
          'HRT 目標區間與濃度曲線僅供個人記錄與就醫溝通參考，不可取代抽血檢驗與醫師處方。',
          '請勿僅依模擬曲線自行更改處方劑量或中斷治療。',
        ],
        viewDisclaimerBtn: '查看免責聲明',
        disclaimerConfirmEnableBtn: '我已閱讀並開啟此物質庫',
        libraryEnabledBadge: '已開啟',
        libraryDisabledBadge: '未開啟',
        replayOnboardingBtn: '重新開啟初始化設定精靈',
        inventoryTitle: '藥物庫存',
        inventorySubtitle: '管理手邊藥物餘量、單顆/單支規格、低庫存預警與效期，記錄用藥時可自動扣減。',
        inventoryAddBtn: '新增庫存',
        inventoryEditTitle: '編輯庫存項目',
        inventoryAddTitle: '新增庫存項目',
        inventoryEmptyTitle: '尚無藥物庫存記錄',
        inventoryEmptyDesc: '新增常備藥物的規格與餘量後，系統可推估剩餘可用天數並在低庫存時提醒補貨。',
        inventoryTotalItems: '管理品項',
        inventoryLowStockCount: '低庫存',
        inventoryExpiringCount: '臨期/過期',
        inventoryFilterAll: '全部',
        inventoryFilterLow: '低庫存',
        inventoryFilterExpiring: '臨期',
        inventorySearchHint: '搜尋藥名或備註...',
        inventoryQuantityLabel: '目前餘量',
        inventoryUnitLabel: '庫存單位',
        inventoryStrengthLabel: '每單位含量 (mg，選填)',
        inventoryStrengthHint: '例如 2 mg/錠 或 40 mg/mL，用於依劑量自動換算扣減',
        inventoryThresholdLabel: '低庫存預警線',
        inventoryExpiryLabel: '有效期限 (YYYY-MM-DD，選填)',
        inventoryExpiryHint: '例如 2027-06-30',
        inventoryNoteLabel: '包裝/批次備註（選填）',
        inventoryNoteHint: '例如 2mg×21錠 / 避光保存',
        inventoryItemAutoDeductLabel: '此項目參與用藥自動扣減',
        inventorySaveBtn: '儲存庫存',
        inventoryRestockBtn: '補貨',
        inventoryRestockTitle: '補充庫存',
        inventoryRestockAmountLabel: '新增數量',
        inventoryDeleteBtn: '刪除',
        inventoryLowStockBadge: '低庫存',
        inventoryExpiredBadge: '已過期',
        inventoryExpiringSoonBadge: '即將過期',
        inventoryDaysLeft: (d) => '約可用 $d 天',
        inventoryTotalMass: (m) => '折合 $m',
        inventoryPickDrugLabel: '關聯藥物',
        inventoryPickDrugHint: '輸入名稱選擇藥物...',
        inventorySavedToast: '庫存已儲存',
        inventoryDeletedToast: '已刪除庫存項目',
        inventoryRestockedToast: '補貨已完成',
        inventoryLowStockToast: (name, rem) => '$name 庫存偏低（剩餘 $rem）',
        inventoryUnitTablet: '錠',
        inventoryUnitCapsule: '粒',
        inventoryUnitVial: '支',
        inventoryUnitPatch: '貼',
      ),
      VlLocale.en: OnboardingInventoryMessages(
        onboardingBrandTag: 'INITIAL SETUP WIZARD',
        stepCounter: (cur, tot) => 'Step $cur of $tot',
        stepDisclaimerTitle: 'Disclaimer Before Use',
        stepThemeTitle: 'Theme & Appearance',
        stepFocusTitle: 'Usage Focus',
        stepFeaturesTitle: 'Feature Toggles',
        stepLibrariesTitle: 'Substance Libraries',
        backBtn: 'Back',
        nextBtn: 'Continue',
        finishBtn: 'Finish Setup',
        emergencyHotlineBtn: 'Emergency & Crisis Hotlines',
        themeSubtitle:
            'Choose your language, light/dark mode, and color palette. All changes apply live.',
        paletteSectionLabel: 'Color Palette',
        focusSubtitle:
            'Pick how you primarily use Valence so we can preset relevant modules and reference ranges (changeable anytime in Settings).',
        focusHrtTitle: 'HRT & Endocrine Tracking',
        focusHrtDesc:
            'Focused on E2 / T / anti-androgen plasma curves, target ranges, injection cycles, and lab calibration.',
        focusMedicationTitle: 'Prescriptions & Daily Meds',
        focusMedicationDesc:
            'Focused on daily schedules, adherence streaks, medication stock alerts, and core interaction checks.',
        focusComprehensiveTitle: 'Full Pharmacology & Mood',
        focusComprehensiveDesc:
            'Enables PK/PD curves, receptor tolerance modeling, feelings coordinates, receptor load, and full insights.',
        focusFeelingsOnlyTitle: 'Feelings & Mood Rhythm Only',
        focusFeelingsOnlyDesc:
            'Skip medication tracking and focus on 4-quadrant mood check-ins, daily affect waves, and drug-free reflections (enable drug libraries anytime).',
        usageFocusLabel: 'Usage Mode',
        usageFocusShortHrt: 'HRT',
        usageFocusShortMedication: 'Daily Meds',
        usageFocusShortComprehensive: 'Full',
        usageFocusShortFeelingsOnly: 'Mood Only',
        hrtSubModeLabel: 'Default Hormone Target Range',
        featuresSubtitle:
            'Toggle home cards and automation features to match your workflow.',
        autoDeductTitle: 'Auto-deduct inventory on dose log',
        autoDeductDesc:
            'Automatically subtract logged or plan-applied doses from matching medication stock.',
        librariesSubtitle:
            'Choose which substance libraries to enable. Core medical & HRT data is included; each psychoactive library requires accepting its specific risk disclaimer before enabling.',
        librariesGateNotice:
            'For safety and compliance, enabling any extended library first displays its dedicated category disclaimer and waits for your explicit confirmation.',
        coreLibraryTitle: 'Core Medical & Endocrine (HRT / OTC / Rx)',
        coreLibrarySubtitle:
            'Includes endocrine hormones, common OTC medicines, supplements, and standard clinical prescriptions.',
        coreLibraryAlwaysOnBadge: 'Baseline',
        coreLibraryDisclaimerPoints: const [
          'Pharmacokinetic parameters in the core library reflect population literature averages and package inserts; individual absorption and clearance vary substantially.',
          'HRT target bands and curves are personal reference tools for clinician discussions and never replace blood assays or medical advice.',
          'Never alter prescribed regimens or stop therapy solely based on simulated curves.',
        ],
        viewDisclaimerBtn: 'View Disclaimer',
        disclaimerConfirmEnableBtn: 'I Understand & Enable Library',
        libraryEnabledBadge: 'Enabled',
        libraryDisabledBadge: 'Off',
        replayOnboardingBtn: 'Re-run Setup Wizard',
        inventoryTitle: 'Medication Inventory',
        inventorySubtitle:
            'Track remaining stock, per-unit strength, low-stock alerts, and expiry dates with optional auto-deduction.',
        inventoryAddBtn: 'Add Stock',
        inventoryEditTitle: 'Edit Inventory Item',
        inventoryAddTitle: 'Add Inventory Item',
        inventoryEmptyTitle: 'No inventory items yet',
        inventoryEmptyDesc:
            'Add your medications and quantities to estimate remaining days of supply and receive low-stock warnings.',
        inventoryTotalItems: 'Tracked',
        inventoryLowStockCount: 'Low Stock',
        inventoryExpiringCount: 'Expiring',
        inventoryFilterAll: 'All',
        inventoryFilterLow: 'Low Stock',
        inventoryFilterExpiring: 'Expiring',
        inventorySearchHint: 'Search medication or note...',
        inventoryQuantityLabel: 'Current Quantity',
        inventoryUnitLabel: 'Unit',
        inventoryStrengthLabel: 'Strength per unit (mg, optional)',
        inventoryStrengthHint: 'e.g. 2 mg/tab or 40 mg/mL for auto-deduction',
        inventoryThresholdLabel: 'Low-Stock Threshold',
        inventoryExpiryLabel: 'Expiry Date (YYYY-MM-DD, optional)',
        inventoryExpiryHint: 'e.g. 2027-06-30',
        inventoryNoteLabel: 'Package / Batch Note (optional)',
        inventoryNoteHint: 'e.g. Progynova 2mg x21 / keep cool',
        inventoryItemAutoDeductLabel: 'Auto-deduct this item when logging doses',
        inventorySaveBtn: 'Save Stock',
        inventoryRestockBtn: 'Restock',
        inventoryRestockTitle: 'Restock Medication',
        inventoryRestockAmountLabel: 'Quantity to add',
        inventoryDeleteBtn: 'Delete',
        inventoryLowStockBadge: 'Low Stock',
        inventoryExpiredBadge: 'Expired',
        inventoryExpiringSoonBadge: 'Expiring Soon',
        inventoryDaysLeft: (d) => '~$d d left',
        inventoryTotalMass: (m) => '≈ $m',
        inventoryPickDrugLabel: 'Substance',
        inventoryPickDrugHint: 'Search to pick a substance...',
        inventorySavedToast: 'Inventory saved',
        inventoryDeletedToast: 'Inventory item deleted',
        inventoryRestockedToast: 'Restocked successfully',
        inventoryLowStockToast: (name, rem) => '$name is low ($rem left)',
        inventoryUnitTablet: 'tab',
        inventoryUnitCapsule: 'cap',
        inventoryUnitVial: 'vial',
        inventoryUnitPatch: 'patch',
      ),
      VlLocale.ja: OnboardingInventoryMessages(
        onboardingBrandTag: '初期セットアップ',
        stepCounter: (cur, tot) => 'ステップ $cur / $tot',
        stepDisclaimerTitle: '使用前の免責事項',
        stepThemeTitle: 'テーマと外観',
        stepFocusTitle: '利用目的',
        stepFeaturesTitle: '機能スイッチ',
        stepLibrariesTitle: '物質ライブラリの選択',
        backBtn: '戻る',
        nextBtn: '次へ',
        finishBtn: '完了して開始',
        emergencyHotlineBtn: '緊急医療・相談窓口',
        themeSubtitle: '言語・ライト/ダーク・カラーパレットを選択します。変更は即時に反映されます。',
        paletteSectionLabel: 'カラーパレット',
        focusSubtitle: '主な利用目的を選ぶと、適切な表示や基準範囲を初期設定します（設定でいつでも変更可能）。',
        focusHrtTitle: 'HRT・内分泌ホルモン管理',
        focusHrtDesc: 'E2 / T / 抗アンドロゲンの血中濃度曲線、目標範囲、注射周期と血液検査校正に最適化。',
        focusMedicationTitle: '処方薬・日常の服薬管理',
        focusMedicationDesc: '毎日の服薬予定、アドヒアランス追跡、在庫管理、基本的な相互作用チェックに集中。',
        focusComprehensiveTitle: '総合薬理・気分トラッキング',
        focusComprehensiveDesc: 'PK/PD 曲線、耐性モデル、気分座標、受容体負荷、すべてのインサイトを有効化します。',
        focusFeelingsOnlyTitle: '気分・感情リズムのみ記録',
        focusFeelingsOnlyDesc:
            '服薬を記録せず、4象限の気分チェックイン・日々の感情波形・服薬なしの振り返りに集中します（薬庫はいつでも有効化可能）。',
        usageFocusLabel: '利用モード',
        usageFocusShortHrt: 'HRT',
        usageFocusShortMedication: '日常服薬',
        usageFocusShortComprehensive: '総合',
        usageFocusShortFeelingsOnly: '気分のみ',
        hrtSubModeLabel: 'デフォルト目標ホルモン範囲',
        featuresSubtitle: 'ホーム表示や自動在庫引き落としなどを好みに合わせて設定します。',
        autoDeductTitle: '服薬記録時に在庫を自動引き落とし',
        autoDeductDesc: '有効にすると、服薬を記録または予定から適用した際に対応する在庫から自動減算します。',
        librariesSubtitle:
            '必要な物質ライブラリを選択してください。基礎医療・HRT ライブラリは標準有効です。拡張ライブラリは各免責事項を確認・同意した後に有効化されます。',
        librariesGateNotice:
            '安全性と法令遵守のため、拡張ライブラリを有効化する前にカテゴリごとの免責事項が表示され、明示的な同意が必要です。',
        coreLibraryTitle: '基礎医療・内分泌ライブラリ（HRT / OTC / 一般処方）',
        coreLibrarySubtitle: '内分泌ホルモン製剤、一般OTC薬、サプリメント、標準的な処方薬を含みます。',
        coreLibraryAlwaysOnBadge: '標準ライブラリ',
        coreLibraryDisclaimerPoints: const [
          '基礎ライブラリの薬物動態パラメータは公開文献・添付文書の平均値であり、個人差が大きく生じます。',
          'HRT 目標範囲や曲線は医師との相談用メモであり、血液検査や医師の指示に代わるものではありません。',
          'シミュレーション曲線のみを根拠に処方量を変更・中止しないでください。',
        ],
        viewDisclaimerBtn: '免責事項を表示',
        disclaimerConfirmEnableBtn: '理解してライブラリを有効化',
        libraryEnabledBadge: '有効',
        libraryDisabledBadge: 'オフ',
        replayOnboardingBtn: '初期セットアップを再実行',
        inventoryTitle: '薬の在庫管理',
        inventorySubtitle: '残量・1単位あたりの含量・低在庫アラート・使用期限を管理し、服薬時に自動引き落としできます。',
        inventoryAddBtn: '在庫を追加',
        inventoryEditTitle: '在庫を編集',
        inventoryAddTitle: '在庫を新規登録',
        inventoryEmptyTitle: '在庫データがありません',
        inventoryEmptyDesc: '常備薬の規格と残量を登録すると、残り日数の推算や補充アラートを利用できます。',
        inventoryTotalItems: '登録数',
        inventoryLowStockCount: '低在庫',
        inventoryExpiringCount: '期限注意',
        inventoryFilterAll: 'すべて',
        inventoryFilterLow: '低在庫',
        inventoryFilterExpiring: '期限間近',
        inventorySearchHint: '薬名やメモを検索...',
        inventoryQuantityLabel: '現在残量',
        inventoryUnitLabel: '単位',
        inventoryStrengthLabel: '1単位あたりの含量 (mg・任意)',
        inventoryStrengthHint: '例: 2 mg/錠 または 40 mg/mL（自動換算用）',
        inventoryThresholdLabel: '低在庫アラート閾値',
        inventoryExpiryLabel: '使用期限 (YYYY-MM-DD・任意)',
        inventoryExpiryHint: '例: 2027-06-30',
        inventoryNoteLabel: '包装・ロットメモ（任意）',
        inventoryNoteHint: '例: 2mg×21錠 / 冷暗所保存',
        inventoryItemAutoDeductLabel: '服薬記録時に自動引き落とし対象にする',
        inventorySaveBtn: '保存',
        inventoryRestockBtn: '補充',
        inventoryRestockTitle: '在庫を補充',
        inventoryRestockAmountLabel: '追加数量',
        inventoryDeleteBtn: '削除',
        inventoryLowStockBadge: '残量少',
        inventoryExpiredBadge: '期限切れ',
        inventoryExpiringSoonBadge: '期限間近',
        inventoryDaysLeft: (d) => '残り約 $d 日',
        inventoryTotalMass: (m) => '計 $m',
        inventoryPickDrugLabel: '対象の薬',
        inventoryPickDrugHint: '薬名を検索して選択...',
        inventorySavedToast: '在庫を保存しました',
        inventoryDeletedToast: '在庫項目を削除しました',
        inventoryRestockedToast: '補充しました',
        inventoryLowStockToast: (name, rem) => '$name の在庫が少なくなっています（残 $rem）',
        inventoryUnitTablet: '錠',
        inventoryUnitCapsule: '粒',
        inventoryUnitVial: '本',
        inventoryUnitPatch: '枚',
      ),
    };

OnboardingInventoryMessages getOnboardingInventoryMessages(VlLocale locale) =>
    kOnboardingInventoryMessages[locale] ??
    kOnboardingInventoryMessages[VlLocale.zhCN]!;
