#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>

#include <memory>
#include <string>

#include "win32_window.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

  // Configures whether the window opens maximized once the first Flutter frame
  // is ready, and seeds the fallback normal bounds so closing while maximized
  // preserves the restored geometry.
  void SetStartMaximized(bool start_maximized);
  void SetInitialNormalBounds(const RECT& bounds, UINT dpi);

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  void ShowInitial();
  void CaptureNormalBoundsIfValid(HWND hwnd);
  void SaveWindowBounds(HWND hwnd);
  void NotifyMaximizedChanged(bool maximized);
  void AddTrayIcon();
  void RemoveTrayIcon();
  bool ShowTrayNotification(const std::string& title, const std::string& body);
  void RestoreFromTray();
  void ShowTrayContextMenu();

  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // Lets the Flutter title bar drive the native frame.
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      window_channel_;

  // Exposes Windows system accent color to Flutter.
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      system_theme_channel_;

  // Native Windows notifications and system tray residency.
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      notification_channel_;

  // Windows Credential Manager backend for encrypted database keys.
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      vault_storage_channel_;

  bool tray_added_ = false;
  bool minimize_to_tray_ = true;
  bool force_close_ = false;
  bool start_maximized_ = false;
  bool has_shown_once_ = false;
  bool last_maximized_ = false;
  bool has_normal_bounds_ = false;
  RECT last_normal_rect_{};
  UINT last_normal_dpi_ = 96;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
