#include "flutter_window.h"

#include <dwmapi.h>
#include <flutter/method_result_functions.h>
#include <flutter/standard_method_codec.h>

#include <cstdio>
#include <optional>

#include "flutter/generated_plugin_registrant.h"

namespace {

// Use the documented attribute IDs so older build SDKs can still compile.
constexpr DWORD kImmersiveMode = 20;
constexpr DWORD kCaptionColor = 35;
constexpr DWORD kCaptionText = 36;
constexpr COLORREF kDefaultDwmColor = 0xFFFFFFFF;

using Value = flutter::EncodableValue;
using Result = flutter::MethodResult<Value>;

template <typename T>
const T* CaptionArg(const flutter::EncodableMap& args, const char* name) {
  const auto it = args.find(Value(name));
  return it == args.end() ? nullptr : std::get_if<T>(&it->second);
}

COLORREF ToColorRef(int32_t rgb) {
  return RGB((rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF);
}

std::string HexResult(HRESULT status) {
  char text[11];
  std::snprintf(text, sizeof(text), "0x%08lX",
                static_cast<unsigned long>(status));
  return text;
}

void CaptionError(Result& result, const char* attribute, HRESULT status,
                  HRESULT rollback = S_OK) {
  flutter::EncodableMap details{
      {Value("attribute"), Value(attribute)},
      {Value("hresult"), Value(HexResult(status))},
  };
  if (FAILED(rollback)) {
    details.emplace(Value("rollbackHresult"), Value(HexResult(rollback)));
  }
  result.Error("caption-attribute", "DWM rejected caption appearance",
               Value(details));
}

void ApplyCaption(HWND window, const flutter::MethodCall<Value>& call,
                  std::unique_ptr<Result> result) {
  if (call.method_name() != "applyCaption") {
    result->NotImplemented();
    return;
  }
  const auto* args = call.arguments()
                         ? std::get_if<flutter::EncodableMap>(call.arguments())
                         : nullptr;
  const auto* dark = args ? CaptionArg<bool>(*args, "dark") : nullptr;
  const auto* bg = args ? CaptionArg<int32_t>(*args, "background") : nullptr;
  const auto* fg = args ? CaptionArg<int32_t>(*args, "foreground") : nullptr;
  if (!dark || !bg || !fg) {
    result->Error("caption-arguments", "Expected a dark flag and RGB colours");
    return;
  }

  const BOOL immersive = *dark ? TRUE : FALSE;
  const HRESULT hint = DwmSetWindowAttribute(
      window, kImmersiveMode, &immersive, sizeof(immersive));
  if (FAILED(hint)) {
    CaptionError(*result, "DWMWA_USE_IMMERSIVE_DARK_MODE", hint);
    return;
  }

  const COLORREF background = ToColorRef(*bg);
  const HRESULT caption = DwmSetWindowAttribute(
      window, kCaptionColor, &background, sizeof(background));
  if (FAILED(caption)) {
    CaptionError(*result, "DWMWA_CAPTION_COLOR", caption);
    return;
  }

  const COLORREF foreground = ToColorRef(*fg);
  const HRESULT text = DwmSetWindowAttribute(
      window, kCaptionText, &foreground, sizeof(foreground));
  if (FAILED(text)) {
    // At startup both colours are OS defaults. Don't leave only the dark
    // background applied with unknown native text contrast.
    const HRESULT reset = DwmSetWindowAttribute(
        window, kCaptionColor, &kDefaultDwmColor, sizeof(kDefaultDwmColor));
    CaptionError(*result, "DWMWA_TEXT_COLOR", text, reset);
    return;
  }
  result->Success();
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
  close_channel_.emplace(flutter_controller_->engine()->messenger(),
                         "kumiko/windows_close",
                         &flutter::StandardMethodCodec::GetInstance());
  appearance_channel_.emplace(flutter_controller_->engine()->messenger(),
                              "kumiko/windows_appearance",
                              &flutter::StandardMethodCodec::GetInstance());
  appearance_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<Value>& call,
             std::unique_ptr<Result> result) {
        ApplyCaption(GetHandle(), call, std::move(result));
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
  if (appearance_channel_) {
    appearance_channel_->SetMethodCallHandler(nullptr);
    appearance_channel_.reset();
  }
  close_channel_.reset();
  close_approved_ = false;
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
    if (close_approved_) {
      return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
    }
    // Flutter's last-window check counts auxiliary windows left by native
    // dialogs. Closing Kumiko's main window is always an app quit request.
    if (close_channel_) {
      close_channel_->InvokeMethod(
          "requestClose", nullptr,
          std::make_unique<flutter::MethodResultFunctions<>>(
              [this, hwnd](const flutter::EncodableValue* result) {
                const auto* approved =
                    result ? std::get_if<bool>(result) : nullptr;
                if (close_channel_ && !close_approved_ && approved &&
                    *approved) {
                  // Destroy the window outside the engine response callback.
                  close_approved_ = ::PostMessage(hwnd, WM_CLOSE, 0, 0) != 0;
                }
              },
              nullptr, nullptr));
    }
    return 0;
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
