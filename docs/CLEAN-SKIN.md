# Clean Forever (style D)

Smooth, warm, dark: the BindCards Clean Forever look, ported to Resonance as
a fourth window style. Pick it with **Style** (bottom right) or `/res style d`.

## Files

- `CleanSkin.lua`: paints each role from 9-slice art. On only while
  `R.Theme.skin == "D"`; `Theme.lua` calls it from its usual style functions.
- `Assets\Clean\*.png`: the art (same pixels as BindCards `Assets\Clean\Skin`,
  minus the unused gold fill). New files need a full game restart, not /reload.
- `tools\clean_art.py`: makes the art with PIL;
  `--preview X.png` draws a mock editor with the same slices, tints and states.
- `tests\CleanSkin.lua`: roles, states, anchors, restore.

## Roles

| Role | Where | Look |
|---|---|---|
| window | editor, library, sets, settings | gradient `#261910` → `#17100A`, rim `#7A5C2E`, soft shadow |
| menu | popup lists | same as window |
| inset | drop slot, action list, editor, set text | well `#0F0A06` → `#150E09`, rim `#3A2A18` |
| card | Cast / Casting / Channeling | panel `#1C130C`, rim `#4A3620` |
| row | sound layers, library rows | sunken tile, rim `#4A3620` |
| section | list headings | dark band, rim `#4A3620` |
| action | action list rows | raised plate; picked: bronze, gold rim, glow |
| button | panel buttons | bronze ramp, rim `#7A5C2E`, ink `#F0E2C4`; pressed: gold rim; current menu entry: gold rim, glow |
| primary | + Sound, Save, Add to library | bronze picked-tab art, gold rim, gold ink (never a gold fill) |
| close | window close | cross only; under the mouse a plate and a gold cross |
| edit | text fields | sunken box; focused: gold rim, glow |

Hover uses each button's HIGHLIGHT layer (a warm rim and a faint sheen), so
it needs no OnEnter/OnLeave. Title bar, header groove and dividers are
1 px `#4A3620` lines with a faint warm catch-light.

## Rules (paid for in BindCards)

- Every slice is pinned by two anchors to the frame's edges, never sized:
  sized pieces open 1 px seams at odd UI scales.
- The close button is our own button: there is no native glyph to leave behind.
- Primary buttons are bronze with gold rim and ink, not a bright gold gradient.

## Leaving D

Changing style rebuilds every window. `Theme:Use` first restores what D
changed on the old frames (template caps, state textures, fonts, fills) and
hides its art, then lets them go.
