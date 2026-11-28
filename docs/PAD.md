# Resonance on the pad (plan)

The contract is `PAD-NAV.md`. Four windows, each `MimezuPad.Attach`ed: Editor, Sound library, Sound sets, Settings.
The three dialogs sit on top of the Editor, so the newest window shown takes the pad. B closes a dialog and the Editor takes the pad back.
No window has tabs: L1 / R1 pass on. X is **Play** everywhere. Mouse behaviour stays as it is.

| Window | D-pad / A | B | X Play | Y | R3 On/Off | L2 / R2 |
|---|---|---|---|---|---|---|
| Editor | toolbar, action list, editor fields, layer rows, footer | menu, else close | action row: its Cast layers; moment card: Play layers; layer row: its sound | — | action row: action on/off; layer row: layer on/off | previous / next action ("Actions") |
| Sound library | filters, 8 sound rows, pager, add form | menu, else close | sound row: Play | — | sound row: Favorite | previous / next page ("Pages") |
| Sound sets | name, Save, Save as, Load, Export, Import | menu, else close | — | — | — | — |
| Settings | keycap, Minimap toggle | close | — | keycap: Clear | — | — |
| Menu popup (Mode, Section, Rank, Category, Load set, Style) | its rows; it opens on the current choice | close menu | — | — | — | page through the list (9 rows) |

## Per window

- **Editor.** The first control is the toolbar's left end. Section headings: `padSkip` (they have no click). Action row: A selects it, as a click does. L2 / R2 step the selection through the visible list, which follows the search, and land on that row.
  Layer row: Sound (A opens the library to choose a sound), Delay, Remove. Play and On have `padSkip`: X and R3 do them from anywhere on the row, because the hooks sit on the row frame.
  Delay is a value box: ±10 ms per press, kept within 0–30000 (see library need 1).
- **Sound library.** The rows are fixed and paged (no scroll frame), so L2 / R2 work like Previous / Next and the mouse wheel. A on Choose picks the sound and closes the window, as now. Edit stays an A button.
- **Settings.** While the keycap is capturing a key, `busy` returns true and every press passes on. Y does what a right-click does: it clears the key.
- **Edit boxes** (search boxes, section name, set name, sound ID, name, share text): typing needs a keyboard. See library need 2.

## What the pad can't do (unchanged, mouse only)

- Adding an action: it has to be dragged in from the spellbook.
- Dragging to reorder actions. Section menu still moves an action to another section.

## Library needs

1. **A value box that you engage first.** A turns editing on, left / right then step the value, and A or B turns it off. Without this, Delay becomes a plain `padNudge`, and that blocks moving right from Delay to Remove.
   (`padEdit = fn(dir)`, or `padNudge` with `engage = true`.)
2. **Edit boxes.** Either A gives the box focus and B clears it, or the library skips edit boxes. Resonance works with either, but every addon should do the same.
3. **`pad:Rescope(control)`**: start the focus on a given control. Needed for the L2 / R2 selected row, and for a menu opening on its current choice.
4. **`words` per page.** L2 / R2 read "Actions" in the Editor, "Pages" in the library and in a menu. This needs `words` as a function, or `pad:Refresh()` reading a changed table.
5. **The legend in the status line.** The legend takes the footer status line's place. Resonance hides that line with an `onActive(on)` hook, as GPC does.
6. **The `popup` hook.** Resonance's own menu (`UI.menu`, not a Blizzard Menu) is returned by `popup`. The library calls `groups` while a popup is open, so L2 / R2 can page the menu.

## Tests (`tests/Pad.lua`, lua5.1)

Delay step and its limits, next / previous visible action (with the search), menu page offset.
