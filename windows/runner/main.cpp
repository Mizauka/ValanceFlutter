#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <algorithm>

#include "flutter_window.h"
#include "utils.h"

namespace {

constexpr wchar_t kWindowRegKey[] = L"Software\\Valence\\Window";

bool ReadRegDword(const wchar_t* value_name, DWORD* out) {
  DWORD size = sizeof(DWORD);
  return ::RegGetValueW(HKEY_CURRENT_USER, kWindowRegKey, value_name,
                        RRF_RT_REG_DWORD, nullptr, out, &size) ==
         ERROR_SUCCESS;
}

void LoadSavedWindowBounds(Win32Window::Point* origin,
                           Win32Window::Size* size,
                           bool* start_maximized) {
  constexpr int kDefaultW = 1360;
  constexpr int kDefaultH = 840;

  MONITORINFO mi{sizeof(MONITORINFO)};
  POINT pt = {0, 0};
  HMONITOR monitor = ::MonitorFromPoint(pt, MONITOR_DEFAULTTOPRIMARY);
  ::GetMonitorInfoW(monitor, &mi);
  UINT dpi = ::GetDpiForSystem();
  double scale = dpi > 0 ? dpi / 96.0 : 1.0;
  int work_w = static_cast<int>((mi.rcWork.right - mi.rcWork.left) / scale);
  int work_h = static_cast<int>((mi.rcWork.bottom - mi.rcWork.top) / scale);

  int w = (std::min)(kDefaultW, (std::max)(375, work_w - 40));
  int h = (std::min)(kDefaultH, (std::max)(667, work_h - 40));
  int x = static_cast<int>(mi.rcWork.left / scale) + (work_w - w) / 2;
  int y = static_cast<int>(mi.rcWork.top / scale) + (work_h - h) / 2;
  bool maximized = false;

  DWORD reg_w = 0, reg_h = 0, reg_x = 0, reg_y = 0, reg_max = 0;
  if (ReadRegDword(L"Width", &reg_w) && ReadRegDword(L"Height", &reg_h)) {
    int saved_w = static_cast<int>(reg_w);
    int saved_h = static_cast<int>(reg_h);
    if (saved_w >= 375 && saved_w <= 7680 && saved_h >= 667 &&
        saved_h <= 4320) {
      w = saved_w;
      h = saved_h;
      if (ReadRegDword(L"Left", &reg_x) && ReadRegDword(L"Top", &reg_y)) {
        int sx = static_cast<int>(static_cast<LONG>(reg_x));
        int sy = static_cast<int>(static_cast<LONG>(reg_y));
        RECT probe = {
            static_cast<LONG>(sx * scale),
            static_cast<LONG>(sy * scale),
            static_cast<LONG>((sx + w) * scale),
            static_cast<LONG>((sy + h) * scale),
        };
        if (::MonitorFromRect(&probe, MONITOR_DEFAULTTONULL) != nullptr) {
          x = sx;
          y = sy;
        }
      }
    }
  }
  if (ReadRegDword(L"Maximized", &reg_max)) {
    maximized = reg_max != 0;
  }

  *origin = Win32Window::Point(x, y);
  *size = Win32Window::Size(w, h);
  *start_maximized = maximized;
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1360, 840);
  bool start_maximized = false;
  LoadSavedWindowBounds(&origin, &size, &start_maximized);
  if (!window.Create(
          L"Valence \u00B7 \u85E5\u6B77\u8207\u8840\u85E5\u6FC3\u5EA6\u5DE5\u4F5C\u53F0",
          origin, size)) {
    return EXIT_FAILURE;
  }
  if (start_maximized) {
    ::ShowWindow(window.GetHandle(), SW_MAXIMIZE);
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
