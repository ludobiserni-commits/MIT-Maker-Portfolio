#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>
#include <string>

#include "flutter_window.h"
#include "utils.h"

namespace {
void SetRegistryString(HKEY key, const wchar_t* name,
                       const std::wstring& value) {
  ::RegSetValueExW(key, name, 0, REG_SZ,
                   reinterpret_cast<const BYTE*>(value.c_str()),
                   static_cast<DWORD>((value.size() + 1) * sizeof(wchar_t)));
}

void RegisterBnoteOpenWith() {
  wchar_t executable[MAX_PATH] = {};
  const DWORD length = ::GetModuleFileNameW(nullptr, executable, MAX_PATH);
  if (length == 0 || length >= MAX_PATH) return;
  const std::wstring exePath(executable, length);
  const std::wstring command = L"\"" + exePath + L"\" \"%1\"";

  HKEY key = nullptr;
  if (::RegCreateKeyExW(HKEY_CURRENT_USER,
                        L"Software\\Classes\\Applications\\bubblenotes.exe\\shell\\open\\command",
                        0, nullptr, 0, KEY_SET_VALUE, nullptr, &key,
                        nullptr) == ERROR_SUCCESS) {
    SetRegistryString(key, nullptr, command);
    ::RegCloseKey(key);
  }
  if (::RegCreateKeyExW(HKEY_CURRENT_USER,
                        L"Software\\Classes\\Applications\\bubblenotes.exe",
                        0, nullptr, 0, KEY_SET_VALUE, nullptr, &key,
                        nullptr) == ERROR_SUCCESS) {
    SetRegistryString(key, L"FriendlyAppName", L"Bubble Notes");
    ::RegCloseKey(key);
  }
  if (::RegCreateKeyExW(HKEY_CURRENT_USER,
                        L"Software\\Classes\\.bnote\\OpenWithProgids",
                        0, nullptr, 0, KEY_SET_VALUE, nullptr, &key,
                        nullptr) == ERROR_SUCCESS) {
    ::RegSetValueExW(key, L"BubbleNotes.Document", 0, REG_NONE, nullptr, 0);
    ::RegCloseKey(key);
  }
  if (::RegCreateKeyExW(HKEY_CURRENT_USER,
                        L"Software\\Classes\\BubbleNotes.Document\\shell\\open\\command",
                        0, nullptr, 0, KEY_SET_VALUE, nullptr, &key,
                        nullptr) == ERROR_SUCCESS) {
    SetRegistryString(key, nullptr, command);
    ::RegCloseKey(key);
  }
  if (::RegCreateKeyExW(HKEY_CURRENT_USER,
                        L"Software\\Classes\\BubbleNotes.Document",
                        0, nullptr, 0, KEY_SET_VALUE, nullptr, &key,
                        nullptr) == ERROR_SUCCESS) {
    SetRegistryString(key, nullptr, L"Bubble Notes document");
    ::RegCloseKey(key);
  }
}
}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
  RegisterBnoteOpenWith();

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(L"Bubble Notes", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
