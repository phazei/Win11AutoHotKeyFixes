; Shared setup for all the scripts, plus the tray menu.
;
; Each script lists its actions with Features.Add(). That one list sets up the hotkeys and builds the tray
; menu, which shows every action with its shortcut (and runs it when clicked), so they never get out of sync.
; Run Win11AutoHotKeyFixes.ahk to get everything under one tray icon, or run a single script on its own.

;#SETUP START
#Requires AutoHotkey v2.0
#SingleInstance force
#WinActivateForce
ListLines 0
KeyHistory 0
SendMode "Input"
SetWorkingDir A_ScriptDir

ProcessSetPriority "H"

SetWinDelay -1
SetControlDelay -1

; Work in real screen pixels. Otherwise Windows scales our coordinates using the DPI from when the script
; started, so after changing resolution/scaling windows end up the wrong size and position until restarted
DllCall("SetThreadDpiAwarenessContext", "Ptr", -4, "Ptr") ; DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2
;#SETUP END

A_IconTip := RegExReplace(A_ScriptName, "\.ahk$")
; Left clicking the tray icon shows the menu too
OnMessage(0x404, (wParam, lParam, *) => lParam = 0x202 ? (A_TrayMenu.Show(), 1) : "") ; WM_LBUTTONUP

class Features {
    static list := []
    static settingsFile := A_ScriptDir "\settings.ini"

    ; actions: array of [menu name, hotkey (or array of hotkeys), function], or "-" for a menu separator
    static Add(name, actions) {
        feature := {name: name, actions: actions, enabled: IniRead(this.settingsFile, "Features", name, 1)}
        this.list.Push(feature)
        for action in actions {
            if !IsObject(action)
                continue
            for key in this._Keys(action)
                Hotkey(key, this._Runner(action[3]), feature.enabled ? "On" : "Off")
        }
        this._BuildMenu()
    }

    static Toggle(feature) {
        feature.enabled := !feature.enabled
        IniWrite(feature.enabled, this.settingsFile, "Features", feature.name)
        for action in feature.actions {
            if !IsObject(action)
                continue
            for key in this._Keys(action)
                Hotkey(key, feature.enabled ? "On" : "Off")
        }
        this._BuildMenu()
    }

    static _BuildMenu() {
        m := A_TrayMenu
        m.Delete()
        for feature in this.list {
            if !feature.enabled {
                m.Add(feature.name " (off)", (*) => 0)
                m.Disable(feature.name " (off)")
                m.Add()
                continue
            }
            m.Add(feature.name, (*) => 0)
            m.Disable(feature.name)
            for action in feature.actions {
                if !IsObject(action) {
                    m.Add()
                    continue
                }
                ; A tab right-aligns the shortcut, like in regular Windows menus
                m.Add(action[1] "`t" this._KeyText(action), this._MenuRunner(action[3]))
            }
            m.Add()
        }

        toggles := Menu()
        for feature in this.list {
            toggles.Add(feature.name, this._Toggler(feature))
            if feature.enabled
                toggles.Check(feature.name)
        }
        m.Add("Features", toggles)
        m.Add("Pause all shortcuts", (*) => (Suspend(-1), this._BuildMenu()))
        if A_IsSuspended
            m.Check("Pause all shortcuts")
        m.Add()
        m.Add("Open script folder", (*) => Run(A_ScriptDir))
        m.Add("Reload", (*) => Reload())
        m.Add("Exit", (*) => ExitApp())
    }

    ; Separate methods so each closure gets its own copy of the loop variable
    static _Runner(fn) => (*) => fn()
    static _MenuRunner(fn) => (*) => (FocusLastWindow(), fn())
    static _Toggler(feature) => (*) => this.Toggle(feature)

    static _Keys(action) => action[2] is Array ? action[2] : [action[2]]

    ; "^#+Left" -> "Win+Ctrl+Shift+Left". Extra hotkeys with the same modifiers only show the key,
    ; eg "Win+Alt+Shift+Up / Numpad+"
    static _KeyText(action) {
        static keyNames := Map("NumpadAdd", "Numpad+", "NumpadSub", "Numpad-")
        text := "", prevMods := ""
        for key in this._Keys(action) {
            RegExMatch(key, "^([#^!+<>*~$]*)(.+)$", &m)
            mods := ""
            for pair in [["#", "Win"], ["^", "Ctrl"], ["!", "Alt"], ["+", "Shift"]]
                if InStr(m[1], pair[1])
                    mods .= pair[2] "+"
            keyName := keyNames.Has(m[2]) ? keyNames[m[2]] : m[2]
            if text = ""
                text := mods keyName
            else if mods = prevMods
                text .= " / " keyName
            else
                text .= ", " mods keyName
            prevMods := mods
        }
        return text
    }
}

; Clicking the tray icon makes the taskbar the active window, so anything run from the menu that works on
; "the active window" would act on the taskbar. Give focus back to the window that had it (the topmost one)
FocusLastWindow() {
    for hwnd in WinGetList() {
        try {
            if WinGetMinMax(hwnd) >= 0 && IsAltTabWindow(hwnd) {
                WinActivate(hwnd)
                return
            }
        }
    }
}

; Roughly the same rules Alt+Tab uses, so we skip the taskbar/desktop (both explorer.exe),
; tool windows, dialogs owned by another window, and cloaked windows (eg on other desktops)
IsAltTabWindow(hwnd) {
    exStyle := WinGetExStyle(hwnd)
    if (exStyle & 0x80) && !(exStyle & 0x40000) ; WS_EX_TOOLWINDOW without WS_EX_APPWINDOW
        return false
    if DllCall("GetWindow", "Ptr", hwnd, "UInt", 4, "Ptr") && !(exStyle & 0x40000) ; owned window
        return false
    cloaked := 0
    DllCall("dwmapi\DwmGetWindowAttribute", "Ptr", hwnd, "UInt", 14, "UInt*", &cloaked, "UInt", 4)
    if cloaked
        return false
    return !(WinGetClass(hwnd) ~= "^(Progman|WorkerW|Shell_TrayWnd|Shell_SecondaryTrayWnd)$")
}
