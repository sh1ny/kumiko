#include "flutter_window.h"

#include <dwmapi.h>
#include <commctrl.h>
#include <windowsx.h>
#include <flutter/method_result_functions.h>
#include <flutter/standard_method_codec.h>

#include <cstdio>
#include <cmath>
#include <optional>
#include <utility>

#include "flutter/generated_plugin_registrant.h"
#ifdef _DEBUG
#include <flutter_windows.h>
#include "utils.h"
#endif

namespace {

// Use the documented attribute IDs so older build SDKs can still compile.
constexpr DWORD kImmersiveMode = 20;
constexpr DWORD kCaptionColor = 35;
constexpr DWORD kCaptionText = 36;
constexpr COLORREF kDefaultDwmColor = 0xFFFFFFFF;
constexpr UINT kCheckSettingsGeometry = WM_APP + 31;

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

LRESULT CALLBACK SettingsChildProc(HWND child, UINT message, WPARAM wparam,
                                   LPARAM lparam, UINT_PTR, DWORD_PTR) {
  if (message == WM_NCHITTEST &&
      SendMessage(GetParent(child), message, wparam, lparam) != HTCLIENT) {
    return HTTRANSPARENT;
  }
  return DefSubclassProc(child, message, wparam, lparam);
}

int Physical(HWND hwnd, double logical) {
  return static_cast<int>(std::lround(logical * GetDpiForWindow(hwnd) / 96.0));
}

int ResizeInset(HWND hwnd) {
  const UINT dpi = GetDpiForWindow(hwnd);
  return GetSystemMetricsForDpi(SM_CYSIZEFRAME, dpi) +
         GetSystemMetricsForDpi(SM_CXPADDEDBORDER, dpi);
}

Value SystemColor(int role) {
  const COLORREF color = GetSysColor(role);
  return Value(static_cast<int64_t>(0xff000000u | (GetRValue(color) << 16) |
                                    (GetGValue(color) << 8) | GetBValue(color)));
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
#ifdef _DEBUG
  const auto args = GetCommandLineArguments();
  if (args.size() == 3 && args.back() == "--settings-caption") {
    FlutterDesktopPluginRegistrarRegisterTopLevelWindowProcDelegate(
        flutter_controller_->engine()->GetRegistrarForPlugin(
            "SettingsCaptionFixture"),
        [](HWND window, UINT message, WPARAM wparam, LPARAM, void*, LRESULT*) {
          constexpr wchar_t property[] = L"Kumiko.Test.SettingsSizeKind";
          if (message == WM_SIZE) {
            SetProp(window, property, reinterpret_cast<HANDLE>(wparam + 1));
          } else if (message == WM_DESTROY) {
            RemoveProp(window, property);
          }
          return false;
        },
        nullptr);
  }
#endif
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
        const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
        if (call.method_name() == "setSettingsFrame") {
          const auto* revision = args ? CaptionArg<int32_t>(*args, "revision") : nullptr;
          const auto* active = args ? CaptionArg<bool>(*args, "active") : nullptr;
          const auto* height = args ? CaptionArg<double>(*args, "height") : nullptr;
          const auto* leading = args ? CaptionArg<double>(*args, "leadingTools") : nullptr;
          const auto* trailing = args ? CaptionArg<double>(*args, "trailingTools") : nullptr;
          const auto* button_width = args ? CaptionArg<double>(*args, "buttonWidth") : nullptr;
          if (!revision || !active || !height || !leading || !trailing || !button_width ||
              !(*button_width > 0 && *button_width <= 128) ||
              !(*height > 0 && *height <= 128) ||
              !(*leading >= 0 && *leading <= 256) ||
              !(*trailing >= 0 && *trailing <= 512) ||
              (*revision == 0 ? *active : *revision <= settings_revision_)) {
            result->Error("stale-settings-frame", "Invalid Settings frame request");
            return;
          }
          settings_revision_ = *revision;
          settings_geometry_failed_ = false;
          settings_geometry_check_posted_ = false;
          settings_height_ = *height;
          settings_leading_ = *leading;
          settings_trailing_ = *trailing;
          settings_button_width_ = *button_width;
          RECT client{};
          const bool usable = !*active || IsIconic(GetHandle()) ||
              (GetClientRect(GetHandle(), &client) &&
               client.right >= Physical(GetHandle(), *leading + *trailing));
          if (!usable || !SetSettingsFrame(*active)) {
            SetSettingsFrame(false);
            result->Error("settings-frame", "Windows refused the Settings frame");
            return;
          }
          result->Success(SettingsFrameMetrics());
          return;
        }
        if (call.method_name() == "settingsWindowCommand") {
          const auto* revision = args ? CaptionArg<int32_t>(*args, "revision") : nullptr;
          const auto* command = args ? CaptionArg<std::string>(*args, "command") : nullptr;
          if (!settings_frame_ || !revision || *revision != settings_revision_ || !command) {
            result->Error("stale-settings-frame", "Settings caption no longer owns input");
            return;
          }
          const UINT code = *command == "minimize" ? SC_MINIMIZE :
                            *command == "toggleMaximize" ? (IsZoomed(GetHandle()) ? SC_RESTORE : SC_MAXIMIZE) :
                            *command == "close" ? SC_CLOSE : 0;
          if (!code || !PostMessage(GetHandle(), WM_SYSCOMMAND, code, 0)) {
            result->Error("settings-window-command", "Windows did not accept the command");
            return;
          }
          result->Success();
          return;
        }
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

bool FlutterWindow::SetSettingsFrame(bool active) {
  if (settings_frame_ == active) return true;
  const HWND hwnd = GetHandle();
  const HWND child = flutter_controller_->view()->GetNativeWindow();
  if (active) {
    const auto length = GetWindowTextLength(hwnd);
    normal_title_.resize(static_cast<size_t>(length) + 1);
    const auto copied = GetWindowText(hwnd, normal_title_.data(), length + 1);
    normal_title_.resize(copied);
    if (!SetWindowSubclass(child, SettingsChildProc, 1, 0)) return false;
  } else {
    RemoveWindowSubclass(child, SettingsChildProc, 1);
    settings_max_hover_ = false;
    settings_max_pressed_ = false;
    if (GetCapture() == hwnd) ReleaseCapture();
  }
  settings_frame_ = active;
  const DWMNCRENDERINGPOLICY policy =
      active ? DWMNCRP_DISABLED : DWMNCRP_USEWINDOWSTYLE;
  const HRESULT rendering = DwmSetWindowAttribute(
      hwnd, DWMWA_NCRENDERING_POLICY, &policy, sizeof(policy));
  const bool title = SetWindowText(
      hwnd, active ? L"Kumiko \x2014 Settings" : normal_title_.c_str());
  const bool frame = SetWindowPos(hwnd, nullptr, 0, 0, 0, 0,
      SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED);
  return SUCCEEDED(rendering) && title && frame;
}

Value FlutterWindow::SettingsFrameMetrics() {
  const HWND hwnd = GetHandle();
  flutter::EncodableMap snapshot{
      {Value("active"), Value(settings_frame_)},
      {Value("revision"), Value(settings_revision_)},
      {Value("serial"), Value(++settings_serial_)},
      {Value("height"), Value(settings_height_)},
      {Value("maximized"), Value(IsZoomed(hwnd) != FALSE)},
      {Value("minimized"), Value(IsIconic(hwnd) != FALSE)},
      {Value("maximizeHovered"), Value(settings_max_hover_)},
      {Value("maximizePressed"), Value(settings_max_pressed_)},
  };
  HIGHCONTRAST contrast{};
  contrast.cbSize = sizeof(contrast);
  if (SystemParametersInfo(SPI_GETHIGHCONTRAST, contrast.cbSize, &contrast, 0) &&
      (contrast.dwFlags & HCF_HIGHCONTRASTON)) {
    snapshot.emplace(Value("systemColors"), Value(flutter::EncodableMap{
        {Value("background"), SystemColor(COLOR_BTNFACE)},
        {Value("foreground"), SystemColor(COLOR_BTNTEXT)},
        {Value("highlight"), SystemColor(COLOR_HIGHLIGHT)},
        {Value("highlightText"), SystemColor(COLOR_HIGHLIGHTTEXT)},
    }));
  }
  return Value(std::move(snapshot));
}

void FlutterWindow::SendSettingsMetrics() {
  if ((!settings_frame_ && !settings_geometry_failed_) || !appearance_channel_) return;
  if (settings_metrics_waiting_) {
    settings_metrics_pending_ = true;
    return;
  }
  settings_metrics_waiting_ = true;
  const auto acknowledged = [this]() {
    settings_metrics_waiting_ = false;
    if (std::exchange(settings_metrics_pending_, false)) SendSettingsMetrics();
  };
  auto snapshot = SettingsFrameMetrics();
  if (std::exchange(settings_geometry_failed_, false)) {
    std::get<flutter::EncodableMap>(snapshot).emplace(
        Value("error"), Value("Windows Settings caption has no usable geometry"));
  }
  appearance_channel_->InvokeMethod(
      "settingsFrameMetrics", std::make_unique<Value>(std::move(snapshot)),
      std::make_unique<flutter::MethodResultFunctions<>>(
          [acknowledged](const Value*) { acknowledged(); },
          [acknowledged](const std::string&, const std::string&, const Value*) {
            acknowledged();
          }, acknowledged));
}

void FlutterWindow::OnDestroy() {
  if (settings_frame_ && flutter_controller_) {
    RemoveWindowSubclass(flutter_controller_->view()->GetNativeWindow(),
                         SettingsChildProc, 1);
    settings_frame_ = false;
  }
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

  if (message == kCheckSettingsGeometry) {
    if (wparam != static_cast<WPARAM>(settings_revision_)) return 0;
    settings_geometry_check_posted_ = false;
    RECT client{};
    if (settings_frame_ && !IsIconic(hwnd) &&
        (!GetClientRect(hwnd, &client) ||
         client.right < Physical(hwnd, settings_leading_ + settings_trailing_))) {
      settings_geometry_failed_ = true;
      SetSettingsFrame(false);
      SendSettingsMetrics();
    }
    return 0;
  }
  bool refresh_settings_geometry = false;
  if (settings_frame_) {
    switch (message) {
      case WM_NCCALCSIZE:
        // DWM does not paint the restored non-client frame in Settings.
        // Let Flutter cover it while keeping native hit testing below.
        if (!IsZoomed(hwnd)) return 0;
        if (wparam) {
          auto* params = reinterpret_cast<NCCALCSIZE_PARAMS*>(lparam);
          const LONG top = params->rgrc[0].top;
          DefWindowProc(hwnd, message, wparam, lparam);
          params->rgrc[0].top = top + ResizeInset(hwnd);
          return 0;
        }
        break;
      case WM_NCPAINT:
        return 0;
      case WM_NCHITTEST: {
        const auto native = DefWindowProc(hwnd, message, wparam, lparam);
        if (native != HTCLIENT) return native;
        POINT point{GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)};
        ScreenToClient(hwnd, &point);
        RECT client{};
        GetClientRect(hwnd, &client);
        if (!IsZoomed(hwnd)) {
          const int inset = ResizeInset(hwnd);
          const bool left = point.x < inset;
          const bool right = point.x >= client.right - inset;
          if (point.y < inset) return left ? HTTOPLEFT : right ? HTTOPRIGHT : HTTOP;
          if (point.y >= client.bottom - inset) {
            return left ? HTBOTTOMLEFT : right ? HTBOTTOMRIGHT : HTBOTTOM;
          }
          if (left) return HTLEFT;
          if (right) return HTRIGHT;
        }
        if (point.y < 0 || point.y >= Physical(hwnd, settings_height_)) return HTCLIENT;
        const int from_right = client.right - point.x;
        if (from_right > Physical(hwnd, settings_button_width_) &&
            from_right <= Physical(hwnd, 2 * settings_button_width_)) {
          return HTMAXBUTTON;
        }
        if (point.x < Physical(hwnd, settings_leading_) ||
            point.x >= client.right - Physical(hwnd, settings_trailing_)) {
          return HTCLIENT;
        }
        return HTCAPTION;
      }
      case WM_NCMOUSEMOVE: {
        const bool hover = wparam == HTMAXBUTTON;
        if (hover != settings_max_hover_) {
          settings_max_hover_ = hover;
          SendSettingsMetrics();
          if (hover) {
            TRACKMOUSEEVENT tracking{sizeof(tracking), TME_LEAVE | TME_NONCLIENT,
                                    hwnd, 0};
            TrackMouseEvent(&tracking);
          }
        }
        break;
      }
      case WM_NCMOUSELEAVE:
        if (std::exchange(settings_max_hover_, false)) SendSettingsMetrics();
        break;
      case WM_NCLBUTTONDOWN:
        if (wparam == HTMAXBUTTON) {
          SetCapture(hwnd);
          settings_max_pressed_ = GetCapture() == hwnd;
          SendSettingsMetrics();
          return 0;
        }
        break;
      case WM_LBUTTONUP:
        if (settings_max_pressed_) {
          POINT point{GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)};
          ClientToScreen(hwnd, &point);
          const bool activate = SendMessage(
              hwnd, WM_NCHITTEST, 0, MAKELPARAM(point.x, point.y)) == HTMAXBUTTON;
          settings_max_pressed_ = false;
          settings_max_hover_ = activate;
          ReleaseCapture();
          SendSettingsMetrics();
          if (activate) PostMessage(hwnd, WM_SYSCOMMAND,
              IsZoomed(hwnd) ? SC_RESTORE : SC_MAXIMIZE, 0);
          return 0;
        }
        break;
      case WM_CANCELMODE:
        if (GetCapture() == hwnd) ReleaseCapture();
        break;
      case WM_CAPTURECHANGED:
        if (std::exchange(settings_max_pressed_, false)) SendSettingsMetrics();
        break;
      case WM_NCRBUTTONUP:
        if (wparam == HTCAPTION) {
          const HMENU menu = GetSystemMenu(hwnd, FALSE);
          if (!menu) return 0;
          const bool maximized = IsZoomed(hwnd) != FALSE;
          EnableMenuItem(menu, SC_RESTORE, MF_BYCOMMAND |
              (maximized ? MF_ENABLED : MF_GRAYED));
          EnableMenuItem(menu, SC_MAXIMIZE, MF_BYCOMMAND |
              (maximized ? MF_GRAYED : MF_ENABLED));
          EnableMenuItem(menu, SC_MOVE, MF_BYCOMMAND |
              (maximized ? MF_GRAYED : MF_ENABLED));
          EnableMenuItem(menu, SC_SIZE, MF_BYCOMMAND |
              (maximized ? MF_GRAYED : MF_ENABLED));
          const UINT command = TrackPopupMenuEx(
              menu, TPM_RETURNCMD | TPM_RIGHTBUTTON, GET_X_LPARAM(lparam),
              GET_Y_LPARAM(lparam), hwnd, nullptr);
          if (command) PostMessage(hwnd, WM_SYSCOMMAND, command, 0);
          return 0;
        }
        break;
      case WM_SIZE:
      case WM_DPICHANGED:
      case WM_SETTINGCHANGE:
      case WM_SYSCOLORCHANGE:
        refresh_settings_geometry = true;
        break;
    }
  }

  // Give Flutter, including plugins, an opportunity to handle window messages.
  std::optional<LRESULT> result;
  if (flutter_controller_) {
    result = flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                           lparam);
  }
  if (!result) {
    if (message == WM_FONTCHANGE) {
      flutter_controller_->engine()->ReloadSystemFonts();
    }
    result = Win32Window::MessageHandler(hwnd, message, wparam, lparam);
  }

  // Refresh Settings geometry after the normal message path.
  if (refresh_settings_geometry && settings_frame_) {
    RECT client{};
    if (!IsIconic(hwnd) &&
        (!GetClientRect(hwnd, &client) ||
         client.right < Physical(hwnd, settings_leading_ + settings_trailing_))) {
      if (!settings_geometry_check_posted_) {
        settings_geometry_check_posted_ = PostMessage(
            hwnd, kCheckSettingsGeometry, settings_revision_, 0) != FALSE;
      }
    } else {
      SendSettingsMetrics();
    }
  }
  return *result;
}
