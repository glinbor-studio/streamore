#ifndef RUNNER_MEDIA_CONTROLS_H_
#define RUNNER_MEDIA_CONTROLS_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>
#include <windows.media.h>
#include <wrl/client.h>

#include <memory>
#include <string>

// Connects the player with the media controls of Windows: the media keys and
// the panel with the title. The Dart side is MediaControlsChannel.
class MediaControls {
 public:
  MediaControls(HWND window, flutter::BinaryMessenger* messenger);
  ~MediaControls();

  MediaControls(const MediaControls&) = delete;
  MediaControls& operator=(const MediaControls&) = delete;

  // Passes a pressed button on to the player. Returns false when |message| is
  // not one of ours.
  bool HandleMessage(UINT message, WPARAM wparam);

 private:
  // Asks Windows for the controls the first time. Returns false without them.
  bool Connect();

  void Update(const flutter::EncodableMap& arguments);
  void Clear();

  HWND window_;
  // Windows reports the buttons on another thread; this message brings them
  // to the one of the window.
  UINT button_message_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  Microsoft::WRL::ComPtr<ABI::Windows::Media::ISystemMediaTransportControls>
      controls_;
  EventRegistrationToken button_token_ = {};
};

#endif  // RUNNER_MEDIA_CONTROLS_H_
