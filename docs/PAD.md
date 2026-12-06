# Resonance on the pad (plan)

The contract is `PAD-NAV.md`. Four windows, each `MimezuPad.Attach`ed: Editor, Sound library, Sound sets, Settings.
The three dialogs sit on top of the Editor, so the newest window shown takes the pad. B closes a dialog and the Editor takes the pad back.
No window has tabs: L1 / R1 pass on. X is **Play** everywhere. Mouse behaviour stays as it is.

| Window | D-pad / A | B | X Play | Y | R3 On/Off | L2 / R2 |
|---|---|---|---|---|---|---|
| Editor | toolbar, action list (section **...**, + Section, folds), editor fields, layer rows, footer | menu, else close | action row: its Cast layers; moment card: Play layers; layer row: its sound | — | action row: action on/off; layer row: layer on/off | previous / next action ("Actions") |
| Sound library | filters, 8 sound rows, pager, add form | menu, else close | sound row: Play | — | sound row: Favorite | previous / next page ("Pages") |
| Sound sets | set picker, Make my own, New characters, Import, set rows (A: its actions), Use here … Delete, Restore as copy | menu, else the sheet, else the row's actions, else close | — | — | — | — |
| Settings | keycap, Minimap toggle | close | — | keycap: clear the key ("Default") | — | — |
| Menu popup (Mode, Section, Rank, Category, set pickers, Delete confirm, Style) | its rows; it opens on the current choice | close menu | — | — | — | page through the list (9 rows) |

## Per window

- **Editor.** The focus starts on the selected action's row. Section headings: `padSkip` (they have no click); their **...** is in the ring (Rename, Move, Only, Delete). **+ Section** is in the ring (its name needs a keyboard). A fold row: A opens or closes it; L2 / R2 skip folded actions. Moving an action: the editor's **Section** menu. Action row: A selects it, as a click does. L2 / R2 step the selection through the visible list, which follows the search, and land on that row.
  Layer row: Sound (A opens the library to choose a sound), Delay, Remove. Play and On have `padSkip`: X and R3 do them from anywhere on the row, because the hooks sit on the row frame.
  Delay is a value box (`padEngage`): A starts editing, left / right change it by 10 ms (0–30000), A or B stops.
- **Sound library.** The rows are fixed and paged (no scroll frame), so L2 / R2 work like Previous / Next and the mouse wheel. A on Choose picks the sound and closes the window, as now. Edit stays an A button.
- **Sound sets.** The ring starts on this character's set. A on a row shows its actions and the ring goes to the first; B closes them, back on the row. Rename, Share and Import open a sheet over the list (its text needs a keyboard); B closes it.
- **Settings.** While the keycap is capturing a key, `busy` returns true and every press passes on. Y does what a right-click does: it clears the key.
- **Edit boxes** (search boxes, section name (inline), set name, sound ID, name, share / import text) are out of the ring (library rule): typing needs a keyboard.
- **Menus** (`UI.menu`) are each window's popup: they open on the current choice, L2 / R2 page them, the d-pad past the top / bottom row scrolls one row. Closed, the focus goes back to the button that opened it (in the innermost window: the dialogs are the Editor's children).
- **Tooltips** (`padTip`): the focused control shows the mouse's tooltip, its own or its row's (a sound row); Delay shows its edit box's.
- **In a fight** the wrappers do only the UI's own work.

## What the pad can't do (unchanged, mouse only)

- Adding an action: it has to be dragged in from the spellbook.
- Dragging to reorder actions. Section menu still moves an action to another section.

## Built on MimezuPad v2

`Pad.lua` wraps the UI's own constructors (`CreateMain`, `ActionRow`, `LayerRow`, `MomentCard`, `CreateLibrary`, `OpenSets`, `OpenSettings`, `Menu`) and sets the hooks: `padX`, `padY`, `padSwitch`, `padSkip`, `padEngage` + `padNudge`, plus `groups(dir, popup)`, `hasGroups`, `first`, `edge`, `popup`, `busy`, `words`, `footer`, `onActive`. If MimezuPad is missing, the file stops after its pure part.
UI.lua gains `UI:PlayMoment` and `UI:ToggleCard`, Model.lua `R.CardMatches`, and Options.lua `R:CapturingKey`. Each is shared with the existing buttons.

## Tests (lua5.1)

`tests/Pad.lua`: delay step and its limits, next / previous visible action (with the search), menu page offset. `tests/UI.lua`: the wiring, against a stand-in MimezuPad.
