#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <algorithm>
#include <cmath>
#include <vector>

#include "flutter_window.h"
#include "utils.h"

namespace {

constexpr wchar_t kWindowRegKey[] = L"Software\\Valence\\Window";

struct SavedBounds {
  RECT physical_rect;
  UINT dpi;
  bool start_maximized;
};

bool ReadRegDword(const wchar_t* value_name, DWORD* out) {
  DWORD size = sizeof(DWORD);
  return ::RegGetValueW(HKEY_CURRENT_USER, kWindowRegKey, value_name,
                        RRF_RT_REG_DWORD, nullptr, out, &size) ==
         ERROR_SUCCESS;
}

struct MonitorWorkAreaCollector {
  std::vector<RECT> work_areas;
};

BOOL CALLBACK CollectMonitorWorkAreas(HMONITOR monitor,
                                      HDC,
                                      LPRECT,
                                      LPARAM data) {
  auto* collector = reinterpret_cast<MonitorWorkAreaCollector*>(data);
  MONITORINFO mi{};
  mi.cbSize = sizeof(MONITORINFO);
  if (::GetMonitorInfoW(monitor, &mi)) {
    collector->work_areas.push_back(mi.rcWork);
  }
  return TRUE;
}

// Mirrors FlClash's restoredWindowPosition check: keep a saved window position
// only while at least half of its title bar lies inside active display work
// areas.
bool IsRestoredPositionVisible(const RECT& physical_rect, double scale) {
  const LONG width = physical_rect.right - physical_rect.left;
  if (width <= 0) return false;
  const LONG title_h = (std::max)(24L, static_cast<LONG>(std::lround(40.0 * scale)));
  const RECT title_bar{
      physical_rect.left,
      physical_rect.top,
      physical_rect.right,
      physical_rect.top + title_h,
  };

  MonitorWorkAreaCollector collector;
  ::EnumDisplayMonitors(nullptr, nullptr, CollectMonitorWorkAreas,
                        reinterpret_cast<LPARAM>(&collector));

  LONG visible_width = 0;
  for (const RECT& area : collector.work_areas) {
    const LONG overlap_y =
        (std::min)(title_bar.bottom, area.bottom) -
        (std::max)(title_bar.top, area.top);
    if (overlap_y < title_h / 2) {
      continue;
    }
    const LONG overlap_x =
        (std::min)(title_bar.right, area.right) -
        (std::max)(title_bar.left, area.left);
    if (overlap_x > 0) {
      visible_width += overlap_x;
    }
  }
  return visible_width >= width / 2;
}

SavedBounds LoadSavedWindowBounds() {
  constexpr int kDefaultW = 1360;
  constexpr int kDefaultH = 840;

  MONITORINFO mi{};
  mi.cbSize = sizeof(MONITORINFO);
  const POINT origin_pt{0, 0};
  HMONITOR primary = ::MonitorFromPoint(origin_pt, MONITOR_DEFAULTTOPRIMARY);
  ::GetMonitorInfoW(primary, &mi);
  const UINT primary_dpi = FlutterDesktopGetDpiForMonitor(primary);
  const UINT fallback_dpi = primary_dpi > 0 ? primary_dpi : 96;
  const double primary_scale = fallback_dpi / 96.0;

  const LONG work_phys_w = mi.rcWork.right - mi.rcWork.left;
  const LONG work_phys_h = mi.rcWork.bottom - mi.rcWork.top;
  const LONG margin = static_cast<LONG>(std::lround(40.0 * primary_scale));
  const LONG min_w = static_cast<LONG>(std::lround(375.0 * primary_scale));
  const LONG min_h = static_cast<LONG>(std::lround(667.0 * primary_scale));

  LONG phys_w = (std::min)(
      static_cast<LONG>(std::lround(kDefaultW * primary_scale)),
      (std::max)(min_w, work_phys_w - margin));
  LONG phys_h = (std::min)(
      static_cast<LONG>(std::lround(kDefaultH * primary_scale)),
      (std::max)(min_h, work_phys_h - margin));
  LONG phys_x = mi.rcWork.left + (work_phys_w - phys_w) / 2;
  LONG phys_y = mi.rcWork.top + (work_phys_h - phys_h) / 2;
  UINT resolved_dpi = fallback_dpi;
  bool maximized = false;

  DWORD reg_w = 0, reg_h = 0, reg_x = 0, reg_y = 0, reg_dpi = 0, reg_max = 0;
  if (ReadRegDword(L"Width", &reg_w) && ReadRegDword(L"Height", &reg_h)) {
    const int saved_w = static_cast<int>(reg_w);
    const int saved_h = static_cast<int>(reg_h);
    if (saved_w >= 320 && saved_w <= 7680 && saved_h >= 500 &&
        saved_h <= 4320) {
      UINT saved_dpi = fallback_dpi;
      if (ReadRegDword(L"Dpi", &reg_dpi) && reg_dpi >= 72 && reg_dpi <= 480) {
        saved_dpi = static_cast<UINT>(reg_dpi);
      }
      const double saved_scale = saved_dpi / 96.0;
      const LONG cand_w = static_cast<LONG>(std::lround(saved_w * saved_scale));
      const LONG cand_h = static_cast<LONG>(std::lround(saved_h * saved_scale));

      if (ReadRegDword(L"Left", &reg_x) && ReadRegDword(L"Top", &reg_y)) {
        const int saved_x = static_cast<int>(static_cast<LONG>(reg_x));
        const int saved_y = static_cast<int>(static_cast<LONG>(reg_y));
        const LONG cand_x =
            static_cast<LONG>(std::lround(saved_x * saved_scale));
        const LONG cand_y =
            static_cast<LONG>(std::lround(saved_y * saved_scale));
        const RECT candidate{cand_x, cand_y, cand_x + cand_w, cand_y + cand_h};
        if (IsRestoredPositionVisible(candidate, saved_scale)) {
          phys_x = cand_x;
          phys_y = cand_y;
          phys_w = cand_w;
          phys_h = cand_h;
          resolved_dpi = saved_dpi;
        } else {
          // Off-screen monitor removed: keep saved size centered on primary.
          phys_w = (std::min)(cand_w, (std::max)(min_w, work_phys_w));
          phys_h = (std::min)(cand_h, (std::max)(min_h, work_phys_h));
          phys_x = mi.rcWork.left + (work_phys_w - phys_w) / 2;
          phys_y = mi.rcWork.top + (work_phys_h - phys_h) / 2;
          resolved_dpi = fallback_dpi;
        }
      } else {
        phys_w = (std::min)(cand_w, (std::max)(min_w, work_phys_w));
        phys_h = (std::min)(cand_h, (std::max)(min_h, work_phys_h));
        phys_x = mi.rcWork.left + (work_phys_w - phys_w) / 2;
        phys_y = mi.rcWork.top + (work_phys_h - phys_h) / 2;
        resolved_dpi = fallback_dpi;
      }
    }
  }
  if (ReadRegDword(L"Maximized", &reg_max)) {
    maximized = reg_max != 0;
  }

  return SavedBounds{
      RECT{phys_x, phys_y, phys_x + phys_w, phys_y + phys_h},
      resolved_dpi,
      maximized,
  };
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t* command_line, _In_ int show_command) {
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
  const SavedBounds saved = LoadSavedWindowBounds();
  window.SetStartMaximized(saved.start_maximized);
  window.SetInitialNormalBounds(saved.physical_rect, saved.dpi);
  if (!window.CreateWithPhysicalRect(
          L"Valence \u00B7 \u85E5\u6B77\u8207\u8840\u85E5\u6FC3\u5EA6\u5DE5\u4F5C\u53F0",
          saved.physical_rect)) {
    return EXIT_FAILURE;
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
