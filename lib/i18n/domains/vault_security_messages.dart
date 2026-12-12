import 'package:valance_ui/valance_ui.dart';

class VaultSecurityMessages {
  const VaultSecurityMessages({
    required this.sectionTitle,
    required this.encryptedBadge,
    required this.autoKeyStatus,
    required this.passphraseLockActiveStatus,
    required this.cipherLine,
    required this.autoKeyHint,
    required this.passphraseLockHint,
    required this.enableLockBtn,
    required this.changePassphraseBtn,
    required this.disableLockBtn,
    required this.lockNowBtn,
    required this.enableDialogTitle,
    required this.enableDialogDesc,
    required this.changeDialogTitle,
    required this.changeDialogDesc,
    required this.disableDialogTitle,
    required this.disableDialogDesc,
    required this.currentPassphraseLabel,
    required this.newPassphraseLabel,
    required this.confirmPassphraseLabel,
    required this.passphrasePlaceholder,
    required this.passphraseTooShortError,
    required this.passphraseMismatchError,
    required this.wrongPassphraseError,
    required this.enableSuccessToast,
    required this.changeSuccessToast,
    required this.disableSuccessToast,
    required this.lockedToast,
    required this.lockScreenTitle,
    required this.lockScreenSubtitle,
    required this.unlockBtn,
    required this.unlockingBtn,
    required this.forgotPassphraseBtn,
    required this.resetVaultDialogTitle,
    required this.resetVaultDialogDesc,
    required this.resetVaultConfirmBtn,
    required this.resetVaultSuccessToast,
    required this.cancelBtn,
    required this.confirmBtn,
    required this.operationFailedError,
    required this.blurInBackgroundLabel,
    required this.blurInBackgroundHint,
  });

  final String sectionTitle;
  final String encryptedBadge;
  final String autoKeyStatus;
  final String passphraseLockActiveStatus;
  final String Function(String cipher) cipherLine;
  final String autoKeyHint;
  final String passphraseLockHint;
  final String enableLockBtn;
  final String changePassphraseBtn;
  final String disableLockBtn;
  final String lockNowBtn;
  final String enableDialogTitle;
  final String enableDialogDesc;
  final String changeDialogTitle;
  final String changeDialogDesc;
  final String disableDialogTitle;
  final String disableDialogDesc;
  final String currentPassphraseLabel;
  final String newPassphraseLabel;
  final String confirmPassphraseLabel;
  final String passphrasePlaceholder;
  final String passphraseTooShortError;
  final String passphraseMismatchError;
  final String wrongPassphraseError;
  final String enableSuccessToast;
  final String changeSuccessToast;
  final String disableSuccessToast;
  final String lockedToast;
  final String lockScreenTitle;
  final String lockScreenSubtitle;
  final String unlockBtn;
  final String unlockingBtn;
  final String forgotPassphraseBtn;
  final String resetVaultDialogTitle;
  final String resetVaultDialogDesc;
  final String resetVaultConfirmBtn;
  final String resetVaultSuccessToast;
  final String cancelBtn;
  final String confirmBtn;
  final String operationFailedError;
  final String blurInBackgroundLabel;
  final String blurInBackgroundHint;
}

final VaultSecurityMessages _zhCn = VaultSecurityMessages(
  sectionTitle: '数据库加密与应用锁',
  encryptedBadge: '全库加密',
  autoKeyStatus: '自动设备密钥（无感加密）',
  passphraseLockActiveStatus: '应用口令锁已开启',
  cipherLine: (c) => 'Drift + SQLite3MultipleCiphers（算法：$c）',
  autoKeyHint: '全部用户数据已通过设备安全存储中的随机 256-bit 密钥整库加密，不再以明文 JSON 落盘。',
  passphraseLockHint: '未加密密钥已从设备安全存储移除；每次启动需输入应用口令解锁本地数据库。',
  enableLockBtn: '开启应用口令锁',
  changePassphraseBtn: '修改口令',
  disableLockBtn: '关闭口令锁',
  lockNowBtn: '立即锁定',
  enableDialogTitle: '开启应用口令锁',
  enableDialogDesc:
      '开启后，系统安全存储中的自动密钥将被口令加密包裹并移除，每次启动需输入口令。请牢记口令——由于数据纯本地加密，忘记口令将无法找回数据库。',
  changeDialogTitle: '修改应用口令',
  changeDialogDesc: '验证当前口令后，使用新口令重新包裹本地数据库密钥。',
  disableDialogTitle: '关闭应用口令锁',
  disableDialogDesc: '验证当前口令后将恢复为设备安全存储自动解锁，数据库文件仍保持全库加密。',
  currentPassphraseLabel: '当前口令',
  newPassphraseLabel: '新口令（至少 4 位）',
  confirmPassphraseLabel: '确认新口令',
  passphrasePlaceholder: '请输入口令',
  passphraseTooShortError: '口令至少需要 4 个字符',
  passphraseMismatchError: '两次输入的口令不一致',
  wrongPassphraseError: '口令错误，请重试',
  enableSuccessToast: '已开启应用口令锁',
  changeSuccessToast: '应用口令已更新',
  disableSuccessToast: '已关闭应用口令锁（保持自动加密）',
  lockedToast: '已锁定数据库',
  lockScreenTitle: 'Valence 已锁定',
  lockScreenSubtitle: '本地数据库处于全库加密状态，请输入应用口令以解锁。',
  unlockBtn: '解锁',
  unlockingBtn: '正在解密…',
  forgotPassphraseBtn: '忘记口令？重置本地加密数据',
  resetVaultDialogTitle: '重置并清空全部本地数据？',
  resetVaultDialogDesc:
      '由于数据库密钥仅由你的口令保护，无法恢复忘记的口令。确认重置将永久删除本地加密数据库（包含用药记录、化验、方案、感受与库存），并重新创建空白加密库。',
  resetVaultConfirmBtn: '确认永久清空',
  resetVaultSuccessToast: '已重置并创建新的加密数据库',
  cancelBtn: '取消',
  confirmBtn: '确认',
  operationFailedError: '操作失败，请重试',
  blurInBackgroundLabel: '进入后台时模糊画面',
  blurInBackgroundHint: '切换任务或退至后台时自动模糊界面内容，保护屏幕隐私。',
);

final VaultSecurityMessages _zhTw = VaultSecurityMessages(
  sectionTitle: '資料庫加密與應用鎖',
  encryptedBadge: '全庫加密',
  autoKeyStatus: '自動裝置金鑰（無感加密）',
  passphraseLockActiveStatus: '應用口令鎖已開啟',
  cipherLine: (c) => 'Drift + SQLite3MultipleCiphers（演算法：$c）',
  autoKeyHint: '全部使用者資料已透過裝置安全儲存中的隨機 256-bit 金鑰整庫加密，不再以明文 JSON 落盤。',
  passphraseLockHint: '未加密金鑰已自裝置安全儲存移除；每次啟動需輸入應用口令解鎖本機資料庫。',
  enableLockBtn: '開啟應用口令鎖',
  changePassphraseBtn: '修改口令',
  disableLockBtn: '關閉口令鎖',
  lockNowBtn: '立即鎖定',
  enableDialogTitle: '開啟應用口令鎖',
  enableDialogDesc:
      '開啟後，系統安全儲存中的自動金鑰將改以口令加密封裝並移除，每次啟動需輸入口令。請務必牢記——資料為純本機加密，忘記口令將無法找回資料庫。',
  changeDialogTitle: '修改應用口令',
  changeDialogDesc: '驗證目前口令後，以新口令重新封裝本機資料庫金鑰。',
  disableDialogTitle: '關閉應用口令鎖',
  disableDialogDesc: '驗證目前口令後將恢復為裝置安全儲存自動解鎖，資料庫檔案仍維持全庫加密。',
  currentPassphraseLabel: '目前口令',
  newPassphraseLabel: '新口令（至少 4 字元）',
  confirmPassphraseLabel: '確認新口令',
  passphrasePlaceholder: '請輸入口令',
  passphraseTooShortError: '口令至少需要 4 個字元',
  passphraseMismatchError: '兩次輸入的口令不一致',
  wrongPassphraseError: '口令錯誤，請再試一次',
  enableSuccessToast: '已開啟應用口令鎖',
  changeSuccessToast: '應用口令已更新',
  disableSuccessToast: '已關閉應用口令鎖（維持自動加密）',
  lockedToast: '已鎖定資料庫',
  lockScreenTitle: 'Valence 已鎖定',
  lockScreenSubtitle: '本機資料庫處於全庫加密狀態，請輸入應用口令以解鎖。',
  unlockBtn: '解鎖',
  unlockingBtn: '解密中…',
  forgotPassphraseBtn: '忘記口令？重設本機加密資料',
  resetVaultDialogTitle: '重設並清空全部本機資料？',
  resetVaultDialogDesc:
      '由於資料庫金鑰僅由你的口令保護，無法復原遺忘的口令。確認重設將永久刪除本機加密資料庫（包含用藥紀錄、化驗、方案、感受與庫存），並重新建立空白加密庫。',
  resetVaultConfirmBtn: '確認永久清空',
  resetVaultSuccessToast: '已重設並建立新的加密資料庫',
  cancelBtn: '取消',
  confirmBtn: '確認',
  operationFailedError: '操作失敗，請重試',
  blurInBackgroundLabel: '進入背景時模糊畫面',
  blurInBackgroundHint: '切換任務或退至背景時自動模糊介面內容，保護螢幕隱私。',
);

final VaultSecurityMessages _en = VaultSecurityMessages(
  sectionTitle: 'Database Encryption & App Lock',
  encryptedBadge: 'Encrypted',
  autoKeyStatus: 'Automatic Device Key (Seamless)',
  passphraseLockActiveStatus: 'App Passphrase Lock Active',
  cipherLine: (c) => 'Drift + SQLite3MultipleCiphers (cipher: $c)',
  autoKeyHint:
      'All user data is encrypted at rest using a random 256-bit key stored in your OS secure keychain. No plaintext JSON is written to disk.',
  passphraseLockHint:
      'The unwrapped device key has been removed from OS storage. Your passphrase is required on every launch to unlock the local database.',
  enableLockBtn: 'Enable Passphrase Lock',
  changePassphraseBtn: 'Change Passphrase',
  disableLockBtn: 'Disable Passphrase Lock',
  lockNowBtn: 'Lock Now',
  enableDialogTitle: 'Enable App Passphrase Lock',
  enableDialogDesc:
      'Your database key will be wrapped with this passphrase and removed from OS secure storage. Remember it carefully — local-only encryption cannot be recovered if forgotten.',
  changeDialogTitle: 'Change App Passphrase',
  changeDialogDesc:
      'Verify your current passphrase to re-wrap the local database key with a new passphrase.',
  disableDialogTitle: 'Disable Passphrase Lock',
  disableDialogDesc:
      'Verify your current passphrase to restore automatic OS keychain unlock. Your database file remains fully encrypted.',
  currentPassphraseLabel: 'Current passphrase',
  newPassphraseLabel: 'New passphrase (min 4 chars)',
  confirmPassphraseLabel: 'Confirm new passphrase',
  passphrasePlaceholder: 'Enter passphrase',
  passphraseTooShortError: 'Passphrase must be at least 4 characters',
  passphraseMismatchError: 'Passphrases do not match',
  wrongPassphraseError: 'Incorrect passphrase. Please try again.',
  enableSuccessToast: 'App passphrase lock enabled',
  changeSuccessToast: 'App passphrase updated',
  disableSuccessToast: 'Passphrase lock disabled (auto-encryption active)',
  lockedToast: 'Vault locked',
  lockScreenTitle: 'Valence is Locked',
  lockScreenSubtitle:
      'Your local database is encrypted. Enter your passphrase to unlock.',
  unlockBtn: 'Unlock',
  unlockingBtn: 'Decrypting…',
  forgotPassphraseBtn: 'Forgot passphrase? Reset encrypted data',
  resetVaultDialogTitle: 'Erase All Local Encrypted Data?',
  resetVaultDialogDesc:
      'Because your database key is protected solely by your passphrase, a forgotten passphrase cannot be recovered. Resetting permanently erases all local doses, labs, plans, feelings, and inventory.',
  resetVaultConfirmBtn: 'Erase Permanently',
  resetVaultSuccessToast: 'Reset complete — fresh encrypted database created',
  cancelBtn: 'Cancel',
  confirmBtn: 'Confirm',
  operationFailedError: 'Operation failed. Please try again.',
  blurInBackgroundLabel: 'Blur screen in background',
  blurInBackgroundHint:
      'Automatically blurs app content in the task switcher or when backgrounded to protect screen privacy.',
);

final VaultSecurityMessages _ja = VaultSecurityMessages(
  sectionTitle: 'データベース暗号化とアプリロック',
  encryptedBadge: '暗号化済み',
  autoKeyStatus: '自動デバイス鍵（シームレス暗号化）',
  passphraseLockActiveStatus: 'アプリパスフレーズロック有効',
  cipherLine: (c) => 'Drift + SQLite3MultipleCiphers（方式：$c）',
  autoKeyHint:
      'すべてのユーザーデータは OS セキュアストレージの 256-bit 鍵で全DB暗号化され、平文 JSON は保存されません。',
  passphraseLockHint:
      '平文鍵は OS セキュアストレージから削除済みです。起動ごとにパスフレーズ入力が必要です。',
  enableLockBtn: 'パスフレーズロックを有効化',
  changePassphraseBtn: 'パスフレーズを変更',
  disableLockBtn: 'ロックを解除（無効化）',
  lockNowBtn: '今すぐロック',
  enableDialogTitle: 'アプリパスフレーズロックを有効化',
  enableDialogDesc:
      '有効化するとデータベース鍵はパスフレーズで暗号化保護され、自動鍵は削除されます。完全ローカル暗号化のため、パスフレーズを忘れると復元できません。',
  changeDialogTitle: 'パスフレーズを変更',
  changeDialogDesc: '現在のパスフレーズを確認したうえで、新しいパスフレーズでデータベース鍵を再保護します。',
  disableDialogTitle: 'パスフレーズロックを無効化',
  disableDialogDesc:
      '現在のパスフレーズを確認後、OS セキュアストレージによる自動復号に戻します。データベース暗号化自体は維持されます。',
  currentPassphraseLabel: '現在のパスフレーズ',
  newPassphraseLabel: '新しいパスフレーズ（4文字以上）',
  confirmPassphraseLabel: '新しいパスフレーズ（確認）',
  passphrasePlaceholder: 'パスフレーズを入力',
  passphraseTooShortError: 'パスフレーズは 4 文字以上にしてください',
  passphraseMismatchError: 'パスフレーズが一致しません',
  wrongPassphraseError: 'パスフレーズが正しくありません',
  enableSuccessToast: 'アプリパスフレーズロックを有効にしました',
  changeSuccessToast: 'パスフレーズを更新しました',
  disableSuccessToast: 'パスフレーズロックを無効にしました（自動暗号化継続）',
  lockedToast: 'データベースをロックしました',
  lockScreenTitle: 'Valence はロックされています',
  lockScreenSubtitle: 'ローカルデータベースは暗号化されています。パスフレーズを入力してロックを解除してください。',
  unlockBtn: 'ロック解除',
  unlockingBtn: '復号中…',
  forgotPassphraseBtn: 'パスフレーズを忘れた場合：暗号化データを初期化',
  resetVaultDialogTitle: 'ローカルデータをすべて消去しますか？',
  resetVaultDialogDesc:
      'データベース鍵はパスフレーズのみで保護されているため復元できません。初期化すると服薬記録・検査値・計画・気分記録・在庫がすべて完全に削除されます。',
  resetVaultConfirmBtn: '完全に消去する',
  resetVaultSuccessToast: '初期化し、新しい暗号化データベースを作成しました',
  cancelBtn: 'キャンセル',
  confirmBtn: '確定',
  operationFailedError: '処理に失敗しました。もう一度お試しください',
  blurInBackgroundLabel: 'バックグラウンド移行時に画面をぼかす',
  blurInBackgroundHint: 'アプリスイッチャー表示中やバックグラウンド時に画面内容を自動でぼかし、プライバシーを保護します。',
);

VaultSecurityMessages getVaultSecurityMessages(VlLocale locale) {
  switch (locale) {
    case VlLocale.en:
      return _en;
    case VlLocale.zhTW:
      return _zhTw;
    case VlLocale.ja:
      return _ja;
    case VlLocale.zhCN:
      return _zhCn;
  }
}
