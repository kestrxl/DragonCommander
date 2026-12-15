#Requires AutoHotkey v2.0
#SingleInstance Force
Persistent

; =====================================================================
;  Dragon Commander  -  type commands, Dragon acts as if it heard them
;  Ctrl+Alt+.   open command window
;  Ctrl+Alt+,   repeat last command (no window)
;  Tray menu    Restore DragonBar (restarts Dragon)
; =====================================================================

; ---- Built-in common commands (used unless the user makes their own list) ----
global DefaultCmds := [
    "show links",
    "select that",
    "mousegrid",
    "undo",
    "spell that",
    "show dictation box",
    "what can I say",
    "go to sleep",
    "wake up",
    "microphone off",
    "open vocabulary editor",
    "open command browser",
    "open dragon options"
]

global DataDir   := A_ScriptDir
global IniFile   := DataDir "\DragonCommander_settings.txt"
global ListFile  := DataDir "\DragonCommander_commands.txt"
global SoundOn   := IniRead(IniFile, "Settings", "Sound", 1) + 0
global LastCmd   := IniRead(IniFile, "Settings", "LastCommand", "")
global PrevHwnd  := 0
global Engine    := 0
global ListItems := []
global TrayOpen  := "Open Dragon Commander`tCtrl+Alt+."
global TrayRep   := "Repeat last command`tCtrl+Alt+,"

SetDarkAppMode()

; ---------------- GUI ----------------
global g := Gui("+AlwaysOnTop -MinimizeBox -MaximizeBox", "Dragon Commander")
g.BackColor := "202020"
g.SetFont("s11 cE0E0E0", "Segoe UI")
g.Add("Text", "xm", "&Command (Enter to send):")
global edCmd   := g.Add("Edit", "xm w400 Background2B2B2B cFFFFFF")
g.Add("Text", "xm y+12", "Co&mmon commands:")
global lbCmds  := g.Add("ListBox", "xm w400 r7 Background2B2B2B cE0E0E0")
global btnSend  := g.Add("Button", "xm w90 Default", "&Send")
global btnEdit  := g.Add("Button", "x+8 w100", "&Edit list…")
global btnSound := g.Add("Button", "x+8 w110", "")
global btnClose := g.Add("Button", "x+8 w76", "Close")

btnSend.OnEvent("Click", DoSend)
btnEdit.OnEvent("Click", EditList)
btnSound.OnEvent("Click", ToggleSound)
btnClose.OnEvent("Click", HideGui)
lbCmds.OnEvent("Change", (*) => (edCmd.Value := lbCmds.Text))
lbCmds.OnEvent("DoubleClick", DoSend)
g.OnEvent("Escape", HideGui)
g.OnEvent("Close", HideGui)

DarkTitleBar(g.Hwnd)
DarkCtrl(edCmd, "DarkMode_CFD")
for c in [lbCmds, btnSend, btnEdit, btnSound, btnClose]
    DarkCtrl(c, "DarkMode_Explorer")

; ---------------- Tray ----------------
A_TrayMenu.Delete()
A_TrayMenu.Add(TrayOpen, ShowCommander)
A_TrayMenu.Add(TrayRep, RepeatLast)
A_TrayMenu.Add("Sound", ToggleSound)
A_TrayMenu.Add("Edit command list", EditList)
A_TrayMenu.Add()
A_TrayMenu.Add("Restore DragonBar (restarts Dragon)…", RestoreDragonBar)
A_TrayMenu.Add()
A_TrayMenu.Add("Reload", (*) => Reload())
A_TrayMenu.Add("Exit", (*) => ExitApp())
A_TrayMenu.Default := TrayOpen
UpdateSoundUI()

; ---------------- Hotkeys ----------------
^!.::ShowCommander()
^!,::RepeatLast()

#HotIf WinActive("ahk_id " g.Hwnd)
F6::CyclePane(1)
+F6::CyclePane(-1)
#HotIf WinActive("ahk_id " g.Hwnd) && FocusedIs(edCmd)
Down::FocusList(1)
Up::FocusList(-1)
#HotIf WinActive("ahk_id " g.Hwnd) && FocusedIs(lbCmds)
Space::DoSend()
#HotIf

; =====================================================================
ShowCommander(*) {
    global PrevHwnd
    if WinActive("ahk_id " g.Hwnd) {
        HideGui()
        return
    }
    PrevHwnd := WinExist("A")
    LoadList()
    edCmd.Value := LastCmd
    for i, item in ListItems
        if (item = LastCmd) {
            lbCmds.Choose(i)
            break
        }
    g.Show("AutoSize")
    edCmd.Focus()
    SendMessage(0xB1, 0, -1, edCmd)   ; select all text
    Play("open")
}

HideGui(*) {
    g.Hide()
    if PrevHwnd && WinExist("ahk_id " PrevHwnd)
        try WinActivate("ahk_id " PrevHwnd)
}

; Uses the user's own list if they've made one, otherwise the built-in list
LoadList() {
    global ListItems := []
    if FileExist(ListFile) {
        try txt := FileRead(ListFile, "UTF-8")
        catch
            txt := ""
        for line in StrSplit(txt, "`n", "`r") {
            line := Trim(line)
            if (line != "" && SubStr(line, 1, 1) != ";")
                ListItems.Push(line)
        }
    } else {
        for item in DefaultCmds
            ListItems.Push(item)
    }
    lbCmds.Delete()
    if ListItems.Length
        lbCmds.Add(ListItems)
}

DoSend(*) {
    global LastCmd
    cmd := Trim(RegExReplace(edCmd.Value, "\s+", " "))
    if (cmd = "") {
        Play("error")
        return
    }
    LastCmd := cmd
    SaveSetting("LastCommand", cmd)
    g.Hide()
    if PrevHwnd && WinExist("ahk_id " PrevHwnd) {
        try WinActivate("ahk_id " PrevHwnd)
        WinWaitActive("ahk_id " PrevHwnd, , 1)
    }
    Sleep(150)
    if Mimic(cmd)
        Play("sent")
}

; ---------------- Repeat last (no window) ----------------
RepeatLast(*) {
    if (LastCmd = "") {
        Play("error")
        Toast("No last command yet", true)
        return
    }
    if WinActive("ahk_id " g.Hwnd) {
        HideGui()
        Sleep(100)
    }
    ; let go of the hotkey keys first so Dragon's keystrokes aren't modified
    for k in ["Ctrl", "Alt", "Shift"]
        KeyWait(k, "T1")
    if Mimic(LastCmd) {
        Play("sent")
        Toast("✓  " LastCmd)
    }
}

Toast(msg, isError := false) {
    static t := 0, txt := 0, hideFn := 0
    if !t {
        t := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20")   ; click-through
        t.BackColor := "2B2B2B"
        t.MarginX := 14, t.MarginY := 10
        t.SetFont("s10", "Segoe UI")
        txt := t.Add("Text", "w280 cE0E0E0", "")
        hideFn := ObjBindMethod(t, "Hide")
    }
    txt.SetFont(isError ? "cFF8080" : "cE0E0E0")
    txt.Value := msg
    t.Show("Hide AutoSize")
    t.GetPos(, , &w, &h)
    MonitorGetWorkArea(MonitorGetPrimary(), , , &r, &b)
    t.Show("NoActivate x" (r - w - 12) " y" (b - h - 12))
    WinSetTransparent(235, t)
    SetTimer(hideFn, -1800)    ; restarts the timer if called again quickly
}

; ---------------- Dragon ----------------
Mimic(text) {
    global Engine
    lastErr := ""
    loop 2 {
        if !IsObject(Engine) && !ConnectDragon()
            return false
        try {
            Engine.RecognitionMimic(text)          ; plain string
            return true
        }
        try {
            words := StrSplit(text, " ")           ; fallback: array of words
            arr := ComObjArray(0xC, words.Length)
            for i, w in words
                arr[i - 1] := w
            Engine.RecognitionMimic(arr)
            return true
        } catch as e {
            lastErr := e.Message
            Engine := 0                            ; Dragon may have restarted - reconnect once
        }
    }
    Play("error")
    MsgBox("Dragon did not accept:`n`n      " text
        . "`n`nCheck the wording matches a Dragon command exactly, and that Dragon is running and the microphone isn't off."
        . "`n`nDetails: " lastErr, "Dragon Commander", "Icon! 262144")
    return false
}

ConnectDragon() {
    global Engine
    try {
        Engine := ComObject("Dragon.DgnEngineControl")
        Engine.Register(0)
        return true
    } catch as e {
        Engine := 0
        Play("error")
        if (A_PtrSize = 8) {
            if A_IsCompiled {
                MsgBox("Couldn't connect to Dragon.`n`nThis copy of Dragon Commander is 64-bit, and Dragon usually needs the 32-bit version. Ask whoever gave you this program for the 32-bit build."
                    . "`n`nDetails: " e.Message, "Dragon Commander", "Icon! 262144")
                return false
            }
            SplitPath(A_AhkPath, , &dir)
            ahk32 := dir "\AutoHotkey32.exe"
            if FileExist(ahk32) {
                if MsgBox("Couldn't connect to Dragon from 64-bit AutoHotkey (Dragon's interface is often 32-bit only).`n`nRestart this script using 32-bit AutoHotkey?",
                    "Dragon Commander", "YesNo Icon? 262144") = "Yes" {
                    Run('"' ahk32 '" "' A_ScriptFullPath '"')
                    ExitApp()
                }
                return false
            }
        }
        MsgBox("Couldn't connect to Dragon. Is Dragon running?`n`nDetails: " e.Message, "Dragon Commander", "Icon! 262144")
        return false
    }
}

; ---------------- Navigation ----------------
FocusedIs(ctrl) {
    try return g.FocusedCtrl.Hwnd = ctrl.Hwnd
    return false
}

CyclePane(dir) {
    panes := [edCmd, lbCmds, btnSend]
    cur := 1
    try {
        f := g.FocusedCtrl.Hwnd
        if (f = lbCmds.Hwnd)
            cur := 2
        else if (f = btnSend.Hwnd || f = btnEdit.Hwnd || f = btnSound.Hwnd || f = btnClose.Hwnd)
            cur := 3
    }
    nxt := Mod(cur - 1 + dir + 3, 3) + 1
    panes[nxt].Focus()
    if (nxt = 1)
        SendMessage(0xB1, 0, -1, edCmd)
}

FocusList(dir) {
    if !ListItems.Length
        return
    lbCmds.Focus()
    if (lbCmds.Value = 0)
        lbCmds.Choose(dir > 0 ? 1 : ListItems.Length)
    edCmd.Value := lbCmds.Text
}

; ---------------- Edit list / settings / sound ----------------
; Creates the user's list file from the current commands (first time only), then opens it
EditList(*) {
    g.Hide()
    if !FileExist(ListFile) {
        LoadList()   ; make sure we have the current built-in list
        txt := "; Dragon Commander - common commands`r`n"
             . "; One command per line, worded exactly as you would say it to Dragon.`r`n"
             . "; Lines starting with a semicolon are ignored.`r`n"
             . "; Save and close, then press Ctrl+Alt+. to see your changes.`r`n"
             . "; Delete this file to go back to the built-in list.`r`n`r`n"
        for item in ListItems
            txt .= item "`r`n"
        try {
            DirCreate(DataDir)
            FileAppend(txt, ListFile, "UTF-8")
        } catch as e {
            Play("error")
            MsgBox("Couldn't create the command list file:`n" ListFile "`n`nDetails: " e.Message, "Dragon Commander", "Icon! 262144")
            return
        }
    }
    Run('notepad.exe "' ListFile '"')
}

SaveSetting(key, value) {
    try {
        DirCreate(DataDir)
        IniWrite(value, IniFile, "Settings", key)
    }
}

ToggleSound(*) {
    global SoundOn
    SoundOn := !SoundOn
    SaveSetting("Sound", SoundOn)
    UpdateSoundUI()
    Play("open")
}

UpdateSoundUI() {
    btnSound.Text := "S&ound: " (SoundOn ? "On" : "Off")
    SoundOn ? A_TrayMenu.Check("Sound") : A_TrayMenu.Uncheck("Sound")
}

Play(kind) {
    static files := Map("open",  "Windows Navigation Start.wav"
                      , "sent",  "Windows Notify System Generic.wav"
                      , "error", "Windows Background.wav")
    if !SoundOn
        return
    f := A_WinDir "\Media\" files[kind]
    if FileExist(f)
        try SoundPlay(f)
}

; ---------------- Restore DragonBar (tray menu) ----------------
RestoreDragonBar(*) {
    global Engine
    static pat := "im)^[ \t]*(?:DragonBar|WindowPosition|BarPosition)[^\r\n]*"
    g.Hide()

    ; find profile options.ini files
    files := FindOptionsFiles()
    if !files.Length {
        MsgBox("Couldn't find your Dragon profile automatically.`n`nPlease select your profile's options.ini (inside the profile folder, in 'current').", "Restore DragonBar", "Icon! 262144")
        start := EnvGet("LOCALAPPDATA") "\Nuance"
        f := FileSelect(1, DirExist(start) ? start : "", "Select Dragon's options.ini", "INI files (*.ini)")
        if (f = "")
            return
        files.Push(f)
    }

    ; preview what will be removed
    preview := "", count := 0
    for f in files {
        lines := BarLines(ReadText(f, &enc), pat)
        if !lines.Length
            continue
        preview .= "`n   " ProfileName(f) ":`n"
        for i, l in lines {
            if (i > 8) {
                preview .= "      ...and " (lines.Length - 8) " more`n"
                break
            }
            preview .= "      " l "`n"
        }
        count += lines.Length
    }
    step2 := count
        ? "2. Remove these DragonBar position lines (backup saved as options.ini.bak):`n" preview
        : "2. No DragonBar position lines were found in options.ini, so nothing will be edited.`n"

    exe := FindDragonExe()   ; find Dragon before closing it
    msg := "This will:`n`n1. Force-close Dragon (natspeak.exe and dgnui.exe). Anything not yet saved in your Dragon profile will be lost.`n`n"
         . step2 "`n3. Start Dragon again.`n`nContinue?"
    if (MsgBox(msg, "Restore DragonBar", "YesNo Icon? 262144") != "Yes")
        return

    ; 1. close Dragon
    Engine := 0
    Toast("Closing Dragon...")
    if !KillDragon() {
        Play("error")
        MsgBox("Couldn't close Dragon. It may be running as administrator. Close it from Task Manager, then try again.", "Restore DragonBar", "Icon! 262144")
        return
    }
    Sleep(500)

    ; 2. remove position lines (with backup)
    if count {
        for f in files {
            try {
                text := ReadText(f, &enc)
                newText := RegExReplace(text, pat "\R?", "")
                if (newText == text)
                    continue
                FileCopy(f, f ".bak", 1)
                fo := FileOpen(f, "w", enc)
                fo.Write(newText)
                fo.Close()
            } catch as e {
                Play("error")
                MsgBox("Couldn't update:`n" f "`n`nDetails: " e.Message, "Restore DragonBar", "Icon! 262144")
            }
        }
    }

    ; 3. restart Dragon
    if (exe = "") {
        MsgBox("Dragon was closed but couldn't be restarted automatically. Please start Dragon from the Start menu.", "Restore DragonBar", "Iconi 262144")
        return
    }
    try {
        Run('"' exe '"')
        Play("sent")
        Toast("Dragon is restarting. The DragonBar should return to the top of the main screen.")
    } catch as e {
        Play("error")
        MsgBox("Couldn't restart Dragon. Please start it from the Start menu.`n`nDetails: " e.Message, "Restore DragonBar", "Icon! 262144")
    }
}

FindOptionsFiles() {
    out := []
    for base in [EnvGet("LOCALAPPDATA") "\Nuance\NS16\Users", A_AppData "\Nuance\NS16\Users"] {
        if !DirExist(base)
            continue
        Loop Files base "\*", "D" {
            f := A_LoopFileFullPath "\current\options.ini"
            if FileExist(f)
                out.Push(f)
        }
    }
    return out
}

FindDragonExe() {
    if (pid := ProcessExist("natspeak.exe")) {
        try {
            p := ProcessGetPath(pid)
            SaveSetting("DragonExe", p)
            return p
        }
    }
    p := IniRead(IniFile, "Settings", "DragonExe", "")
    if (p != "" && FileExist(p))
        return p
    for pf in [EnvGet("ProgramFiles(x86)"), EnvGet("ProgramW6432"), EnvGet("ProgramFiles")] {
        p := pf "\Nuance\NaturallySpeaking16\Program\natspeak.exe"
        if (pf != "" && FileExist(p))
            return p
    }
    p := FileSelect(1, , "Where is Dragon? Select natspeak.exe", "Dragon (natspeak.exe)")
    if (p != "")
        SaveSetting("DragonExe", p)
    return p
}

KillDragon() {
    for name in ["natspeak.exe", "dgnui.exe"] {
        loop 10 {
            if !ProcessExist(name)
                break
            ProcessClose(name)
            Sleep(300)
        }
    }
    return !ProcessExist("natspeak.exe") && !ProcessExist("dgnui.exe")
}

ReadText(path, &enc) {
    f := FileOpen(path, "r")
    enc := f.Encoding
    t := f.Read()
    f.Close()
    return t
}

BarLines(text, pat) {
    out := [], p := 1
    while (p := RegExMatch(text, pat, &m, p)) {
        out.Push(Trim(m[0]))
        p := m.Pos + m.Len
    }
    return out
}

ProfileName(f) {
    return RegExMatch(f, "\\([^\\]+)\\current\\options\.ini$", &m) ? m[1] : f
}

; ---------------- Dark mode ----------------
SetDarkAppMode() {
    try {
        ux := DllCall("LoadLibrary", "Str", "uxtheme", "Ptr")
        DllCall(DllCall("GetProcAddress", "Ptr", ux, "Ptr", 135, "Ptr"), "Int", 2)  ; dark menus
        DllCall(DllCall("GetProcAddress", "Ptr", ux, "Ptr", 136, "Ptr"))
    }
}

DarkTitleBar(hwnd) {
    v := 1
    if DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "Int", 20, "Int*", v, "Int", 4)
        DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "Int", 19, "Int*", v, "Int", 4)
}

DarkCtrl(ctrl, theme) {
    DllCall("uxtheme\SetWindowTheme", "Ptr", ctrl.Hwnd, "Str", theme, "Ptr", 0)
}
