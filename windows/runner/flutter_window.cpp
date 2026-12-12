#include "flutter_window.h"

#include <bcrypt.h>
#include <dwmapi.h>
#include <flutter/standard_method_codec.h>
#include <shellapi.h>
#include <wincred.h>

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <optional>
#include <string>
#include <variant>
#include <vector>

#include "flutter/generated_plugin_registrant.h"
#include "resource.h"

#pragma comment(lib, "advapi32.lib")
#pragma comment(lib, "bcrypt.lib")
#pragma comment(lib, "dwmapi.lib")
#pragma comment(lib, "shell32.lib")

namespace {

constexpr UINT kTrayIconId = 1;
constexpr UINT kTrayCallbackMessage = WM_APP + 101;
constexpr UINT kTrayMenuOpen = 40001;
constexpr UINT kTrayMenuExit = 40002;
constexpr UINT_PTR kGeometrySaveTimerId = 0x564C4E47;
constexpr UINT kGeometrySettleMs = 150;
constexpr wchar_t kWindowRegKey[] = L"Software\\Valence\\Window";

std::wstring Utf8ToWide(const std::string& input) {
  if (input.empty()) return std::wstring();
  int len = MultiByteToWideChar(CP_UTF8, 0, input.c_str(),
                                static_cast<int>(input.size()), nullptr, 0);
  if (len <= 0) return std::wstring();
  std::wstring out(static_cast<size_t>(len), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, input.c_str(),
                      static_cast<int>(input.size()), out.data(), len);
  return out;
}

void CopyWideTruncated(wchar_t* dst, size_t dst_count,
                       const std::wstring& src) {
  if (dst_count == 0) return;
  size_t copy_len = (std::min)(src.size(), dst_count - 1);
  if (copy_len > 0) {
    wmemcpy(dst, src.data(), copy_len);
  }
  dst[copy_len] = L'\0';
}

std::optional<std::string> ReadWindowsAccentHex() {
  DWORD accent_abgr = 0;
  DWORD size = sizeof(accent_abgr);
  if (RegGetValueW(HKEY_CURRENT_USER, L"Software\\Microsoft\\Windows\\DWM",
                   L"AccentColor", RRF_RT_REG_DWORD, nullptr, &accent_abgr,
                   &size) == ERROR_SUCCESS) {
    unsigned int r = accent_abgr & 0xFF;
    unsigned int g = (accent_abgr >> 8) & 0xFF;
    unsigned int b = (accent_abgr >> 16) & 0xFF;
    char buf[8];
    std::snprintf(buf, sizeof(buf), "#%02X%02X%02X", r, g, b);
    return std::string(buf);
  }
  DWORD colorization = 0;
  BOOL opaque = FALSE;
  if (SUCCEEDED(DwmGetColorizationColor(&colorization, &opaque))) {
    unsigned int r = (colorization >> 16) & 0xFF;
    unsigned int g = (colorization >> 8) & 0xFF;
    unsigned int b = colorization & 0xFF;
    char buf[8];
    std::snprintf(buf, sizeof(buf), "#%02X%02X%02X", r, g, b);
    return std::string(buf);
  }
  return std::nullopt;
}

std::wstring VaultCredentialTarget(const std::string& key) {
  return L"app.valence.mizauka/vault/" + Utf8ToWide(key);
}

std::optional<std::string> ExtractStringArg(const flutter::EncodableMap* map,
                                            const char* field) {
  if (map == nullptr) return std::nullopt;
  auto it = map->find(flutter::EncodableValue(field));
  if (it == map->end()) return std::nullopt;
  if (const auto* s = std::get_if<std::string>(&it->second)) {
    return *s;
  }
  return std::nullopt;
}

std::optional<int64_t> ExtractIntArg(const flutter::EncodableMap* map,
                                     const char* field) {
  if (map == nullptr) return std::nullopt;
  auto it = map->find(flutter::EncodableValue(field));
  if (it == map->end()) return std::nullopt;
  if (const auto* v32 = std::get_if<int32_t>(&it->second)) {
    return static_cast<int64_t>(*v32);
  }
  if (const auto* v64 = std::get_if<int64_t>(&it->second)) {
    return *v64;
  }
  return std::nullopt;
}

std::optional<std::vector<uint8_t>> ExtractBytesArg(
    const flutter::EncodableMap* map, const char* field) {
  if (map == nullptr) return std::nullopt;
  auto it = map->find(flutter::EncodableValue(field));
  if (it == map->end()) return std::nullopt;
  if (const auto* bytes = std::get_if<std::vector<uint8_t>>(&it->second)) {
    return *bytes;
  }
  return std::nullopt;
}

bool DerivePbkdf2Sha256Win32(const std::string& passphrase,
                             const std::vector<uint8_t>& salt,
                             uint64_t iterations, size_t key_length,
                             std::vector<uint8_t>* out) {
  if (iterations == 0 || key_length == 0 || out == nullptr) return false;
  BCRYPT_ALG_HANDLE alg = nullptr;
  NTSTATUS status = ::BCryptOpenAlgorithmProvider(
      &alg, BCRYPT_SHA256_ALGORITHM, nullptr, BCRYPT_ALG_HANDLE_HMAC_FLAG);
  if (status < 0) return false;
  out->assign(key_length, 0);
  status = ::BCryptDeriveKeyPBKDF2(
      alg,
      passphrase.empty()
          ? nullptr
          : reinterpret_cast<PUCHAR>(const_cast<char*>(passphrase.data())),
      static_cast<ULONG>(passphrase.size()),
      salt.empty() ? nullptr : const_cast<PUCHAR>(salt.data()),
      static_cast<ULONG>(salt.size()), iterations, out->data(),
      static_cast<ULONG>(out->size()), 0);
  ::BCryptCloseAlgorithmProvider(alg, 0);
  return status >= 0;
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

void FlutterWindow::SetStartMaximized(bool start_maximized) {
  start_maximized_ = start_maximized;
}

void FlutterWindow::SetInitialNormalBounds(const RECT& bounds, UINT dpi) {
  last_normal_rect_ = bounds;
  last_normal_dpi_ = dpi > 0 ? dpi : 96;
  has_normal_bounds_ = true;
}

void FlutterWindow::CaptureNormalBoundsIfValid(HWND hwnd) {
  if (!has_shown_once_ || !hwnd || !::IsWindow(hwnd)) return;
  if (!::IsWindowVisible(hwnd) || IsMaximizedWindow(hwnd) ||
      IsMinimizedWindow(hwnd)) {
    return;
  }
  RECT r{};
  if (!::GetWindowRect(hwnd, &r)) return;
  const UINT dpi = ::GetDpiForWindow(hwnd);
  const double scale = dpi > 0 ? dpi / 96.0 : 1.0;
  const int w = static_cast<int>(std::lround((r.right - r.left) / scale));
  const int h = static_cast<int>(std::lround((r.bottom - r.top) / scale));
  if (w < 320 || h < 500) return;
  last_normal_rect_ = r;
  last_normal_dpi_ = dpi > 0 ? dpi : 96;
  has_normal_bounds_ = true;
}

void FlutterWindow::SaveWindowBounds(HWND hwnd) {
  if (!has_shown_once_ || !hwnd || !::IsWindow(hwnd)) return;
  CaptureNormalBoundsIfValid(hwnd);

  const DWORD maximized = IsMaximizedWindow(hwnd) ? 1 : 0;

  RECT normal_rect = last_normal_rect_;
  UINT normal_dpi = last_normal_dpi_;
  if (!has_normal_bounds_) {
    WINDOWPLACEMENT wp{};
    wp.length = sizeof(WINDOWPLACEMENT);
    if (!::GetWindowPlacement(hwnd, &wp)) return;
    normal_rect = wp.rcNormalPosition;
    // WINDOWPLACEMENT::rcNormalPosition is in workspace coordinates; convert
    // back to screen coordinates so CreateWindow restores the exact position.
    HMONITOR mon =
        ::MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST);
    MONITORINFO mi{};
    mi.cbSize = sizeof(MONITORINFO);
    if (mon && ::GetMonitorInfoW(mon, &mi)) {
      const LONG dx = mi.rcWork.left - mi.rcMonitor.left;
      const LONG dy = mi.rcWork.top - mi.rcMonitor.top;
      ::OffsetRect(&normal_rect, dx, dy);
    }
    const UINT dpi = ::GetDpiForWindow(hwnd);
    normal_dpi = dpi > 0 ? dpi : 96;
  }

  const double scale = normal_dpi > 0 ? normal_dpi / 96.0 : 1.0;
  const int w =
      static_cast<int>(std::lround((normal_rect.right - normal_rect.left) / scale));
  const int h =
      static_cast<int>(std::lround((normal_rect.bottom - normal_rect.top) / scale));
  const int x = static_cast<int>(std::lround(normal_rect.left / scale));
  const int y = static_cast<int>(std::lround(normal_rect.top / scale));
  if (w < 320 || w > 7680 || h < 500 || h > 4320) return;

  HKEY key = nullptr;
  if (::RegCreateKeyExW(HKEY_CURRENT_USER, kWindowRegKey, 0, nullptr, 0,
                        KEY_WRITE, nullptr, &key, nullptr) != ERROR_SUCCESS) {
    return;
  }
  auto write_dword = [key](const wchar_t* name, DWORD val) {
    ::RegSetValueExW(key, name, 0, REG_DWORD,
                     reinterpret_cast<const BYTE*>(&val), sizeof(val));
  };
  write_dword(L"Left", static_cast<DWORD>(static_cast<LONG>(x)));
  write_dword(L"Top", static_cast<DWORD>(static_cast<LONG>(y)));
  write_dword(L"Width", static_cast<DWORD>(w));
  write_dword(L"Height", static_cast<DWORD>(h));
  write_dword(L"Dpi", static_cast<DWORD>(normal_dpi));
  write_dword(L"Maximized", maximized);
  ::RegCloseKey(key);
}

void FlutterWindow::NotifyMaximizedChanged(bool maximized) {
  if (!window_channel_) return;
  window_channel_->InvokeMethod(
      "onMaximizedChanged",
      std::make_unique<flutter::EncodableValue>(maximized));
}

void FlutterWindow::ShowInitial() {
  HWND hwnd = GetHandle();
  if (!hwnd || has_shown_once_) return;
  has_shown_once_ = true;
  ApplyFrameStyle(hwnd, !start_maximized_);
  ShowWithCommand(start_maximized_ ? SW_SHOWMAXIMIZED : SW_SHOWNORMAL);
  last_maximized_ = IsMaximizedWindow(hwnd);
  if (!last_maximized_) {
    CaptureNormalBoundsIfValid(hwnd);
  }
  NotifyMaximizedChanged(last_maximized_);
}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  window_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "valence/window",
          &flutter::StandardMethodCodec::GetInstance());
  window_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        const std::string& method = call.method_name();
        HWND window = GetHandle();
        if (method == "startDragging") {
          ReleaseCapture();
          SendMessageW(window, WM_SYSCOMMAND, SC_MOVE | HTCAPTION, 0);
          result->Success();
        } else if (method == "minimize") {
          if (!IsMinimizedWindow(window)) {
            PostMessageW(window, WM_SYSCOMMAND, SC_MINIMIZE, 0);
          }
          result->Success();
        } else if (method == "toggleMaximize") {
          const bool was_max = IsMaximizedWindow(window);
          PostMessageW(window, WM_SYSCOMMAND,
                       was_max ? SC_RESTORE : SC_MAXIMIZE, 0);
          result->Success(flutter::EncodableValue(!was_max));
        } else if (method == "isMaximized") {
          result->Success(flutter::EncodableValue(IsMaximizedWindow(window)));
        } else if (method == "close") {
          PostMessageW(window, WM_CLOSE, 0, 0);
          result->Success();
        } else if (method == "startResize") {
          const auto* edge = std::get_if<int32_t>(call.arguments());
          if (edge == nullptr) {
            result->Error("bad_args", "Missing resize edge");
            return;
          }
          ReleaseCapture();
          SendMessageW(window, WM_NCLBUTTONDOWN, *edge, 0);
          result->Success();
        } else if (method == "syncTheme") {
          if (const auto* map =
                  std::get_if<flutter::EncodableMap>(call.arguments())) {
            bool is_dark = true;
            COLORREF bg = RGB(16, 20, 24);
            auto dark_it = map->find(flutter::EncodableValue("dark"));
            if (dark_it != map->end()) {
              if (const auto* b = std::get_if<bool>(&dark_it->second)) {
                is_dark = *b;
              }
            }
            auto bg_it = map->find(flutter::EncodableValue("bgColor"));
            if (bg_it != map->end()) {
              int64_t argb = 0;
              if (const auto* v32 = std::get_if<int32_t>(&bg_it->second)) {
                argb = static_cast<uint32_t>(*v32);
              } else if (const auto* v64 =
                             std::get_if<int64_t>(&bg_it->second)) {
                argb = *v64;
              }
              if (argb != 0) {
                BYTE r = static_cast<BYTE>((argb >> 16) & 0xFF);
                BYTE g = static_cast<BYTE>((argb >> 8) & 0xFF);
                BYTE b = static_cast<BYTE>(argb & 0xFF);
                bg = RGB(r, g, b);
              }
            }
            SetWindowAppearance(is_dark, bg);
          }
          result->Success();
        } else {
          result->NotImplemented();
        }
      });

  system_theme_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "valence/system_theme",
          &flutter::StandardMethodCodec::GetInstance());
  system_theme_channel_->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
             result) {
        if (call.method_name() == "getSystemAccentColor") {
          auto hex = ReadWindowsAccentHex();
          if (hex.has_value()) {
            result->Success(flutter::EncodableValue(*hex));
          } else {
            result->Success();
          }
        } else {
          result->NotImplemented();
        }
      });

  notification_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "valence/notifications",
          &flutter::StandardMethodCodec::GetInstance());
  notification_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        const std::string& method = call.method_name();
        if (method == "getPermissionState" || method == "requestPermission") {
          result->Success(flutter::EncodableValue("granted"));
        } else if (method == "showNotification") {
          std::string title = "Valence";
          std::string body;
          if (const auto* map =
                  std::get_if<flutter::EncodableMap>(call.arguments())) {
            auto title_it = map->find(flutter::EncodableValue("title"));
            if (title_it != map->end()) {
              if (const auto* s = std::get_if<std::string>(&title_it->second)) {
                title = *s;
              }
            }
            auto body_it = map->find(flutter::EncodableValue("body"));
            if (body_it != map->end()) {
              if (const auto* s = std::get_if<std::string>(&body_it->second)) {
                body = *s;
              }
            }
          }
          result->Success(
              flutter::EncodableValue(ShowTrayNotification(title, body)));
        } else if (method == "setMinimizeToTray") {
          if (const auto* enabled = std::get_if<bool>(call.arguments())) {
            minimize_to_tray_ = *enabled;
            if (minimize_to_tray_) {
              AddTrayIcon();
            }
          }
          result->Success(flutter::EncodableValue(true));
        } else if (method == "exitApp") {
          force_close_ = true;
          PostMessageW(GetHandle(), WM_CLOSE, 0, 0);
          result->Success(flutter::EncodableValue(true));
        } else {
          result->NotImplemented();
        }
      });

  vault_storage_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "valence/vault_storage",
          &flutter::StandardMethodCodec::GetInstance());
  vault_storage_channel_->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
             result) {
        const std::string& method = call.method_name();
        const auto* map = std::get_if<flutter::EncodableMap>(call.arguments());
        if (method == "setPrivacyBlurEnabled") {
          result->Success();
          return;
        }
        if (method == "pbkdf2Sha256") {
          const auto passphrase = ExtractStringArg(map, "passphrase");
          const auto salt = ExtractBytesArg(map, "salt");
          const auto iterations = ExtractIntArg(map, "iterations");
          const auto key_len = ExtractIntArg(map, "keyLength").value_or(32);
          if (!passphrase.has_value() || !salt.has_value() ||
              !iterations.has_value() || *iterations < 1 || key_len < 1 ||
              key_len > 1024) {
            result->Error("bad_args", "Invalid PBKDF2 arguments");
            return;
          }
          std::vector<uint8_t> derived;
          if (!DerivePbkdf2Sha256Win32(*passphrase, *salt,
                                       static_cast<uint64_t>(*iterations),
                                       static_cast<size_t>(key_len),
                                       &derived)) {
            result->Error("pbkdf2_failed", "BCryptDeriveKeyPBKDF2 failed");
            return;
          }
          result->Success(flutter::EncodableValue(derived));
          return;
        }
        const auto key = ExtractStringArg(map, "key");
        if (!key.has_value() || key->empty()) {
          result->Error("bad_args", "Missing vault storage key");
          return;
        }
        const std::wstring target = VaultCredentialTarget(*key);

        if (method == "read") {
          PCREDENTIALW cred = nullptr;
          if (!::CredReadW(target.c_str(), CRED_TYPE_GENERIC, 0, &cred)) {
            const DWORD err = ::GetLastError();
            if (err == ERROR_NOT_FOUND) {
              result->Success();
            } else {
              result->Error("cred_read_failed",
                            "CredReadW failed: " + std::to_string(err));
            }
            return;
          }
          std::string value;
          if (cred->CredentialBlob != nullptr && cred->CredentialBlobSize > 0) {
            value.assign(reinterpret_cast<const char*>(cred->CredentialBlob),
                         cred->CredentialBlobSize);
          }
          ::CredFree(cred);
          result->Success(flutter::EncodableValue(value));
        } else if (method == "write") {
          const auto value = ExtractStringArg(map, "value");
          if (!value.has_value()) {
            result->Error("bad_args", "Missing vault storage value");
            return;
          }
          if (value->size() > CRED_MAX_CREDENTIAL_BLOB_SIZE) {
            result->Error("too_large",
                          "Vault value exceeds Credential Manager blob limit");
            return;
          }
          CREDENTIALW cred = {};
          cred.Type = CRED_TYPE_GENERIC;
          cred.TargetName = const_cast<LPWSTR>(target.c_str());
          cred.UserName = const_cast<LPWSTR>(L"ValenceVault");
          cred.CredentialBlobSize = static_cast<DWORD>(value->size());
          cred.CredentialBlob =
              value->empty()
                  ? nullptr
                  : reinterpret_cast<LPBYTE>(const_cast<char*>(value->data()));
          cred.Persist = CRED_PERSIST_LOCAL_MACHINE;
          if (!::CredWriteW(&cred, 0)) {
            const DWORD err = ::GetLastError();
            result->Error("cred_write_failed",
                          "CredWriteW failed: " + std::to_string(err));
            return;
          }
          result->Success();
        } else if (method == "delete") {
          if (!::CredDeleteW(target.c_str(), CRED_TYPE_GENERIC, 0)) {
            const DWORD err = ::GetLastError();
            if (err != ERROR_NOT_FOUND) {
              result->Error("cred_delete_failed",
                            "CredDeleteW failed: " + std::to_string(err));
              return;
            }
          }
          result->Success();
        } else {
          result->NotImplemented();
        }
      });

  AddTrayIcon();

  flutter_controller_->engine()->SetNextFrameCallback([this]() {
    this->ShowInitial();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::AddTrayIcon() {
  HWND hwnd = GetHandle();
  if (!hwnd || tray_added_) return;

  NOTIFYICONDATAW nid = {};
  nid.cbSize = sizeof(nid);
  nid.hWnd = hwnd;
  nid.uID = kTrayIconId;
  nid.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP;
  nid.uCallbackMessage = kTrayCallbackMessage;
  HICON icon =
      LoadIconW(GetModuleHandle(nullptr), MAKEINTRESOURCEW(IDI_APP_ICON));
  if (!icon) {
    icon = LoadIcon(nullptr, IDI_APPLICATION);
  }
  nid.hIcon = icon;
  CopyWideTruncated(nid.szTip, sizeof(nid.szTip) / sizeof(wchar_t), L"Valence");
  if (Shell_NotifyIconW(NIM_ADD, &nid)) {
    tray_added_ = true;
  }
}

void FlutterWindow::RemoveTrayIcon() {
  if (!tray_added_) return;
  NOTIFYICONDATAW nid = {};
  nid.cbSize = sizeof(nid);
  nid.hWnd = GetHandle();
  nid.uID = kTrayIconId;
  Shell_NotifyIconW(NIM_DELETE, &nid);
  tray_added_ = false;
}

bool FlutterWindow::ShowTrayNotification(const std::string& title,
                                         const std::string& body) {
  AddTrayIcon();
  if (!tray_added_) return false;
  NOTIFYICONDATAW nid = {};
  nid.cbSize = sizeof(nid);
  nid.hWnd = GetHandle();
  nid.uID = kTrayIconId;
  nid.uFlags = NIF_INFO;
  nid.dwInfoFlags = NIIF_INFO;
  CopyWideTruncated(nid.szInfoTitle,
                    sizeof(nid.szInfoTitle) / sizeof(wchar_t),
                    Utf8ToWide(title));
  CopyWideTruncated(nid.szInfo, sizeof(nid.szInfo) / sizeof(wchar_t),
                    Utf8ToWide(body));
  return Shell_NotifyIconW(NIM_MODIFY, &nid) != FALSE;
}

void FlutterWindow::RestoreFromTray() {
  HWND hwnd = GetHandle();
  if (!hwnd) return;
  if (IsMinimizedWindow(hwnd)) {
    PostMessageW(hwnd, WM_SYSCOMMAND, SC_RESTORE, 0);
  } else {
    ShowWindow(hwnd, SW_SHOW);
  }
  SetForegroundWindow(hwnd);
}

void FlutterWindow::ShowTrayContextMenu() {
  HWND hwnd = GetHandle();
  if (!hwnd) return;
  HMENU menu = CreatePopupMenu();
  if (!menu) return;
  AppendMenuW(menu, MF_STRING, kTrayMenuOpen, L"Open Valence");
  AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  AppendMenuW(menu, MF_STRING, kTrayMenuExit, L"Exit");

  POINT pt = {};
  GetCursorPos(&pt);
  SetForegroundWindow(hwnd);
  UINT cmd = TrackPopupMenu(menu, TPM_RETURNCMD | TPM_NONOTIFY | TPM_RIGHTBUTTON,
                            pt.x, pt.y, 0, hwnd, nullptr);
  DestroyMenu(menu);

  if (cmd == kTrayMenuOpen) {
    RestoreFromTray();
  } else if (cmd == kTrayMenuExit) {
    force_close_ = true;
    PostMessageW(hwnd, WM_CLOSE, 0, 0);
  }
}

void FlutterWindow::OnDestroy() {
  RemoveTrayIcon();
  vault_storage_channel_.reset();
  notification_channel_.reset();
  system_theme_channel_.reset();
  window_channel_.reset();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (message == WM_CLOSE) {
    ::KillTimer(hwnd, kGeometrySaveTimerId);
    SaveWindowBounds(hwnd);
    if (minimize_to_tray_ && !force_close_) {
      AddTrayIcon();
      ShowWindow(hwnd, SW_HIDE);
      return 0;
    }
  } else if (message == WM_ENDSESSION && wparam != 0) {
    SaveWindowBounds(hwnd);
  } else if (message == WM_DESTROY) {
    ::KillTimer(hwnd, kGeometrySaveTimerId);
    SaveWindowBounds(hwnd);
  }

  if (message == kTrayCallbackMessage) {
    switch (LOWORD(lparam)) {
      case WM_LBUTTONUP:
      case WM_LBUTTONDBLCLK:
        RestoreFromTray();
        return 0;
      case WM_RBUTTONUP:
      case WM_CONTEXTMENU:
        ShowTrayContextMenu();
        return 0;
      default:
        break;
    }
  }

  // Mirror FlClash's lifecycle forwarding and message dispatch order:
  // forward top-level WM_SHOWWINDOW / WM_SIZE to the Flutter view so hiding to
  // tray or minimizing pauses rendering even though we keep the view sized
  // while minimized.
  if (flutter_controller_) {
    if (message == WM_SHOWWINDOW || message == WM_SIZE) {
      flutter_controller_->engine()->ProcessExternalWindowMessage(
          flutter_controller_->view()->GetNativeWindow(), message, wparam,
          lparam);
    }
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_APPCOMMAND: {
      if (GET_APPCOMMAND_LPARAM(lparam) == APPCOMMAND_BROWSER_BACKWARD) {
        const UINT device = GET_DEVICE_LPARAM(lparam);
        // Mouse XBUTTON1 (WM_XBUTTONDOWN -> PointerDownEvent kBackMouseButton)
        // and keyboard VK_BROWSER_BACK (LogicalKeyboardKey.browserBack) are
        // already delivered directly by Flutter's input pipeline. DefWindowProc
        // synthesizes WM_APPCOMMAND on button/key UP, which would fire a second
        // back event on release. Consume mouse/key appcommands here and only
        // forward OEM/remote appcommands to Dart.
        if (device != FAPPCOMMAND_MOUSE && device != FAPPCOMMAND_KEY &&
            window_channel_) {
          window_channel_->InvokeMethod("onSystemBack", nullptr);
        }
        return TRUE;
      }
      break;
    }

    case WM_FONTCHANGE:
      if (flutter_controller_) {
        flutter_controller_->engine()->ReloadSystemFonts();
      }
      break;

    case WM_WINDOWPOSCHANGED: {
      const auto* pos = reinterpret_cast<const WINDOWPOS*>(lparam);
      if (has_shown_once_ && pos != nullptr &&
          ((pos->flags & SWP_NOMOVE) == 0 || (pos->flags & SWP_NOSIZE) == 0)) {
        CaptureNormalBoundsIfValid(hwnd);
        ::SetTimer(hwnd, kGeometrySaveTimerId, kGeometrySettleMs, nullptr);
      }
      break;
    }

    case WM_TIMER:
      if (wparam == kGeometrySaveTimerId) {
        ::KillTimer(hwnd, kGeometrySaveTimerId);
        SaveWindowBounds(hwnd);
        return 0;
      }
      break;

    case WM_EXITSIZEMOVE:
      if (has_shown_once_) {
        ::KillTimer(hwnd, kGeometrySaveTimerId);
        SaveWindowBounds(hwnd);
      }
      break;

    case WM_SIZE:
      if (wparam == SIZE_MAXIMIZED || wparam == SIZE_RESTORED) {
        const bool is_max = (wparam == SIZE_MAXIMIZED);
        if (is_max != last_maximized_) {
          last_maximized_ = is_max;
          ApplyFrameStyle(hwnd, !is_max);
          NotifyMaximizedChanged(is_max);
          if (has_shown_once_) {
            ::SetTimer(hwnd, kGeometrySaveTimerId, kGeometrySettleMs, nullptr);
          }
        }
      }
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
