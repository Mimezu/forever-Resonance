# Resonance for Forever

Version 2.8.0-forever.23 · client interface 16001

Your own sounds on your spells, abilities, mounts and items.

## Open

`/res`, the minimap icon, or a key (**Settings** in the toolbar, or Esc > Options > AddOns > Resonance).

## Use

1. Drag a spell, ability, mount or usable item into the empty slot.
2. **+ Sound** under a moment picks from the library (1,012 sounds) or your own ID.
3. Stack layers, each with a delay (0-30000 ms). **Play layers** previews.

- **Cast**: the spell goes off. **Casting**: with the cast bar. **Channeling**: with the channel bar.
- **Customize ranks**: a rank gets its own sounds.
- **Sections**: **+ Section** at the end of the list; drag actions onto a heading; **...** renames, moves, deletes, or makes it **Only** one character's. Other classes' and characters' actions fold away, greyed.
- **Sound sets**: one set for every character, or one of its own (**Make my own**). Duplicate, rename, share, import; deleted sets keep a safety copy. Edits save as you go.
- **Style**: A Classic, B Legacy, C Flat (artwork only).
- **Party sounds**: hear party members' Resonance sounds (**Hear my party**, off by default).
- Pad: d-pad moves, A picks, B backs out ([docs/PAD.md](docs/PAD.md)).

## Commands

| Command | |
|---|---|
| `/res` | Editor |
| `/res on`, `/res off` | Sounds on or off |
| `/res style a\|b\|c\|d` | Window style |
| `/res stop` | Stop sounds |
| `/res party` | Party sounds status |

## Data

`ResonanceForeverDB`, account-wide: the sets, and which one each character uses.

## Test

From the client root, `lua5.1 Interface/AddOns/Resonance/tests/<Behavior|UI|Sets|Scheduler|Party|Pad>.lua`.

## More

[Details](docs/DETAILS.md) · [Pad](docs/PAD.md) · [Changes](CHANGELOG.md)
