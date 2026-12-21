#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>

#include <memory>
#include <optional>

#include "win32_window.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;
  std::optional<flutter::MethodChannel<flutter::EncodableValue>> close_channel_;
  std::optional<flutter::MethodChannel<flutter::EncodableValue>>
      appearance_channel_;
  bool close_approved_ = false;
  bool SetSettingsFrame(bool active);
  flutter::EncodableValue SettingsFrameMetrics();
  void SendSettingsMetrics();
  bool settings_frame_ = false;
  bool settings_metrics_waiting_ = false;
  bool settings_metrics_pending_ = false;
  bool settings_geometry_failed_ = false;
  bool settings_geometry_check_posted_ = false;
  bool settings_max_hover_ = false;
  bool settings_max_pressed_ = false;
  int32_t settings_revision_ = 0;
  int32_t settings_serial_ = 0;
  double settings_height_ = 32;
  double settings_leading_ = 48;
  double settings_trailing_ = 174;
  double settings_button_width_ = 42;
  std::wstring normal_title_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
