#include "flutter_window.h"

#include <dwmapi.h>
#include <flutter/standard_method_codec.h>

#include <cstdio>
#include <optional>
#include <string>
#include <variant>

#include "flutter/generated_plugin_registrant.h"

#pragma comment(lib, "dwmapi.lib")

namespace {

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

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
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
