#include "window_state.h"

#include <flutter_windows.h>

#include <algorithm>

namespace {

constexpr const wchar_t kRegKey[] = L"Software\\Glinbor10\\Streamore";
constexpr const wchar_t kRegValue[] = L"Window";

constexpr SIZE kDefaultSize = {1280, 720};
constexpr SIZE kMinimumSize = {960, 600};

// Part of the title bar that must be on screen to be able to grab it.
constexpr LONG kTitleHeight = 32;
constexpr LONG kGrabWidth = 100;

struct Stored {
  RECT frame;
  DWORD maximized;
};

LONG Width(const RECT& rect) { return rect.right - rect.left; }
LONG Height(const RECT& rect) { return rect.bottom - rect.top; }

RECT WorkArea(HMONITOR monitor) {
  MONITORINFO info = {};
  info.cbSize = sizeof(info);
  ::GetMonitorInfo(monitor, &info);
  return info.rcWork;
}

// Converts |size| from logical pixels and fits it in the work area.
SIZE FitSize(SIZE size, HMONITOR monitor) {
  const RECT work = WorkArea(monitor);
  const int dpi = static_cast<int>(FlutterDesktopGetDpiForMonitor(monitor));
  return {std::min<LONG>(::MulDiv(size.cx, dpi, 96), Width(work)),
          std::min<LONG>(::MulDiv(size.cy, dpi, 96), Height(work))};
}

}  // namespace

WindowState::WindowState() {
  Stored stored = {};
  DWORD size = sizeof(stored);
  if (::RegGetValue(HKEY_CURRENT_USER, kRegKey, kRegValue, RRF_RT_REG_BINARY,
                    nullptr, &stored, &size) == ERROR_SUCCESS &&
      size == sizeof(stored)) {
    frame_ = stored.frame;
    maximized_ = stored.maximized != 0;
  }
}

RECT WindowState::InitialFrame() const {
  if (Width(frame_) > 0 && Height(frame_) > 0) {
    const RECT title = {frame_.left, frame_.top, frame_.right,
                        frame_.top + kTitleHeight};
    HMONITOR monitor = ::MonitorFromRect(&title, MONITOR_DEFAULTTONULL);
    if (monitor) {
      const RECT work = WorkArea(monitor);
      RECT visible = {};
      ::IntersectRect(&visible, &title, &work);
      if (Width(visible) >= kGrabWidth &&
          Height(visible) >= kTitleHeight / 2) {
        const SIZE minimum = MinimumSize(monitor);
        const LONG width =
            std::clamp(Width(frame_), minimum.cx, Width(work));
        const LONG height =
            std::clamp(Height(frame_), minimum.cy, Height(work));
        return {frame_.left, frame_.top, frame_.left + width,
                frame_.top + height};
      }
    }
  }

  HMONITOR monitor = ::MonitorFromPoint({0, 0}, MONITOR_DEFAULTTOPRIMARY);
  const RECT work = WorkArea(monitor);
  const SIZE size = FitSize(kDefaultSize, monitor);
  const LONG left = work.left + (Width(work) - size.cx) / 2;
  const LONG top = work.top + (Height(work) - size.cy) / 2;
  return {left, top, left + size.cx, top + size.cy};
}

void WindowState::Track(HWND window) {
  // The player removes the frame from the window to go full screen.
  const LONG_PTR style = ::GetWindowLongPtr(window, GWL_STYLE);
  if ((style & WS_OVERLAPPEDWINDOW) != WS_OVERLAPPEDWINDOW ||
      !::IsWindowVisible(window) || ::IsIconic(window)) {
    return;
  }
  maximized_ = ::IsZoomed(window) != FALSE;
  if (!maximized_) {
    ::GetWindowRect(window, &frame_);
  }
}

void WindowState::Save() const {
  const Stored stored = {frame_, maximized_ ? 1u : 0u};
  ::RegSetKeyValue(HKEY_CURRENT_USER, kRegKey, kRegValue, REG_BINARY, &stored,
                   sizeof(stored));
}

SIZE WindowState::MinimumSize(HMONITOR monitor) {
  return FitSize(kMinimumSize, monitor);
}
