#!/usr/bin/env python3
"""ExodusOS görev çubuğu + Başlat menüsü tasarımı (Windhawk Taskbar/Start Menu Styler).

Çıktı: payload/windhawk/exodus-windhawk.reg (UTF-16, reg import ile uygulanır).
Mod DLL adları golden/ klasöründen (sanal makinede derlenen modlar) okunur.
Renkler branding/tokens.json paletinden: Void #0E0C16, Violet #8A02F9, Indigo #4D00DD, Magenta #C828FF.
"""
from pathlib import Path

HERE = Path(__file__).resolve().parent
START_IMG = r"C:\Windows\Web\ExodusOS\start@2x.png"

START_BTN = "Taskbar.ExperienceToggleButton#LaunchListButton[AutomationProperties.AutomationId=StartButton] > Taskbar.TaskListButtonPanel"

TASKBAR = [
    # Zemin: koyu akrilik
    ("Taskbar.TaskbarFrame > Grid#RootGrid > Taskbar.TaskbarBackground > Grid > Rectangle#BackgroundFill",
     ['Fill:=<AcrylicBrush TintColor="#0E0C16" TintOpacity="0.82" TintLuminosityOpacity="0.92" FallbackColor="#0E0C16" />']),
    # Üst kenar: ortası parlayan mor çizgi
    ("Taskbar.TaskbarFrame > Grid#RootGrid > Taskbar.TaskbarBackground > Grid > Rectangle#BackgroundStroke",
     ['Fill:=<LinearGradientBrush StartPoint="0,0" EndPoint="1,0"><GradientStop Color="#004D00DD" Offset="0" />'
      '<GradientStop Color="#E08A02F9" Offset="0.5" /><GradientStop Color="#004D00DD" Offset="1" /></LinearGradientBrush>']),
    # Başlat düğmesi: ExodusOS X logosu
    (f"{START_BTN} > Grid > Border#BackgroundElement, {START_BTN} > Border#BackgroundElement",
     [f'Background:=<ImageBrush Stretch="Uniform" ImageSource="{START_IMG}" />', "Margin=2"]),
    # Windows logosunu gizle
    (f"{START_BTN} > Grid > Microsoft.UI.Xaml.Controls.AnimatedVisualPlayer#Icon, "
     f"{START_BTN} > Microsoft.UI.Xaml.Controls.AnimatedVisualPlayer#Icon",
     ["Visibility=Collapsed"]),
    # Uygulama düğmeleri: mor üzerine gelme / etkin
    ("Taskbar.TaskListButton > Taskbar.TaskListButtonPanel@CommonStates > Border#BackgroundElement",
     ["CornerRadius=6", "Background@InactivePointerOver=#2A1F44", "Background@InactivePressed=#22183A",
      "Background@ActiveNormal=#2E1D52", "Background@ActivePointerOver=#3A2468", "Background@ActivePressed=#2A1A4A"]),
    # Açık uygulama göstergesi
    ("Rectangle#RunningIndicator", ["Fill=#C828FF"]),
    # Sağ tık menüleri ve ipuçları
    ("MenuFlyoutPresenter > Border",
     ["Background=#16131F", "BorderBrush=#3C3850", "BorderThickness=1", "CornerRadius=8"]),
    ("ToolTip > ContentPresenter#LayoutRoot",
     ["Background=#16131F", "BorderBrush=#3C3850", "BorderThickness=1", "CornerRadius=6"]),
]

START_MENU = [
    ("Border#AcrylicBorder",
     ['Background:=<AcrylicBrush TintColor="#0E0C16" TintOpacity="0.88" TintLuminosityOpacity="0.95" FallbackColor="#0E0C16" />',
      "CornerRadius=14", "BorderBrush=#3C3850", "BorderThickness=1"]),
    ("Border#AcrylicOverlay", ["Visibility=Collapsed"]),
    ("Border#StartDropShadow", ["CornerRadius=14"]),
    ("Border#RootGridDropShadow", ["CornerRadius=14"]),
    ("Border#DropShadow", ["CornerRadius=14"]),
    # "Önerilenler" bölümü yok
    ("Grid#TopLevelSuggestionsRoot", ["Visibility=Collapsed"]),
    ("TextBlock#TopLevelSuggestionsListHeaderText", ["Visibility=Collapsed"]),
    # Her zaman koyu
    ("Grid", ["RequestedTheme=2"]),
]


def reg_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def settings_block(key, styles, extra):
    lines = [f"[{key}\\Settings]"]
    for k, v in extra.items():
        lines.append(f"{reg_str(k)}={v}")
    for i, (target, st) in enumerate(styles):
        lines.append(f"{reg_str(f'controlStyles[{i}].target')}={reg_str(target)}")
        for j, s in enumerate(st):
            lines.append(f"{reg_str(f'controlStyles[{i}].styles[{j}]')}={reg_str(s)}")
    return lines


def find_dll(prefix):
    dlls = sorted((HERE / "golden" / "Engine" / "Mods" / "64").glob(f"{prefix}_*.dll"))
    if not dlls:
        raise SystemExit(f"golden/Engine/Mods/64/{prefix}_*.dll yok")
    return dlls[-1].name


def mod_block(mod, include, styles, extra):
    key = rf"HKEY_LOCAL_MACHINE\SOFTWARE\Windhawk\Engine\Mods\{mod}"
    dll = find_dll(mod)
    version = dll.split("_")[1]
    out = [f"[-{key}\\Settings]", f"[{key}]",
           f'"LibraryFileName"={reg_str(dll)}', '"Disabled"=dword:00000000',
           f'"Include"={reg_str(include)}', '"Exclude"=""', '"Architecture"="x86-64"',
           f'"Version"={reg_str(version)}', '"SettingsChangeTime"=dword:6b200000']
    out += settings_block(key, styles, extra)
    out += [rf"[HKEY_LOCAL_MACHINE\SOFTWARE\Windhawk\Engine\ModsWritable\{mod}\LocalStorage]"]
    return out


if __name__ == "__main__":
    lines = ["Windows Registry Editor Version 5.00", "",
             r"[HKEY_LOCAL_MACHINE\SOFTWARE\Windhawk\Engine]", '"Warning"="Don\'t delete this key, even if it\'s empty"',
             r"[HKEY_LOCAL_MACHINE\SOFTWARE\Windhawk\Engine\ModsWritable]", '"Warning"="Don\'t delete this key, even if it\'s empty"', ""]
    lines += mod_block("windows-11-taskbar-styler", "explorer.exe", TASKBAR,
                       {"theme": '""', "clickThroughTaskbar": "dword:00000000", "xamlDiagnosticsHandling": '"block"'})
    lines.append("")
    lines += mod_block("windows-11-start-menu-styler", "StartMenuExperienceHost.exe|SearchHost.exe|SearchApp.exe", START_MENU,
                       {"theme": '""', "disableNewStartMenuLayout": '""'})
    out = HERE / "exodus-windhawk.reg"
    out.write_bytes(b"\xff\xfe" + ("\r\n".join(lines) + "\r\n").encode("utf-16-le"))
    print(out)
