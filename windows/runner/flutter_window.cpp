#include "flutter_window.h"

#include <dwmapi.h>
#include <flutter/standard_method_codec.h>
#include <shellapi.h>

#include <algorithm>
#include <cstdio>
#include <optional>
#include <string>
#include <variant>

#include "flutter/generated_plugin_registrant.h"
#include "resource.h"

#pragma comment(lib, "dwmapi.lib")
#pragma comment(lib, "shell32.lib")

namespace {

constexpr UINT kTrayIconId = 1;
constexpr UINT kTrayCallbackMessage = WM_APP + 101;
constexpr UINT kTrayMenuOpen = 40001;
constexpr UINT kTrayMenuExit = 40002;
constexpr wchar_t kWindowRegKey[] = L"Software\\Valence\\Window";

void SaveWindowBounds(HWND hwnd) {
  if (!hwnd || !::IsWindow(hwnd)) return;
  WINDOWPLACEMENT wp{sizeof(WINDOWPLACEMENT)};
  if (!::GetWindowPlacement(hwnd, &wp)) return;
  UINT dpi = ::GetDpiForWindow(hwnd);
  double scale = dpi > 0 ? dpi / 96.0 : 1.0;
  const RECT& r = wp.rcNormalPosition;
  int w = static_cast<int>((r.right - r.left) / scale);
  int h = static_cast<int>((r.bottom - r.top) / scale);
  int x = static_cast<int>(r.left / scale);
  int y = static_cast<int>(r.top / scale);
  if (w < 375 || h < 667) return;
  DWORD maximized =
      (wp.showCmd == SW_SHOWMAXIMIZED || ::IsZoomed(hwnd) != 0) ? 1 : 0;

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
  write_dword(L"Maximized", maximized);
  ::RegCloseKey(key);
}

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

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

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
          SendMessage(window, WM_NCLBUTTONDOWN, HTCAPTION, 0);
          result->Success();
        } else if (method == "minimize") {
          ShowWindow(window, SW_MINIMIZE);
          result->Success();
        } else if (method == "toggleMaximize") {
          ShowWindow(window, IsZoomed(window) ? SW_RESTORE : SW_MAXIMIZE);
          result->Success(flutter::EncodableValue(IsZoomed(window) != 0));
        } else if (method == "isMaximized") {
          result->Success(flutter::EncodableValue(IsZoomed(window) != 0));
        } else if (method == "close") {
          PostMessage(window, WM_CLOSE, 0, 0);
          result->Success();
        } else if (method == "startResize") {
          const auto* edge = std::get_if<int32_t>(call.arguments());
          if (edge == nullptr) {
            result->Error("bad_args", "Missing resize edge");
            return;
          }
          ReleaseCapture();
          SendMessage(window, WM_NCLBUTTONDOWN, *edge, 0);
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
          PostMessage(GetHandle(), WM_CLOSE, 0, 0);
          result->Success(flutter::EncodableValue(true));
        } else {
          result->NotImplemented();
        }
      });

  AddTrayIcon();

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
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
  ShowWindow(hwnd, IsIconic(hwnd) ? SW_RESTORE : SW_SHOW);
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
    PostMessage(hwnd, WM_CLOSE, 0, 0);
  }
}

void FlutterWindow::OnDestroy() {
  SaveWindowBounds(GetHandle());
  RemoveTrayIcon();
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
    SaveWindowBounds(hwnd);
    if (minimize_to_tray_ && !force_close_) {
      AddTrayIcon();
      ShowWindow(hwnd, SW_HIDE);
      return 0;
    }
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

  // The custom frame needs first refusal on non-client hit testing and sizing;
  // otherwise the Flutter child window reports HTCLIENT for every edge and the
  // window can no longer be resized.
  if (message == WM_NCHITTEST || message == WM_NCCALCSIZE ||
      message == WM_GETMINMAXINFO) {
    return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
  }

  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
