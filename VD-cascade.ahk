#Include _Features.ahk

; Include the library
#Include ../VD.ahk/VD.ah2
; VD.init() ; COMMENT OUT `static dummyStatic1 := VD.init()` if you don't want to init at start of script
#Include ./_WinArrange.ahk

TILE         := 1                    ; for WinArrange Param 1
CASCADE      := 2                    ; for WinArrange Param 1
VERTICAL     := 0                    ; for WinArrange Param 3
HORIZONTAL   := 1                    ; for WinArrange Param 3
ZORDER       := 4                    ; for WinArrange Param 3
CA_MARGIN    := 50                   ; margin around cascade

; ^ = control, # = win, ! = alt, + = shift
Features.Add("Arrange windows", [
    ; All windows on the current desktop
    ["Cascade", "!#C", () => WinArrangeDesktop(CASCADE, ZORDER)],
    ["Tile side by side", "!#V", () => WinArrangeDesktop(TILE, VERTICAL)],
    ["Tile stacked", "!#H", () => WinArrangeDesktop(TILE, HORIZONTAL)],
    "-",
    ; Only windows of the active app
    ["Cascade this app's windows", "+!#C", () => WinArrangeDesktop(CASCADE, ZORDER, true)],
    ["Tile this app's windows side by side", "+!#V", () => WinArrangeDesktop(TILE, VERTICAL, true)],
    ["Tile this app's windows stacked", "+!#H", () => WinArrangeDesktop(TILE, HORIZONTAL, true)],
    "-",
    ; Arrows for keyboards without a numpad
    ["Bring this app's windows to front", ["+!#Up", "+!#NumpadAdd"], BringAppToFront],
    ["Send this app's windows to back", ["+!#Down", "+!#NumpadSub"], SendAppToBack],
])

WinArrangeDesktop(arrangeType, arrangeOption, byProcess := false) {
	windows := GetCurrentDesktopWindows(byProcess)

	if !windows.Length ; If no windows exist, it would default to every window on every desktop = bad
		return

	WinArrange(arrangeType, windows, arrangeOption, GetClientArea())

	if byProcess
		BringWindowsToFront(windows)
}

BringWindowsToFront(windows) {
	for i, hwnd in windows {
		; by going in reverse the order doesn't change each time
		WinMoveTop("ahk_id " windows[-i])
    }
}

; Visible (non-minimized) windows on the current desktop, in z-order (topmost first)
GetCurrentDesktopWindows(byProcess := false) {
    bak_DetectHiddenWindows := A_DetectHiddenWindows

    windows := []

    try {
        activeProcess := WinGetProcessName("A")
    } catch {
        activeProcess := ""
    }
    currentDeskNum := VD.getCurrentDesktopNum()

    ; Make sure to get all windows from all virtual desktops
    DetectHiddenWindows true
    allWindows := WinGetList()
    for hwnd in allWindows {
		try {
        windowProcess := WinGetProcessName(hwnd)
		} catch {
			windowProcess := "UnknownFailure"
		}
        if byProcess && windowProcess != activeProcess
            continue

        desktopNum := VD.getDesktopNumOfWindow(hwnd)
        if desktopNum != currentDeskNum
            continue  ; must be on same desktop

        minimized := WinGetMinMax(hwnd)
        if minimized < 0
            continue

		windows.Push(hwnd)
    }

    DetectHiddenWindows bak_DetectHiddenWindows  ; reset to original value

    return windows
}

GetClientArea() {
    MonitorGetWorkArea(MonitorGetPrimary(), &left, &top, &right, &bottom)
    return [(left + CA_MARGIN), (top + CA_MARGIN), (right - CA_MARGIN), (bottom - CA_MARGIN)]
}

BringAppToFront() {
    windows := GetCurrentDesktopWindows(true)
    BringWindowsToFront(windows)
}

SendAppToBack() {
    windows := GetCurrentDesktopWindows(true)
    for hwnd in windows
        WinMoveBottom("ahk_id " hwnd)
}