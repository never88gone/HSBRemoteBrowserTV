#ifndef RUNNER_DESKTOP_NATIVE_PLUGIN_H_
#define RUNNER_DESKTOP_NATIVE_PLUGIN_H_

#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <memory>
#include <optional>
#include <string>

class DesktopNativePlugin {
 public:
  DesktopNativePlugin();
  ~DesktopNativePlugin();

  void Register(flutter::FlutterViewController* controller, HWND hwnd);
  void Unregister();

  // 处理托盘与隐藏逻辑：返回 true 表示事件已拦截并处理
  std::optional<LRESULT> HandleWindowMessage(HWND hwnd, UINT message,
                                             WPARAM wparam, LPARAM lparam);

  void ShowMainWindow();
  void HideToTray();

 private:
  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  void SetupTrayIcon(HWND hwnd);
  void RemoveTrayIcon();
  void ShowTrayContextMenu(HWND hwnd);

  HWND hwnd_ = nullptr;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  bool tray_added_ = false;
  bool is_quitting_ = false;
  bool privacy_paused_tray_ = false;
  int connected_count_tray_ = 0;
  bool monitoring_tray_ = false;

  // CPU 与网络速率采样缓存
  ULONGLONG prev_idle_time_ = 0;
  ULONGLONG prev_kernel_time_ = 0;
  ULONGLONG prev_user_time_ = 0;
  bool has_prev_cpu_ = false;

  ULONGLONG prev_net_in_ = 0;
  ULONGLONG prev_net_out_ = 0;
  ULONGLONG prev_net_tick_ms_ = 0;
  bool has_prev_net_ = false;

  // GDI+ token
  ULONG_PTR gdiplus_token_ = 0;

  // mDNS / DnsServiceRegister 状态
  HMODULE dnsapi_module_ = nullptr;
  void* mdns_cancel_token_ = nullptr;
  std::wstring mdns_instance_name_;
  std::wstring mdns_host_target_;
  int mdns_port_ = 0;
};

#endif  // RUNNER_DESKTOP_NATIVE_PLUGIN_H_
