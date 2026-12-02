#Requires AutoHotkey v2.0
#SingleInstance Force

LanguageId := DllCall("GetUserDefaultUILanguage", "UShort") & 0x3FF
IsGerman := LanguageId = 0x07
if IsGerman {

    Labels := Map(
        "Open", "&Öffnen",
        "Help", "&Hilfe",
        "WindowSpy", "&Fenster-Inspektor",
        "Reload", "&Skript neu laden",
        "Edit", "&Skript bearbeiten",
        "Suspend", "&Tastenkürzel deaktivieren",
        "Pause", "Skript &pausieren",
        "Exit", "B&eenden"
    )

} else {

    Labels := Map(
        "Open", "&Open",
        "Help", "&Help",
        "WindowSpy", "&Window Spy",
        "Reload", "&Reload Script",
        "Edit", "&Edit Script",
        "Suspend", "&Suspend Hotkeys",
        "Pause", "&Pause Script",
        "Exit", "E&xit"
    )

}

StandardMenuLabels := Map(
    "&Open", Labels["Open"],
    "&Help", Labels["Help"],
    "&Window Spy", Labels["WindowSpy"],
    "&Reload Script", Labels["Reload"],
    "&Edit Script", Labels["Edit"],
    "&Suspend Hotkeys", Labels["Suspend"],
    "&Pause Script", Labels["Pause"],
    "E&xit", Labels["Exit"]
)
FrameCount := 48
FrameBytes := 128 * 128 * 4
Presets := [
    {File: "impulse", Name: IsGerman ? "Impuls" : "Impulse", Key: "SC047"},
    {File: "particles", Name: IsGerman ? "Partikel" : "Particles", Key: "SC048"}
]
ExtraPresets := [
    {File: "blossom", Name: IsGerman ? "Blüte" : "Blossom", Key: "SC049"},
    {File: "star", Name: IsGerman ? "Stern" : "Star", Key: "SC04B"},
    {File: "lightning", Name: IsGerman ? "Blitz" : "Lightning", Key: "SC04C"},
    {File: "crystal", Name: IsGerman ? "Kristall" : "Crystal", Key: "SC04D"}
]
DraftsFolder := A_ScriptDir "\entwuerfe"
for preset in ExtraPresets {
    if DirExist(DraftsFolder) || FileExist(A_ScriptDir "\" preset.File ".bgra") {
        Presets.Push(ExtraPresets*)
        break
    }
}
CheckOnly := A_Args.Length && A_Args[1] = "--check"
SelectedStyle := 1
Waves := []
for preset in Presets {
    assetName := preset.File ".bgra"
    assetPath := A_ScriptDir "\" assetName
    if !FileExist(assetPath)
        assetPath := DraftsFolder "\" assetName
    if !FileExist(assetPath) {
        message := IsGerman
            ? "Die Effektdatei " assetName " fehlt. Entpacke das ZIP vollständig und starte click-animations.ahk im entpackten Ordner click-animations."
            : "The effect file " assetName " is missing. Extract the entire ZIP and run click-animations.ahk from the extracted click-animations folder."
        if CheckOnly
            FileAppend(message Chr(10), "**", "UTF-8")
        else
            MsgBox(message, "Galaxy Cursor", "Icon!")
        ExitApp(1)
    }
    data := FileRead(assetPath, "RAW")
    if data.Size != FrameCount * FrameBytes
        throw Error("The effect file is incomplete: " preset.File)
    Waves.Push(data)
}
Wave := Waves[SelectedStyle]
if CheckOnly {
    FileAppend("PASS: " Waves.Length " click presets loaded. No overlay opened.`n", "*")
    ExitApp(0)
}
DllCall("SetThreadDpiAwarenessContext", "Ptr", -4, "Ptr")
Overlay := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x80020 +E0x08000000 -DPIScale")
DC := DllCall("gdi32\CreateCompatibleDC", "Ptr", 0, "Ptr")
Header := Buffer(40, 0)
NumPut("UInt", 40, "Int", 128, "Int", -128, "UShort", 1, "UShort", 32, Header)
Bits := 0
Bitmap := DllCall("gdi32\CreateDIBSection", "Ptr", DC, "Ptr", Header, "UInt", 0, "Ptr*", &Bits, "Ptr", 0, "UInt", 0, "Ptr")
if !DC || !Bitmap || !Bits
    throw Error("The click effect could not be initialized.")
OldBitmap := DllCall("gdi32\SelectObject", "Ptr", DC, "Ptr", Bitmap, "Ptr")
Position := Buffer(8, 0)
Dimensions := Buffer(8, 0)
NumPut("Int", 128, "Int", 128, Dimensions)
Origin := Buffer(8, 0)
Blend := Buffer(4, 0)
NumPut("UChar", 0, "UChar", 0, "UChar", 255, "UChar", 1, Blend)
Started := 0

A_TrayMenu.Delete()
HotIf(EffectChordAllowed)
for index, preset in Presets {
    action := SelectStyle.Bind(index)
    A_TrayMenu.Add(preset.Name, action)
    Hotkey("~" preset.Key " & NumpadAdd", action)
}
HotIf()
A_TrayMenu.Check(Presets[SelectedStyle].Name)
A_TrayMenu.Add()
A_TrayMenu.AddStandard()

if IsGerman {

    for oldLabel, newLabel in StandardMenuLabels {

        try A_TrayMenu.Rename(oldLabel, newLabel)

    }

}
A_IconTip := "Galaxy Cursor"
OnExit(Cleanup)

~*LButton::StartWave()

EffectChordAllowed(*) {
    return !GetKeyState("Ctrl", "P") && !GetKeyState("Alt", "P") && !GetKeyState("Shift", "P") && !GetKeyState("LWin", "P") && !GetKeyState("RWin", "P") && !GetKeyState("SC04F", "P") && !GetKeyState("SC050", "P") && !GetKeyState("SC051", "P")
}

SelectStyle(index, *) {
    global SelectedStyle, Presets, Waves, Wave, Overlay
    Critical()
    SetTimer(PaintWave, 0)
    Overlay.Hide()
    A_TrayMenu.Uncheck(Presets[SelectedStyle].Name)
    SelectedStyle := index
    Wave := Waves[index]
    A_TrayMenu.Check(Presets[index].Name)
    A_IconTip := "Galaxy Cursor"
}

StartWave(*) {
    global Started, Position, Overlay
    Critical()
    point := Buffer(8, 0)
    if !DllCall("GetCursorPos", "Ptr", point)
        return
    NumPut("Int", NumGet(point, 0, "Int") - 64, "Int", NumGet(point, 4, "Int") - 64, Position)
    Started := A_TickCount
    PaintWave()
    DllCall("SetWindowPos", "Ptr", Overlay.Hwnd, "Ptr", -1, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x0053)
    SetTimer(PaintWave, 16)
}

PaintWave(*) {
    global Started, FrameCount, FrameBytes, Wave, Bits, Overlay, DC, Position, Dimensions, Origin, Blend
    frame := Floor((A_TickCount - Started) / 16)
    if frame >= FrameCount {
        SetTimer(PaintWave, 0)
        Overlay.Hide()
        return
    }
    DllCall("RtlMoveMemory", "Ptr", Bits, "Ptr", Wave.Ptr + frame * FrameBytes, "UPtr", FrameBytes)
    if !DllCall("UpdateLayeredWindow", "Ptr", Overlay.Hwnd, "Ptr", 0, "Ptr", Position, "Ptr", Dimensions, "Ptr", DC, "Ptr", Origin, "UInt", 0, "Ptr", Blend, "UInt", 2) {
        SetTimer(PaintWave, 0)
        Overlay.Hide()
    }
}

Cleanup(*) {
    global DC, OldBitmap, Bitmap, Overlay
    SetTimer(PaintWave, 0)
    Overlay.Destroy()
    DllCall("gdi32\SelectObject", "Ptr", DC, "Ptr", OldBitmap)
    DllCall("gdi32\DeleteObject", "Ptr", Bitmap)
    DllCall("gdi32\DeleteDC", "Ptr", DC)
}
