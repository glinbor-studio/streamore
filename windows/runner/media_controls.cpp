#include "media_controls.h"

#include <flutter/standard_method_codec.h>
#include <roapi.h>
#include <systemmediatransportcontrolsinterop.h>
#include <wrl/event.h>
#include <wrl/ftm.h>
#include <wrl/implements.h>
#include <wrl/wrappers/corewrappers.h>

namespace {

using ABI::Windows::Foundation::ITypedEventHandler;
using ABI::Windows::Media::ISystemMediaTransportControls;
using ABI::Windows::Media::ISystemMediaTransportControlsButtonPressedEventArgs;
using ABI::Windows::Media::ISystemMediaTransportControlsDisplayUpdater;
using ABI::Windows::Media::IVideoDisplayProperties;
using ABI::Windows::Media::MediaPlaybackStatus_Closed;
using ABI::Windows::Media::MediaPlaybackStatus_Paused;
using ABI::Windows::Media::MediaPlaybackStatus_Playing;
using ABI::Windows::Media::MediaPlaybackType_Video;
using ABI::Windows::Media::SystemMediaTransportControls;
using ABI::Windows::Media::SystemMediaTransportControlsButton;
using ABI::Windows::Media::SystemMediaTransportControlsButton_Next;
using ABI::Windows::Media::SystemMediaTransportControlsButton_Pause;
using ABI::Windows::Media::SystemMediaTransportControlsButton_Play;
using ABI::Windows::Media::SystemMediaTransportControlsButton_Previous;
using ABI::Windows::Media::SystemMediaTransportControlsButtonPressedEventArgs;
using Microsoft::WRL::Callback;
using Microsoft::WRL::ClassicCom;
using Microsoft::WRL::ComPtr;
using Microsoft::WRL::FtmBase;
using Microsoft::WRL::Implements;
using Microsoft::WRL::RuntimeClassFlags;
using Microsoft::WRL::Wrappers::HStringReference;

using ButtonHandler =
    ITypedEventHandler<SystemMediaTransportControls*,
                       SystemMediaTransportControlsButtonPressedEventArgs*>;

constexpr const char kChannel[] = "dev.streamora.streamora/media_controls";

bool Flag(const flutter::EncodableMap& map, const char* key) {
  const auto it = map.find(flutter::EncodableValue(key));
  const bool* value =
      it == map.end() ? nullptr : std::get_if<bool>(&it->second);
  return value && *value;
}

std::wstring Text(const flutter::EncodableMap& map, const char* key) {
  const auto it = map.find(flutter::EncodableValue(key));
  const std::string* value =
      it == map.end() ? nullptr : std::get_if<std::string>(&it->second);
  if (!value || value->empty()) {
    return std::wstring();
  }
  const int size = static_cast<int>(value->size());
  const int length =
      ::MultiByteToWideChar(CP_UTF8, 0, value->data(), size, nullptr, 0);
  std::wstring text(length, L'\0');
  ::MultiByteToWideChar(CP_UTF8, 0, value->data(), size, text.data(), length);
  return text;
}

}  // namespace

MediaControls::MediaControls(HWND window, flutter::BinaryMessenger* messenger)
    : window_(window),
      button_message_(::RegisterWindowMessage(L"Streamore.MediaButton")),
      channel_(
          std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
              messenger, kChannel,
              &flutter::StandardMethodCodec::GetInstance())) {
  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == "update") {
          const auto* arguments =
              std::get_if<flutter::EncodableMap>(call.arguments());
          if (arguments && Connect()) {
            Update(*arguments);
          }
          result->Success();
        } else if (call.method_name() == "clear") {
          Clear();
          result->Success();
        } else {
          result->NotImplemented();
        }
      });
}

MediaControls::~MediaControls() {
  channel_->SetMethodCallHandler(nullptr);
  Clear();
  if (controls_) {
    controls_->remove_ButtonPressed(button_token_);
  }
}

bool MediaControls::Connect() {
  if (controls_) {
    return true;
  }
  ComPtr<ISystemMediaTransportControlsInterop> interop;
  if (FAILED(::RoGetActivationFactory(
          HStringReference(
              RuntimeClass_Windows_Media_SystemMediaTransportControls)
              .Get(),
          IID_PPV_ARGS(&interop)))) {
    return false;
  }
  ComPtr<ISystemMediaTransportControls> controls;
  if (FAILED(interop->GetForWindow(window_, IID_PPV_ARGS(&controls)))) {
    return false;
  }
  const auto handler = Callback<
      Implements<RuntimeClassFlags<ClassicCom>, ButtonHandler, FtmBase>>(
      [window = window_, message = button_message_](
          ISystemMediaTransportControls*,
          ISystemMediaTransportControlsButtonPressedEventArgs* args) {
        SystemMediaTransportControlsButton button;
        if (SUCCEEDED(args->get_Button(&button))) {
          ::PostMessage(window, message, static_cast<WPARAM>(button), 0);
        }
        return S_OK;
      });
  if (FAILED(controls->add_ButtonPressed(handler.Get(), &button_token_))) {
    return false;
  }
  controls_ = controls;
  return true;
}

void MediaControls::Update(const flutter::EncodableMap& arguments) {
  controls_->put_IsPlayEnabled(TRUE);
  controls_->put_IsPauseEnabled(TRUE);
  controls_->put_IsPreviousEnabled(Flag(arguments, "hasPrevious"));
  controls_->put_IsNextEnabled(Flag(arguments, "hasNext"));
  controls_->put_PlaybackStatus(Flag(arguments, "playing")
                                    ? MediaPlaybackStatus_Playing
                                    : MediaPlaybackStatus_Paused);

  ComPtr<ISystemMediaTransportControlsDisplayUpdater> display;
  ComPtr<IVideoDisplayProperties> video;
  if (SUCCEEDED(controls_->get_DisplayUpdater(&display)) &&
      SUCCEEDED(display->put_Type(MediaPlaybackType_Video)) &&
      SUCCEEDED(display->get_VideoProperties(&video))) {
    const std::wstring title = Text(arguments, "title");
    const std::wstring subtitle = Text(arguments, "subtitle");
    video->put_Title(HStringReference(title.c_str()).Get());
    video->put_Subtitle(HStringReference(subtitle.c_str()).Get());
    display->Update();
  }
  controls_->put_IsEnabled(TRUE);
}

void MediaControls::Clear() {
  if (!controls_) {
    return;
  }
  controls_->put_PlaybackStatus(MediaPlaybackStatus_Closed);
  ComPtr<ISystemMediaTransportControlsDisplayUpdater> display;
  if (SUCCEEDED(controls_->get_DisplayUpdater(&display))) {
    display->ClearAll();
    display->Update();
  }
  controls_->put_IsEnabled(FALSE);
}

bool MediaControls::HandleMessage(UINT message, WPARAM wparam) {
  if (message != button_message_) {
    return false;
  }
  const char* action = nullptr;
  switch (static_cast<SystemMediaTransportControlsButton>(wparam)) {
    case SystemMediaTransportControlsButton_Play:
      action = "play";
      break;
    case SystemMediaTransportControlsButton_Pause:
      action = "pause";
      break;
    case SystemMediaTransportControlsButton_Previous:
      action = "previous";
      break;
    case SystemMediaTransportControlsButton_Next:
      action = "next";
      break;
    default:
      break;
  }
  if (action) {
    channel_->InvokeMethod(action, nullptr);
  }
  return true;
}
