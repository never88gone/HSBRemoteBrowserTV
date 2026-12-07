#include "desktop_native_plugin.h"

#include <flutter/standard_method_codec.h>

#include <endpointvolume.h>
#include <gdiplus.h>
#include <iphlpapi.h>
#include <mmdeviceapi.h>
#include <objbase.h>
#include <powrprof.h>
#include <shellapi.h>
#include <shlobj.h>
#include <windns.h>

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <map>
#include <string>
#include <vector>

#include "resource.h"

namespace {

constexpr UINT kWmTrayIcon = WM_APP + 101;
constexpr UINT kTrayIconId = 1001;
constexpr UINT kMenuShowWindow = 40001;
constexpr UINT kMenuTogglePrivacy = 40002;
constexpr UINT kMenuQuit = 40003;

std::wstring Utf8ToWide(const std::string& utf8) {
  if (utf8.empty()) return std::wstring();
  int len = ::MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(),
                                  static_cast<int>(utf8.size()), nullptr, 0);
  if (len <= 0) return std::wstring();
  std::wstring out(static_cast<size_t>(len), L'\0');
  ::MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(), static_cast<int>(utf8.size()),
                        &out[0], len);
  return out;
}

std::string WideToUtf8(const std::wstring& wide) {
  if (wide.empty()) return std::string();
  int len = ::WideCharToMultiByte(CP_UTF8, 0, wide.c_str(),
                                  static_cast<int>(wide.size()), nullptr, 0,
                                  nullptr, nullptr);
  if (len <= 0) return std::string();
  std::string out(static_cast<size_t>(len), '\0');
  ::WideCharToMultiByte(CP_UTF8, 0, wide.c_str(), static_cast<int>(wide.size()),
                        &out[0], len, nullptr, nullptr);
  return out;
}

const flutter::EncodableMap* GetArgMap(
    const flutter::MethodCall<flutter::EncodableValue>& call) {
  if (!call.arguments()) return nullptr;
  return std::get_if<flutter::EncodableMap>(call.arguments());
}

std::string GetStringArg(const flutter::EncodableMap* args, const char* key,
                         const std::string& fallback = "") {
  if (!args) return fallback;
  auto it = args->find(flutter::EncodableValue(key));
  if (it == args->end()) return fallback;
  if (const auto* s = std::get_if<std::string>(&it->second)) return *s;
  return fallback;
}

double GetDoubleArg(const flutter::EncodableMap* args, const char* key,
                    double fallback = 0.0) {
  if (!args) return fallback;
  auto it = args->find(flutter::EncodableValue(key));
  if (it == args->end()) return fallback;
  if (const auto* d = std::get_if<double>(&it->second)) return *d;
  if (const auto* i = std::get_if<int32_t>(&it->second)) {
    return static_cast<double>(*i);
  }
  if (const auto* i64 = std::get_if<int64_t>(&it->second)) {
    return static_cast<double>(*i64);
  }
  return fallback;
}

int GetIntArg(const flutter::EncodableMap* args, const char* key,
              int fallback = 0) {
  return static_cast<int>(GetDoubleArg(args, key, static_cast<double>(fallback)));
}

bool GetBoolArg(const flutter::EncodableMap* args, const char* key,
                bool fallback = false) {
  if (!args) return fallback;
  auto it = args->find(flutter::EncodableValue(key));
  if (it == args->end()) return fallback;
  if (const auto* b = std::get_if<bool>(&it->second)) return *b;
  return fallback;
}

struct MonitorEntry {
  int index = 0;
  HMONITOR handle = nullptr;
  RECT rect{};
  bool is_primary = false;
  std::string name;
};

BOOL CALLBACK EnumMonitorsProc(HMONITOR hMonitor, HDC, LPRECT lprcMonitor,
                               LPARAM dwData) {
  auto* list = reinterpret_cast<std::vector<MonitorEntry>*>(dwData);
  MONITORINFOEXW mi{};
  mi.cbSize = sizeof(mi);
  bool is_primary = false;
  if (::GetMonitorInfoW(hMonitor, &mi)) {
    is_primary = (mi.dwFlags & MONITORINFOF_PRIMARY) != 0;
  }
  MonitorEntry entry;
  entry.index = static_cast<int>(list->size());
  entry.handle = hMonitor;
  entry.rect = *lprcMonitor;
  entry.is_primary = is_primary;
  entry.name = "显示器 " + std::to_string(entry.index + 1) +
               (is_primary ? " (主屏)" : "");
  list->push_back(entry);
  return TRUE;
}

std::vector<MonitorEntry> EnumerateMonitors() {
  std::vector<MonitorEntry> list;
  ::EnumDisplayMonitors(nullptr, nullptr, EnumMonitorsProc,
                        reinterpret_cast<LPARAM>(&list));
  return list;
}

WORD MapVirtualKeyWin(const std::string& lower) {
  if (lower.size() == 1) {
    char c = lower[0];
    if (c >= 'a' && c <= 'z') {
      return static_cast<WORD>('A' + (c - 'a'));
    }
    if (c >= '0' && c <= '9') {
      return static_cast<WORD>(c);
    }
  }
  if (lower == "enter" || lower == "return") return VK_RETURN;
  if (lower == "backspace" || lower == "delete") return VK_BACK;
  if (lower == "forwarddelete") return VK_DELETE;
  if (lower == "escape" || lower == "esc") return VK_ESCAPE;
  if (lower == "tab") return VK_TAB;
  if (lower == "space") return VK_SPACE;
  if (lower == "left") return VK_LEFT;
  if (lower == "right") return VK_RIGHT;
  if (lower == "up") return VK_UP;
  if (lower == "down") return VK_DOWN;
  if (lower == "home") return VK_HOME;
  if (lower == "end") return VK_END;
  if (lower == "pageup") return VK_PRIOR;
  if (lower == "pagedown") return VK_NEXT;
  if (lower == "equal") return VK_OEM_PLUS;
  if (lower == "minus") return VK_OEM_MINUS;
  if (lower == "f1") return VK_F1;
  if (lower == "f2") return VK_F2;
  if (lower == "f3") return VK_F3;
  if (lower == "f4") return VK_F4;
  if (lower == "f5") return VK_F5;
  if (lower == "f6") return VK_F6;
  if (lower == "f7") return VK_F7;
  if (lower == "f8") return VK_F8;
  if (lower == "f9") return VK_F9;
  if (lower == "f10") return VK_F10;
  if (lower == "f11") return VK_F11;
  if (lower == "f12") return VK_F12;
  if (lower == "mediaplaypause") return VK_MEDIA_PLAY_PAUSE;
  if (lower == "medianext") return VK_MEDIA_NEXT_TRACK;
  if (lower == "mediaprevious") return VK_MEDIA_PREV_TRACK;
  return 0;
}

bool GetJpegEncoderClsid(CLSID* out_clsid) {
  UINT num = 0;
  UINT size = 0;
  Gdiplus::GetImageEncodersSize(&num, &size);
  if (size == 0) return false;
  std::vector<uint8_t> buf(size);
  auto* encoders = reinterpret_cast<Gdiplus::ImageCodecInfo*>(buf.data());
  if (Gdiplus::GetImageEncoders(num, size, encoders) != Gdiplus::Ok) {
    return false;
  }
  for (UINT i = 0; i < num; ++i) {
    if (encoders[i].MimeType &&
        std::wcscmp(encoders[i].MimeType, L"image/jpeg") == 0) {
      *out_clsid = encoders[i].Clsid;
      return true;
    }
  }
  return false;
}

IAudioEndpointVolume* AcquireEndpointVolume() {
  IMMDeviceEnumerator* enumerator = nullptr;
  HRESULT hr = ::CoCreateInstance(
      __uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL,
      __uuidof(IMMDeviceEnumerator), reinterpret_cast<void**>(&enumerator));
  if (FAILED(hr) || !enumerator) return nullptr;

  IMMDevice* device = nullptr;
  hr = enumerator->GetDefaultAudioEndpoint(eRender, eMultimedia, &device);
  enumerator->Release();
  if (FAILED(hr) || !device) return nullptr;

  IAudioEndpointVolume* epVol = nullptr;
  hr = device->Activate(__uuidof(IAudioEndpointVolume), CLSCTX_ALL, nullptr,
                        reinterpret_cast<void**>(&epVol));
  device->Release();
  if (FAILED(hr)) return nullptr;
  return epVol;
}

// DnsServiceRegister / DnsServiceDeRegister 动态函数指针签名 (win10 19H1+)
#if !defined(DNS_SERVICE_REGISTER_REQUEST)
// 如果旧 SDK 未提供结构体定义，安全兼容仅通过动态指针判断
#endif

}  // namespace

DesktopNativePlugin::DesktopNativePlugin() {
  Gdiplus::GdiplusStartupInput gdip_in;
  Gdiplus::GdiplusStartup(&gdiplus_token_, &gdip_in, nullptr);
  dnsapi_module_ = ::LoadLibraryW(L"dnsapi.dll");
}

DesktopNativePlugin::~DesktopNativePlugin() {
  Unregister();
  if (dnsapi_module_) {
    ::FreeLibrary(dnsapi_module_);
    dnsapi_module_ = nullptr;
  }
  if (gdiplus_token_ != 0) {
    Gdiplus::GdiplusShutdown(gdiplus_token_);
    gdiplus_token_ = 0;
  }
}

void DesktopNativePlugin::Register(flutter::FlutterViewController* controller,
                                   HWND hwnd) {
  hwnd_ = hwnd;
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      controller->engine()->messenger(),
      "com.never88gone.thlbrowserios/desktop_native",
      &flutter::StandardMethodCodec::GetInstance());

  channel_->SetMethodCallHandler(
      [this](const auto& call, auto result) {
        HandleMethodCall(call, std::move(result));
      });

  SetupTrayIcon(hwnd);
}

void DesktopNativePlugin::Unregister() {
  RemoveTrayIcon();
  if (channel_) {
    channel_->SetMethodCallHandler(nullptr);
    channel_.reset();
  }
}

void DesktopNativePlugin::SetupTrayIcon(HWND hwnd) {
  if (tray_added_ || !hwnd) return;
  NOTIFYICONDATAW nid{};
  nid.cbSize = sizeof(NOTIFYICONDATAW);
  nid.hWnd = hwnd;
  nid.uID = kTrayIconId;
  nid.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP;
  nid.uCallbackMessage = kWmTrayIcon;
  nid.hIcon = ::LoadIconW(::GetModuleHandleW(nullptr), MAKEINTRESOURCEW(IDI_APP_ICON));
  ::wcsncpy_s(nid.szTip, L"糖葫芦遥控器", _TRUNCATE);
  if (::Shell_NotifyIconW(NIM_ADD, &nid)) {
    tray_added_ = true;
  }
}

void DesktopNativePlugin::RemoveTrayIcon() {
  if (!tray_added_ || !hwnd_) return;
  NOTIFYICONDATAW nid{};
  nid.cbSize = sizeof(NOTIFYICONDATAW);
  nid.hWnd = hwnd_;
  nid.uID = kTrayIconId;
  ::Shell_NotifyIconW(NIM_DELETE, &nid);
  tray_added_ = false;
}

void DesktopNativePlugin::ShowTrayContextMenu(HWND hwnd) {
  POINT pt{};
  ::GetCursorPos(&pt);
  HMENU menu = ::CreatePopupMenu();
  if (!menu) return;

  std::wstring status_text = L"状态: 局域网待命中";
  if (privacy_paused_tray_) {
    status_text = L"状态: 隐私暂停中";
  } else if (monitoring_tray_) {
    status_text = L"状态: 屏幕监控中 (" + std::to_wstring(connected_count_tray_) + L")";
  } else if (connected_count_tray_ > 0) {
    status_text = L"状态: 已连接 " + std::to_wstring(connected_count_tray_) + L" 台设备";
  }

  ::AppendMenuW(menu, MF_STRING | MF_GRAYED, 0, status_text.c_str());
  ::AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  ::AppendMenuW(menu, MF_STRING, kMenuShowWindow, L"显示主控制面板");
  ::AppendMenuW(menu, MF_STRING, kMenuTogglePrivacy,
                privacy_paused_tray_ ? L"恢复远程控制" : L"开启隐私暂停");
  ::AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  ::AppendMenuW(menu, MF_STRING, kMenuQuit, L"退出糖葫芦遥控器");

  ::SetForegroundWindow(hwnd);
  ::TrackPopupMenu(menu, TPM_BOTTOMALIGN | TPM_LEFTALIGN, pt.x, pt.y, 0, hwnd,
                   nullptr);
  ::DestroyMenu(menu);
}

std::optional<LRESULT> DesktopNativePlugin::HandleWindowMessage(
    HWND hwnd, UINT message, WPARAM wparam, LPARAM lparam) {
  if (message == WM_CLOSE && !is_quitting_) {
    HideToTray();
    return 0;
  }
  if (message == kWmTrayIcon) {
    if (lparam == WM_LBUTTONDBLCLK || lparam == WM_LBUTTONUP) {
      ShowMainWindow();
      return 0;
    }
    if (lparam == WM_RBUTTONUP || lparam == WM_CONTEXTMENU) {
      ShowTrayContextMenu(hwnd);
      return 0;
    }
  }
  if (message == WM_COMMAND) {
    UINT cmd = LOWORD(wparam);
    if (cmd == kMenuShowWindow) {
      ShowMainWindow();
      return 0;
    }
    if (cmd == kMenuTogglePrivacy && channel_) {
      flutter::EncodableMap args;
      args[flutter::EncodableValue("action")] =
          flutter::EncodableValue("toggle_privacy");
      channel_->InvokeMethod("onTrayAction",
                             std::make_unique<flutter::EncodableValue>(args));
      return 0;
    }
    if (cmd == kMenuQuit) {
      is_quitting_ = true;
      RemoveTrayIcon();
      if (channel_) {
        flutter::EncodableMap args;
        args[flutter::EncodableValue("action")] =
            flutter::EncodableValue("quit");
        channel_->InvokeMethod("onTrayAction",
                               std::make_unique<flutter::EncodableValue>(args));
      }
      ::PostQuitMessage(0);
      return 0;
    }
  }
  return std::nullopt;
}

void DesktopNativePlugin::ShowMainWindow() {
  if (!hwnd_) return;
  ::ShowWindow(hwnd_, SW_RESTORE);
  ::ShowWindow(hwnd_, SW_SHOW);
  ::SetForegroundWindow(hwnd_);
}

void DesktopNativePlugin::HideToTray() {
  if (!hwnd_) return;
  ::ShowWindow(hwnd_, SW_HIDE);
}

void DesktopNativePlugin::HandleMethodCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const auto* args = GetArgMap(call);
  const std::string& method = call.method_name();

  if (method == "getPlatformInfo") {
    wchar_t host_buf[256]{};
    DWORD host_len = 256;
    std::string host_name = "Windows-PC";
    if (::GetComputerNameExW(ComputerNameDnsHostname, host_buf, &host_len)) {
      host_name = WideToUtf8(std::wstring(host_buf, host_len));
    }
    SYSTEM_INFO si{};
    ::GetNativeSystemInfo(&si);
    std::string arch = (si.wProcessorArchitecture == PROCESSOR_ARCHITECTURE_ARM64)
                           ? "arm64"
                           : "x64";
    flutter::EncodableMap out;
    out[flutter::EncodableValue("os")] = flutter::EncodableValue("windows");
    out[flutter::EncodableValue("arch")] = flutter::EncodableValue(arch);
    out[flutter::EncodableValue("hostName")] = flutter::EncodableValue(host_name);
    result->Success(flutter::EncodableValue(out));
    return;
  }

  if (method == "checkPermissions") {
    flutter::EncodableMap out;
    out[flutter::EncodableValue("accessibility")] = flutter::EncodableValue(true);
    out[flutter::EncodableValue("screenRecording")] = flutter::EncodableValue(true);
    out[flutter::EncodableValue("firewallAllowed")] = flutter::EncodableValue(true);
    result->Success(flutter::EncodableValue(out));
    return;
  }

  if (method == "requestAccessibilityPermission" ||
      method == "requestScreenRecordingPermission") {
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "openFirewallSettings") {
    ::ShellExecuteW(nullptr, L"open", L"firewall.cpl", nullptr, nullptr, SW_SHOW);
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "setAutoLaunch") {
    bool enabled = GetBoolArg(args, "enabled", false);
    HKEY hKey = nullptr;
    bool ok = false;
    if (::RegOpenKeyExW(
            HKEY_CURRENT_USER,
            L"Software\\Microsoft\\Windows\\CurrentVersion\\Run", 0,
            KEY_SET_VALUE, &hKey) == ERROR_SUCCESS) {
      const wchar_t* val_name = L"TanghuluSmartRemote";
      if (enabled) {
        wchar_t exe_path[MAX_PATH]{};
        DWORD len = ::GetModuleFileNameW(nullptr, exe_path, MAX_PATH);
        if (len > 0) {
          std::wstring quoted = std::wstring(L"\"") + exe_path + L"\"";
          ok = ::RegSetValueExW(
                   hKey, val_name, 0, REG_SZ,
                   reinterpret_cast<const BYTE*>(quoted.c_str()),
                   static_cast<DWORD>((quoted.size() + 1) * sizeof(wchar_t))) ==
               ERROR_SUCCESS;
        }
      } else {
        LSTATUS st = ::RegDeleteValueW(hKey, val_name);
        ok = (st == ERROR_SUCCESS || st == ERROR_FILE_NOT_FOUND);
      }
      ::RegCloseKey(hKey);
    }
    result->Success(flutter::EncodableValue(ok));
    return;
  }

  if (method == "startBonjour") {
    // 使用 Windows 原生 DnsServiceRegister 注册 _hsbdesktop._tcp.local
    std::string name = GetStringArg(args, "name", "Windows-PC");
    int port = GetIntArg(args, "port", 56890);

    // 动态读取 TXT 字段
    std::vector<std::wstring> txt_keys;
    std::vector<std::wstring> txt_vals;
    if (args) {
      auto it = args->find(flutter::EncodableValue("txt"));
      if (it != args->end()) {
        if (const auto* txt_map = std::get_if<flutter::EncodableMap>(&it->second)) {
          for (const auto& kv : *txt_map) {
            const auto* k = std::get_if<std::string>(&kv.first);
            const auto* v = std::get_if<std::string>(&kv.second);
            if (k && v) {
              txt_keys.push_back(Utf8ToWide(*k));
              txt_vals.push_back(Utf8ToWide(*v));
            }
          }
        }
      }
    }

    if (dnsapi_module_) {
      using FnRegister = DWORD(WINAPI*)(PDNS_SERVICE_REGISTER_REQUEST,
                                        PDNS_SERVICE_CANCEL);
      auto fn_reg = reinterpret_cast<FnRegister>(
          ::GetProcAddress(dnsapi_module_, "DnsServiceRegister"));
      if (fn_reg) {
        wchar_t host_buf[256]{};
        DWORD host_len = 256;
        ::GetComputerNameExW(ComputerNameDnsHostname, host_buf, &host_len);
        std::wstring clean_host = std::wstring(host_buf) + L".local";

        mdns_instance_name_ =
            Utf8ToWide(name) + L"._hsbdesktop._tcp.local";
        mdns_host_target_ = clean_host;
        mdns_port_ = port;

        std::vector<PWSTR> k_ptrs;
        std::vector<PWSTR> v_ptrs;
        for (size_t i = 0; i < txt_keys.size(); ++i) {
          k_ptrs.push_back(const_cast<PWSTR>(txt_keys[i].c_str()));
          v_ptrs.push_back(const_cast<PWSTR>(txt_vals[i].c_str()));
        }

        DNS_SERVICE_INSTANCE inst{};
        inst.pszInstanceName = const_cast<PWSTR>(mdns_instance_name_.c_str());
        inst.pszHostName = const_cast<PWSTR>(mdns_host_target_.c_str());
        inst.wPort = static_cast<WORD>(port);
        inst.dwPropertyCount = static_cast<DWORD>(k_ptrs.size());
        inst.keys = k_ptrs.empty() ? nullptr : k_ptrs.data();
        inst.values = v_ptrs.empty() ? nullptr : v_ptrs.data();

        DNS_SERVICE_REGISTER_REQUEST req{};
        req.Version = DNS_QUERY_REQUEST_VERSION1;
        req.pServiceInstance = &inst;
        req.unicastEnabled = FALSE;
        req.pRegisterCompletionCallback = [](DWORD, PVOID, PDNS_SERVICE_INSTANCE pInst) {
          if (pInst) {
            ::DnsServiceFreeInstance(pInst);
          }
        };

        auto* cancel = new DNS_SERVICE_CANCEL{};
        if (fn_reg(&req, cancel) == DNS_REQUEST_PENDING) {
          mdns_cancel_token_ = cancel;
        } else {
          delete cancel;
        }
      }
    }
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "stopBonjour") {
    if (dnsapi_module_ && mdns_cancel_token_) {
      auto* cancel = reinterpret_cast<PDNS_SERVICE_CANCEL>(mdns_cancel_token_);
      using FnCancel = DWORD(WINAPI*)(PDNS_SERVICE_CANCEL);
      auto fn_cancel = reinterpret_cast<FnCancel>(
          ::GetProcAddress(dnsapi_module_, "DnsServiceRegisterCancel"));
      if (fn_cancel) {
        fn_cancel(cancel);
      }
      delete cancel;
      mdns_cancel_token_ = nullptr;
    }
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "moveCursor") {
    double dx = GetDoubleArg(args, "dx", 0.0);
    double dy = GetDoubleArg(args, "dy", 0.0);
    POINT pt{};
    if (::GetCursorPos(&pt)) {
      int nx = pt.x + static_cast<int>(std::lround(dx));
      int ny = pt.y + static_cast<int>(std::lround(dy));
      ::SetCursorPos(nx, ny);
    }
    result->Success(flutter::EncodableValue());
    return;
  }

  if (method == "mouseClick") {
    std::string btn = GetStringArg(args, "button", "left");
    int count = std::clamp(GetIntArg(args, "count", 1), 1, 2);
    DWORD down_flag = MOUSEEVENTF_LEFTDOWN;
    DWORD up_flag = MOUSEEVENTF_LEFTUP;
    if (btn == "right") {
      down_flag = MOUSEEVENTF_RIGHTDOWN;
      up_flag = MOUSEEVENTF_RIGHTUP;
    } else if (btn == "middle") {
      down_flag = MOUSEEVENTF_MIDDLEDOWN;
      up_flag = MOUSEEVENTF_MIDDLEUP;
    }
    for (int i = 0; i < count; ++i) {
      INPUT inputs[2]{};
      inputs[0].type = INPUT_MOUSE;
      inputs[0].mi.dwFlags = down_flag;
      inputs[1].type = INPUT_MOUSE;
      inputs[1].mi.dwFlags = up_flag;
      ::SendInput(2, inputs, sizeof(INPUT));
    }
    result->Success(flutter::EncodableValue());
    return;
  }

  if (method == "mouseDrag") {
    std::string state = GetStringArg(args, "state", "changed");
    double dx = GetDoubleArg(args, "dx", 0.0);
    double dy = GetDoubleArg(args, "dy", 0.0);
    INPUT in{};
    in.type = INPUT_MOUSE;
    if (state == "began") {
      in.mi.dwFlags = MOUSEEVENTF_LEFTDOWN;
      ::SendInput(1, &in, sizeof(INPUT));
    } else if (state == "changed") {
      POINT pt{};
      if (::GetCursorPos(&pt)) {
        ::SetCursorPos(pt.x + static_cast<int>(std::lround(dx)),
                       pt.y + static_cast<int>(std::lround(dy)));
      }
    } else {
      in.mi.dwFlags = MOUSEEVENTF_LEFTUP;
      ::SendInput(1, &in, sizeof(INPUT));
    }
    result->Success(flutter::EncodableValue());
    return;
  }

  if (method == "mouseScroll") {
    double dx = GetDoubleArg(args, "dx", 0.0);
    double dy = GetDoubleArg(args, "dy", 0.0);
    if (std::abs(dy) >= 0.5) {
      INPUT in{};
      in.type = INPUT_MOUSE;
      in.mi.dwFlags = MOUSEEVENTF_WHEEL;
      in.mi.mouseData = static_cast<DWORD>(static_cast<int>(std::lround(dy * 12.0)));
      ::SendInput(1, &in, sizeof(INPUT));
    }
    if (std::abs(dx) >= 0.5) {
      INPUT in{};
      in.type = INPUT_MOUSE;
      in.mi.dwFlags = MOUSEEVENTF_HWHEEL;
      in.mi.mouseData = static_cast<DWORD>(static_cast<int>(std::lround(-dx * 12.0)));
      ::SendInput(1, &in, sizeof(INPUT));
    }
    result->Success(flutter::EncodableValue());
    return;
  }

  if (method == "mouseZoom") {
    double scale = GetDoubleArg(args, "scale", 1.0);
    if (std::abs(scale - 1.0) >= 0.02) {
      INPUT inputs[3]{};
      inputs[0].type = INPUT_KEYBOARD;
      inputs[0].ki.wVk = VK_CONTROL;
      inputs[1].type = INPUT_MOUSE;
      inputs[1].mi.dwFlags = MOUSEEVENTF_WHEEL;
      inputs[1].mi.mouseData = static_cast<DWORD>(scale > 1.0 ? WHEEL_DELTA : -WHEEL_DELTA);
      inputs[2].type = INPUT_KEYBOARD;
      inputs[2].ki.wVk = VK_CONTROL;
      inputs[2].ki.dwFlags = KEYEVENTF_KEYUP;
      ::SendInput(3, inputs, sizeof(INPUT));
    }
    result->Success(flutter::EncodableValue());
    return;
  }

  if (method == "inputText") {
    std::wstring wtext = Utf8ToWide(GetStringArg(args, "text", ""));
    if (!wtext.empty()) {
      std::vector<INPUT> inputs;
      inputs.reserve(wtext.size() * 2);
      for (wchar_t ch : wtext) {
        INPUT down{};
        down.type = INPUT_KEYBOARD;
        down.ki.wScan = static_cast<WORD>(ch);
        down.ki.dwFlags = KEYEVENTF_UNICODE;
        INPUT up = down;
        up.ki.dwFlags = KEYEVENTF_UNICODE | KEYEVENTF_KEYUP;
        inputs.push_back(down);
        inputs.push_back(up);
      }
      ::SendInput(static_cast<UINT>(inputs.size()), inputs.data(), sizeof(INPUT));
    }
    result->Success(flutter::EncodableValue());
    return;
  }

  if (method == "sendKey") {
    std::string key = GetStringArg(args, "key", "");
    std::transform(key.begin(), key.end(), key.begin(),
                   [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
    WORD vk = MapVirtualKeyWin(key);
    if (vk != 0) {
      std::vector<WORD> mods;
      if (args) {
        auto it = args->find(flutter::EncodableValue("modifiers"));
        if (it != args->end()) {
          if (const auto* list = std::get_if<flutter::EncodableList>(&it->second)) {
            for (const auto& m : *list) {
              if (const auto* s = std::get_if<std::string>(&m)) {
                std::string ml = *s;
                std::transform(ml.begin(), ml.end(), ml.begin(),
                               [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
                if (ml == "ctrl" || ml == "control" || ml == "cmd" || ml == "command") {
                  mods.push_back(VK_CONTROL);
                } else if (ml == "alt" || ml == "option") {
                  mods.push_back(VK_MENU);
                } else if (ml == "shift") {
                  mods.push_back(VK_SHIFT);
                } else if (ml == "win" || ml == "meta") {
                  mods.push_back(VK_LWIN);
                }
              }
            }
          }
        }
      }

      std::vector<INPUT> seq;
      for (WORD m : mods) {
        INPUT in{};
        in.type = INPUT_KEYBOARD;
        in.ki.wVk = m;
        seq.push_back(in);
      }
      {
        INPUT in{};
        in.type = INPUT_KEYBOARD;
        in.ki.wVk = vk;
        seq.push_back(in);
      }
      {
        INPUT in{};
        in.type = INPUT_KEYBOARD;
        in.ki.wVk = vk;
        in.ki.dwFlags = KEYEVENTF_KEYUP;
        seq.push_back(in);
      }
      for (auto it = mods.rbegin(); it != mods.rend(); ++it) {
        INPUT in{};
        in.type = INPUT_KEYBOARD;
        in.ki.wVk = *it;
        in.ki.dwFlags = KEYEVENTF_KEYUP;
        seq.push_back(in);
      }
      ::SendInput(static_cast<UINT>(seq.size()), seq.data(), sizeof(INPUT));
    }
    result->Success(flutter::EncodableValue());
    return;
  }

  if (method == "getTelemetry") {
    // 1. CPU
    double cpu_usage = 0.0;
    FILETIME ft_idle{}, ft_kernel{}, ft_user{};
    if (::GetSystemTimes(&ft_idle, &ft_kernel, &ft_user)) {
      auto to_u64 = [](const FILETIME& ft) -> ULONGLONG {
        ULARGE_INTEGER ui{};
        ui.LowPart = ft.dwLowDateTime;
        ui.HighPart = ft.dwHighDateTime;
        return ui.QuadPart;
      };
      ULONGLONG idle = to_u64(ft_idle);
      ULONGLONG kernel = to_u64(ft_kernel);
      ULONGLONG user = to_u64(ft_user);
      if (has_prev_cpu_) {
        ULONGLONG di = idle - prev_idle_time_;
        ULONGLONG dk = kernel - prev_kernel_time_;
        ULONGLONG du = user - prev_user_time_;
        ULONGLONG total = dk + du;
        if (total > 0 && total >= di) {
          cpu_usage = (static_cast<double>(total - di) / static_cast<double>(total)) * 100.0;
        }
      }
      prev_idle_time_ = idle;
      prev_kernel_time_ = kernel;
      prev_user_time_ = user;
      has_prev_cpu_ = true;
    }

    // 2. Memory
    MEMORYSTATUSEX ms{};
    ms.dwLength = sizeof(ms);
    double mem_total = 0.0, mem_used = 0.0;
    if (::GlobalMemoryStatusEx(&ms)) {
      mem_total = static_cast<double>(ms.ullTotalPhys);
      mem_used = static_cast<double>(ms.ullTotalPhys - ms.ullAvailPhys);
    }

    // 3. Disk (C:\)
    ULARGE_INTEGER avail{}, total_bytes{}, free_bytes{};
    double disk_free = 0.0, disk_total = 0.0;
    if (::GetDiskFreeSpaceExW(L"C:\\", &avail, &total_bytes, &free_bytes)) {
      disk_free = static_cast<double>(avail.QuadPart);
      disk_total = static_cast<double>(total_bytes.QuadPart);
    }

    // 4. Network Speed
    double net_up = 0.0, net_down = 0.0;
    MIB_IF_TABLE2* if_table = nullptr;
    if (::GetIfTable2(&if_table) == NO_ERROR && if_table) {
      ULONGLONG total_in = 0, total_out = 0;
      for (ULONG i = 0; i < if_table->NumEntries; ++i) {
        const auto& row = if_table->Table[i];
        if (row.Type != IF_TYPE_SOFTWARE_LOOPBACK &&
            row.OperStatus == IfOperStatusUp) {
          total_in += row.InOctets;
          total_out += row.OutOctets;
        }
      }
      ::FreeMibTable(if_table);

      ULONGLONG now_ms = ::GetTickCount64();
      if (has_prev_net_ && now_ms > prev_net_tick_ms_) {
        double dt = static_cast<double>(now_ms - prev_net_tick_ms_) / 1000.0;
        if (dt >= 0.1) {
          if (total_out >= prev_net_out_) {
            net_up = static_cast<double>(total_out - prev_net_out_) / dt;
          }
          if (total_in >= prev_net_in_) {
            net_down = static_cast<double>(total_in - prev_net_in_) / dt;
          }
        }
      }
      prev_net_in_ = total_in;
      prev_net_out_ = total_out;
      prev_net_tick_ms_ = now_ms;
      has_prev_net_ = true;
    }

    // 5. Battery
    SYSTEM_POWER_STATUS sps{};
    int bat_pct = 100;
    bool charging = true;
    if (::GetSystemPowerStatus(&sps)) {
      if (sps.BatteryLifePercent <= 100) bat_pct = sps.BatteryLifePercent;
      charging = (sps.ACLineStatus == 1);
    }

    // 6. Audio
    double vol = 0.5;
    bool muted = false;
    if (IAudioEndpointVolume* ep = AcquireEndpointVolume()) {
      float fvol = 0.5f;
      BOOL bmute = FALSE;
      if (SUCCEEDED(ep->GetMasterVolumeLevelScalar(&fvol))) vol = fvol;
      if (SUCCEEDED(ep->GetMute(&bmute))) muted = (bmute != FALSE);
      ep->Release();
    }

    // 7. Foreground Window Title
    std::string active_app = "Windows 桌面";
    HWND fg = ::GetForegroundWindow();
    if (fg) {
      wchar_t title[256]{};
      int tlen = ::GetWindowTextW(fg, title, 256);
      if (tlen > 0) {
        active_app = WideToUtf8(std::wstring(title, static_cast<size_t>(tlen)));
      }
    }

    // 8. Displays
    auto monitors = EnumerateMonitors();
    flutter::EncodableList disp_list;
    for (const auto& m : monitors) {
      flutter::EncodableMap dm;
      dm[flutter::EncodableValue("id")] = flutter::EncodableValue(m.index);
      dm[flutter::EncodableValue("index")] = flutter::EncodableValue(m.index);
      dm[flutter::EncodableValue("name")] = flutter::EncodableValue(m.name);
      dm[flutter::EncodableValue("width")] =
          flutter::EncodableValue(static_cast<int>(m.rect.right - m.rect.left));
      dm[flutter::EncodableValue("height")] =
          flutter::EncodableValue(static_cast<int>(m.rect.bottom - m.rect.top));
      dm[flutter::EncodableValue("isMain")] = flutter::EncodableValue(m.is_primary);
      disp_list.push_back(flutter::EncodableValue(dm));
    }

    flutter::EncodableList quick_apps;
    const std::pair<const char*, const char*> defaults[] = {
        {"msedge", "Edge 浏览器"},
        {"chrome", "Chrome 浏览器"},
        {"explorer", "文件资源管理器"},
        {"notepad", "记事本"},
        {"cmd", "命令提示符"},
        {"taskmgr", "任务管理器"},
    };
    for (const auto& qa : defaults) {
      flutter::EncodableMap am;
      am[flutter::EncodableValue("id")] = flutter::EncodableValue(qa.first);
      am[flutter::EncodableValue("name")] = flutter::EncodableValue(qa.second);
      quick_apps.push_back(flutter::EncodableValue(am));
    }

    flutter::EncodableMap out;
    out[flutter::EncodableValue("cpuUsage")] = flutter::EncodableValue(cpu_usage);
    out[flutter::EncodableValue("memoryUsedBytes")] = flutter::EncodableValue(mem_used);
    out[flutter::EncodableValue("memoryTotalBytes")] = flutter::EncodableValue(mem_total);
    out[flutter::EncodableValue("diskFreeBytes")] = flutter::EncodableValue(disk_free);
    out[flutter::EncodableValue("diskTotalBytes")] = flutter::EncodableValue(disk_total);
    out[flutter::EncodableValue("netUpBps")] = flutter::EncodableValue(net_up);
    out[flutter::EncodableValue("netDownBps")] = flutter::EncodableValue(net_down);
    out[flutter::EncodableValue("batteryPercent")] = flutter::EncodableValue(bat_pct);
    out[flutter::EncodableValue("isCharging")] = flutter::EncodableValue(charging);
    out[flutter::EncodableValue("volume")] = flutter::EncodableValue(vol);
    out[flutter::EncodableValue("muted")] = flutter::EncodableValue(muted);
    out[flutter::EncodableValue("brightness")] = flutter::EncodableValue(0.8);
    out[flutter::EncodableValue("activeApp")] = flutter::EncodableValue(active_app);
    out[flutter::EncodableValue("uptimeSec")] =
        flutter::EncodableValue(static_cast<int64_t>(::GetTickCount64() / 1000));
    out[flutter::EncodableValue("displays")] = flutter::EncodableValue(disp_list);
    out[flutter::EncodableValue("quickApps")] = flutter::EncodableValue(quick_apps);
    result->Success(flutter::EncodableValue(out));
    return;
  }

  if (method == "setVolume") {
    double val = std::clamp(GetDoubleArg(args, "value", 0.5), 0.0, 1.0);
    bool ok = false;
    if (IAudioEndpointVolume* ep = AcquireEndpointVolume()) {
      ok = SUCCEEDED(ep->SetMasterVolumeLevelScalar(static_cast<float>(val), nullptr));
      ep->Release();
    }
    result->Success(flutter::EncodableValue(ok));
    return;
  }

  if (method == "setMute") {
    bool muted = GetBoolArg(args, "muted", false);
    bool ok = false;
    if (IAudioEndpointVolume* ep = AcquireEndpointVolume()) {
      ok = SUCCEEDED(ep->SetMute(muted ? TRUE : FALSE, nullptr));
      ep->Release();
    }
    result->Success(flutter::EncodableValue(ok));
    return;
  }

  if (method == "setBrightness") {
    int pct = std::clamp(static_cast<int>(std::lround(GetDoubleArg(args, "value", 0.8) * 100.0)), 5, 100);
    // 通过 PowerShell CIM 调整 WMI 笔记本内屏亮度
    std::wstring cmd =
        L"(Get-WmiObject -Namespace root/WMI -Class WmiMonitorBrightnessMethods).WmiSetBrightness(1," +
        std::to_wstring(pct) + L")";
    ::ShellExecuteW(nullptr, L"open", L"powershell.exe",
                    (L"-NoProfile -WindowStyle Hidden -Command \"" + cmd + L"\"").c_str(),
                    nullptr, SW_HIDE);
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "executePower") {
    std::string action = GetStringArg(args, "action", "");
    bool ok = false;
    if (action == "lock") {
      ok = ::LockWorkStation() != FALSE;
    } else if (action == "display_sleep") {
      ::SendMessageW(HWND_BROADCAST, WM_SYSCOMMAND, SC_MONITORPOWER, 2);
      ok = true;
    } else if (action == "sleep") {
      ok = ::SetSuspendState(FALSE, FALSE, FALSE) != FALSE;
    } else if (action == "reboot" || action == "shutdown") {
      HANDLE tok = nullptr;
      if (::OpenProcessToken(::GetCurrentProcess(),
                             TOKEN_ADJUST_PRIVILEGES | TOKEN_QUERY, &tok)) {
        TOKEN_PRIVILEGES tkp{};
        if (::LookupPrivilegeValueW(nullptr, SE_SHUTDOWN_NAME,
                                    &tkp.Privileges[0].Luid)) {
          tkp.PrivilegeCount = 1;
          tkp.Privileges[0].Attributes = SE_PRIVILEGE_ENABLED;
          ::AdjustTokenPrivileges(tok, FALSE, &tkp, 0, nullptr, nullptr);
        }
        ::CloseHandle(tok);
      }
      UINT flags = (action == "reboot" ? EWX_REBOOT : EWX_SHUTDOWN) | EWX_FORCEIFHUNG;
      ok = ::ExitWindowsEx(flags, SHTDN_REASON_MAJOR_APPLICATION) != FALSE;
    }
    result->Success(flutter::EncodableValue(ok));
    return;
  }

  if (method == "getClipboard") {
    std::string text;
    if (::OpenClipboard(hwnd_)) {
      HANDLE hData = ::GetClipboardData(CF_UNICODETEXT);
      if (hData) {
        const wchar_t* psz = static_cast<const wchar_t*>(::GlobalLock(hData));
        if (psz) {
          text = WideToUtf8(std::wstring(psz));
          ::GlobalUnlock(hData);
        }
      }
      ::CloseClipboard();
    }
    result->Success(flutter::EncodableValue(text));
    return;
  }

  if (method == "setClipboard") {
    std::wstring wtext = Utf8ToWide(GetStringArg(args, "text", ""));
    if (::OpenClipboard(hwnd_)) {
      ::EmptyClipboard();
      size_t bytes = (wtext.size() + 1) * sizeof(wchar_t);
      HGLOBAL hMem = ::GlobalAlloc(GMEM_MOVEABLE, bytes);
      if (hMem) {
        void* dst = ::GlobalLock(hMem);
        if (dst) {
          std::memcpy(dst, wtext.c_str(), bytes);
          ::GlobalUnlock(hMem);
          ::SetClipboardData(CF_UNICODETEXT, hMem);
        } else {
          ::GlobalFree(hMem);
        }
      }
      ::CloseClipboard();
    }
    result->Success(flutter::EncodableValue(true));
    return;
  }

  if (method == "launchApp") {
    std::wstring target = Utf8ToWide(GetStringArg(args, "identifier", ""));
    bool ok = false;
    if (!target.empty()) {
      HINSTANCE h = ::ShellExecuteW(nullptr, L"open", target.c_str(), nullptr,
                                    nullptr, SW_SHOWNORMAL);
      ok = reinterpret_cast<intptr_t>(h) > 32;
    }
    result->Success(flutter::EncodableValue(ok));
    return;
  }

  if (method == "captureScreenFrame") {
    int display_id = GetIntArg(args, "displayId", 0);
    int max_width = std::clamp(GetIntArg(args, "maxWidth", 1280), 320, 1920);
    ULONG quality = static_cast<ULONG>(std::clamp(GetIntArg(args, "quality", 65), 30, 90));

    auto monitors = EnumerateMonitors();
    if (monitors.empty()) {
      result->Success(flutter::EncodableValue());
      return;
    }
    const MonitorEntry* target = &monitors[0];
    for (const auto& m : monitors) {
      if (m.index == display_id) {
        target = &m;
        break;
      }
    }

    int src_w = target->rect.right - target->rect.left;
    int src_h = target->rect.bottom - target->rect.top;
    if (src_w <= 0 || src_h <= 0) {
      result->Success(flutter::EncodableValue());
      return;
    }

    int dst_w = std::min(src_w, max_width);
    int dst_h = std::max(180, static_cast<int>(std::lround(
                                  static_cast<double>(src_h) * dst_w / src_w)));

    HDC hdc_screen = ::GetDC(nullptr);
    HDC hdc_mem = ::CreateCompatibleDC(hdc_screen);
    HBITMAP hbmp = ::CreateCompatibleBitmap(hdc_screen, dst_w, dst_h);
    HGDIOBJ old_obj = ::SelectObject(hdc_mem, hbmp);
    ::SetStretchBltMode(hdc_mem, HALFTONE);
    ::StretchBlt(hdc_mem, 0, 0, dst_w, dst_h, hdc_screen, target->rect.left,
                 target->rect.top, src_w, src_h, SRCCOPY);

    std::vector<uint8_t> jpeg_bytes;
    CLSID jpg_clsid{};
    if (GetJpegEncoderClsid(&jpg_clsid)) {
      Gdiplus::Bitmap bmp(hbmp, nullptr);
      IStream* stream = nullptr;
      if (SUCCEEDED(::CreateStreamOnHGlobal(nullptr, TRUE, &stream)) && stream) {
        Gdiplus::EncoderParameters ep{};
        ep.Count = 1;
        ep.Parameter[0].Guid = Gdiplus::EncoderQuality;
        ep.Parameter[0].Type = Gdiplus::EncoderParameterValueTypeLong;
        ep.Parameter[0].NumberOfValues = 1;
        ep.Parameter[0].Value = &quality;
        if (bmp.Save(stream, &jpg_clsid, &ep) == Gdiplus::Ok) {
          STATSTG stat{};
          if (SUCCEEDED(stream->Stat(&stat, STATFLAG_NONAME))) {
            ULONG sz = static_cast<ULONG>(stat.cbSize.QuadPart);
            jpeg_bytes.resize(sz);
            LARGE_INTEGER zero{};
            stream->Seek(zero, STREAM_SEEK_SET, nullptr);
            ULONG read_bytes = 0;
            stream->Read(jpeg_bytes.data(), sz, &read_bytes);
            jpeg_bytes.resize(read_bytes);
          }
        }
        stream->Release();
      }
    }

    ::SelectObject(hdc_mem, old_obj);
    ::DeleteObject(hbmp);
    ::DeleteDC(hdc_mem);
    ::ReleaseDC(nullptr, hdc_screen);

    if (jpeg_bytes.empty()) {
      result->Success(flutter::EncodableValue());
      return;
    }

    flutter::EncodableMap out;
    out[flutter::EncodableValue("displayId")] = flutter::EncodableValue(target->index);
    out[flutter::EncodableValue("width")] = flutter::EncodableValue(dst_w);
    out[flutter::EncodableValue("height")] = flutter::EncodableValue(dst_h);
    out[flutter::EncodableValue("jpeg")] = flutter::EncodableValue(jpeg_bytes);
    result->Success(flutter::EncodableValue(out));
    return;
  }

  if (method == "tapScreenRatio") {
    int display_id = GetIntArg(args, "displayId", 0);
    double xr = std::clamp(GetDoubleArg(args, "xRatio", 0.5), 0.0, 1.0);
    double yr = std::clamp(GetDoubleArg(args, "yRatio", 0.5), 0.0, 1.0);
    std::string btn = GetStringArg(args, "button", "left");
    int count = std::clamp(GetIntArg(args, "count", 1), 1, 2);

    auto monitors = EnumerateMonitors();
    if (!monitors.empty()) {
      const MonitorEntry* target = &monitors[0];
      for (const auto& m : monitors) {
        if (m.index == display_id) {
          target = &m;
          break;
        }
      }
      int x = target->rect.left +
              static_cast<int>(std::lround((target->rect.right - target->rect.left) * xr));
      int y = target->rect.top +
              static_cast<int>(std::lround((target->rect.bottom - target->rect.top) * yr));
      ::SetCursorPos(x, y);
      DWORD down_flag = (btn == "right") ? MOUSEEVENTF_RIGHTDOWN : MOUSEEVENTF_LEFTDOWN;
      DWORD up_flag = (btn == "right") ? MOUSEEVENTF_RIGHTUP : MOUSEEVENTF_LEFTUP;
      for (int i = 0; i < count; ++i) {
        INPUT inputs[2]{};
        inputs[0].type = INPUT_MOUSE;
        inputs[0].mi.dwFlags = down_flag;
        inputs[1].type = INPUT_MOUSE;
        inputs[1].mi.dwFlags = up_flag;
        ::SendInput(2, inputs, sizeof(INPUT));
      }
    }
    result->Success(flutter::EncodableValue());
    return;
  }

  if (method == "updateTrayStatus") {
    connected_count_tray_ = GetIntArg(args, "connectedCount", 0);
    monitoring_tray_ = GetBoolArg(args, "monitoring", false);
    privacy_paused_tray_ = GetBoolArg(args, "privacyPaused", false);
    result->Success(flutter::EncodableValue());
    return;
  }

  if (method == "showMainWindow") {
    ShowMainWindow();
    result->Success(flutter::EncodableValue());
    return;
  }

  if (method == "hideToTray") {
    HideToTray();
    result->Success(flutter::EncodableValue());
    return;
  }

  result->NotImplemented();
}
