#ifndef RUNNER_WINDOW_STATE_H_
#define RUNNER_WINDOW_STATE_H_

#include <windows.h>

// Size, position and maximized state of the window, kept between runs.
// All sizes are in physical pixels.
class WindowState {
 public:
  // Loads what the last run saved, if anything.
  WindowState();

  // Where to open the window: where it was, or centered on the main monitor
  // the first time and when that place is no longer on any monitor.
  RECT InitialFrame() const;

  bool maximized() const { return maximized_; }

  // Takes note of the window after it moves, resizes or maximizes. Minimized
  // and full screen are ignored: they are not how it should open again.
  void Track(HWND window);

  // Stores it for the next run.
  void Save() const;

  // Smallest size of the window on |monitor|, never larger than its work area.
  static SIZE MinimumSize(HMONITOR monitor);

 private:
  // Empty until there is a known place.
  RECT frame_ = {};
  bool maximized_ = false;
};

#endif  // RUNNER_WINDOW_STATE_H_
