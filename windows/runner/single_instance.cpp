#include "single_instance.h"

#include <windows.h>

#include "win32_window.h"

namespace {

constexpr const wchar_t kMutexName[] = L"Local\\Glinbor10.Streamore.Instance";

// The other process may still be opening its window, or closing: wait a
// little for either.
constexpr int kAttempts = 50;
constexpr DWORD kWaitMs = 100;

}  // namespace

bool ClaimSingleInstance(const wchar_t* title) {
  for (int i = 0; i < kAttempts; i++) {
    HANDLE mutex = ::CreateMutex(nullptr, FALSE, kMutexName);
    if (mutex && ::GetLastError() != ERROR_ALREADY_EXISTS) {
      // Left open on purpose: Windows closes it when the process ends.
      return true;
    }
    if (mutex) {
      ::CloseHandle(mutex);
    }
    HWND window = ::FindWindow(kWindowClassName, title);
    if (window) {
      if (::IsIconic(window)) {
        ::ShowWindow(window, SW_RESTORE);
      }
      ::SetForegroundWindow(window);
      return false;
    }
    ::Sleep(kWaitMs);
  }
  // The other process has no window and does not end: opening a second one is
  // better than not opening at all.
  return true;
}
