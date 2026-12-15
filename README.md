# Dragon Commander

An AutoHotkey v2 helper for **Dragon Professional 16**. Type a voice command and Dragon acts as though it heard you say it. It's handy for commands that have no button or keyboard shortcut, especially when the DragonBar has disappeared.

It uses Dragon's own `Dragon.DgnEngineControl` interface (`RecognitionMimic`), so commands must be worded exactly as you would say them.

## Hotkeys

| Key | What it does |
|---|---|
| **Ctrl+Alt+.** | Open the command window, with your last command filled in and selected |
| **Ctrl+Alt+,** | Repeat the last command straight away, with a small confirmation popup by the system tray |

### In the command window

- **Enter** sends what's in the box. Start typing to replace it.
- **Down / Up** moves into the common commands list. Arrowing through the list copies the command into the box. **Enter** or **Space** sends it. Type a letter to jump to a command.
- **F6 / Shift+F6** cycle between the box, the list and the buttons. **Tab** works as normal.
- **Alt+E** (Edit list…) opens the command list in Notepad.
- **Alt+O** turns sounds on or off.
- **Esc** closes the window and returns you to where you were.

### Tray menu (right-click the icon)

- Open Dragon Commander, Repeat last command, Sound on/off, Edit command list
- **Restore DragonBar (restarts Dragon)…** force-closes Dragon (`natspeak.exe`, `dgnui.exe`), removes the saved DragonBar position lines from your profile's `options.ini` (a backup is saved as `options.ini.bak`), and starts Dragon again. It shows you exactly which lines it will remove and asks before changing anything.
- Reload, Exit

## Built-in common commands

show links, select that, mousegrid, undo, spell that, show dictation box, what can I say, go to sleep, wake up, microphone off, open vocabulary editor, open command browser, open dragon options

To change the built-in list for everyone, edit `DefaultCmds` near the top of the script and recompile.

## Files it creates

Nothing is written to the registry or AppData, and no admin rights are needed. Two plain text files may appear **beside the script or exe**:

- `DragonCommander_settings.txt` holds the last command, the sound setting and the location of Dragon. It is only created once you send a command or change a setting.
- `DragonCommander_commands.txt` is your personal command list. It is only created when you press **Edit list…**. Delete it to go back to the built-in list.

To remove Dragon Commander completely, delete the script or exe and those two files.

## Running it

- **As a script:** install [AutoHotkey v2](https://www.autohotkey.com/) and run `DragonCommander.ahk`. Dragon's interface is usually 32-bit only. If 64-bit AutoHotkey can't connect, the script offers to restart itself with `AutoHotkey32.exe`.
- **As a standalone exe:** compile with Ahk2Exe and choose the **32-bit base** (`v2… U32 AutoHotkey32.exe`). A 64-bit exe usually can't talk to Dragon.

## Notes

- Untested against every Dragon setup. If a command is rejected, an error box shows Dragon's reason.
- After **microphone off**, Dragon may ignore further commands until the microphone is turned back on (Numpad Plus by default).
- The DragonBar position line names in `options.ini` are a best guess. If Restore DragonBar finds nothing to remove, check your `options.ini` for the lines that mention DragonBar.
