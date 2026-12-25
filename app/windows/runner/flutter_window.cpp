#include "flutter_window.h"

#include <dwmapi.h>
#include <flutter/standard_method_codec.h>

#include <optional>
#include <variant>

#include "flutter/generated_plugin_registrant.h"

// Missing from a Windows SDK older than 10.0.22000.0.
#ifndef DWMWA_USE_IMMERSIVE_DARK_MODE
#define DWMWA_USE_IMMERSIVE_DARK_MODE 20
#endif
#ifndef DWMWA_CAPTION_COLOR
#define DWMWA_CAPTION_COLOR 35
#endif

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

  // The app tells the title bar when it switches between light and dark
  // (Settings -> Appearance), as on a Mac (MainFlutterWindow.swift).
  look_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "betterbudget/window",
          &flutter::StandardMethodCodec::GetInstance());
  look_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        const auto* args =
            call.method_name() == "setLook"
                ? std::get_if<flutter::EncodableMap>(call.arguments())
                : nullptr;
        if (!args) {
          result->NotImplemented();
          return;
        }
        const auto dark = args->find(flutter::EncodableValue("dark"));
        const auto ground = args->find(flutter::EncodableValue("ground"));
        if (dark == args->end() || ground == args->end() ||
            !std::holds_alternative<bool>(dark->second)) {
          result->NotImplemented();
          return;
        }
        const int64_t argb = ground->second.LongValue();
        look_ = Look{std::get<bool>(dark->second),
                     RGB((argb >> 16) & 0xFF, (argb >> 8) & 0xFF, argb & 0xFF)};
        ApplyLook();
        result->Success();
      });

  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::ApplyLook() {
  const BOOL dark = look_->dark;
  DwmSetWindowAttribute(GetHandle(), DWMWA_USE_IMMERSIVE_DARK_MODE, &dark,
                        sizeof(dark));
  // Windows 11 only; Windows 10 keeps its own dark or light title bar.
  DwmSetWindowAttribute(GetHandle(), DWMWA_CAPTION_COLOR, &look_->ground,
                        sizeof(look_->ground));
  // Windows 10 leaves the bar as it was drawn until the window is next made
  // active or not: drawn as the other for a moment, it is drawn again.
  const BOOL active = GetForegroundWindow() == GetHandle();
  DefWindowProc(GetHandle(), WM_NCACTIVATE, !active, 0);
  DefWindowProc(GetHandle(), WM_NCACTIVATE, active, 0);
}

void FlutterWindow::OnDestroy() {
  look_channel_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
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
    case WM_DWMCOLORIZATIONCOLORCHANGED:
      // Windows' own light or dark mustn't replace the one picked in the app.
      if (look_) {
        ApplyLook();
        return 0;
      }
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
