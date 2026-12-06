# Resonance for Forever: details

Version 2.4.0-forever.17 · client interface 16001

## Opening

`/res`, the minimap icon, a key (**Settings** in the toolbar, or Esc > Options > AddOns > Resonance).

## Automatic saving

All edits change the character's sound set at once (sound layers, delays, rank overrides, action toggles, organization); there is no Save. Sets are account-wide, and every character using a set hears and edits the same one. WoW writes SavedVariables on normal reload/logout; this is not a crash-recovery disk journal.

The composition pass adds visible dialog titles, field hints, full-name tooltips, left-aligned layer names, contextual empty/footer text, and a labeled custom-sound form. Library browsing hides assignment buttons; use **+ Sound** on a moment to choose a sound. The library and Sound sets dialogs block background clicks. Named windows handle Escape locally outside combat, so opening the spellbook does not close the editor.

## Window styles

Choose a style with the **Style** button at the bottom right of the editor, or `/res style a`, `b`, `c`, or `d`. Styles change artwork only; layout, actions and sounds are the same.

- **A · Classic** (default): Legacy reward-track leather and red panel buttons.
- **B · Legacy**: the Legacy window used by Forever Names and Petal: challenge leather, bronze plate buttons and minimal scroll bars.
- **C · Flat**: dark panels with thin borders and flat buttons.
- **D · Clean Forever**: smooth warm dark gradients, rounded surfaces, soft gold rim and glow on picked things; the main button of a window is bronze with a gold rim. Same look as BindCards' Clean Forever. Art: `Assets\Clean` (made by `tools\clean_art.py`); colours in `docs\CLEAN-SKIN.md`.

In style A the editor uses Forever's native Legacy leather background, metal window borders, inset edges, brown section ribbons, and gold dividers. The window keeps its original size. These atlases are loaded from the client; the Legacy System window does not need to be opened. Missing atlases fall back to dark brown surfaces with muted gold edges.

Open `/res` and drag a spell, active ability, mount, or usable item into the empty slot. New actions start silent. There are no built-in action lists or default sound presets.

Choose **+ Sound** under a moment to browse the sound library. Add multiple layers, toggle them individually, and enter delays in milliseconds (0–30000). **Play layers** previews the combination. **Stop** stops Resonance's own playback; it does not mute the game's original sounds.

- **Cast:** fires when the client reports successful activation. For channels this may be at the start of the channel.
- **Casting:** starts with the cast bar; playing sounds and pending layers stop when the bar stops, fails, or is interrupted.
- **Channeling:** starts with the channel bar and stops when it ends or is interrupted.

Automatic mode uses spell cast-time metadata and the localized channel tooltip. Observing a cast/channel start refines the detection. The Type menu provides a manual override; selecting a type cannot create a cast event that the client does not emit. Proc-induced instant casts still trigger Cast without a Casting sound.

## Ranks and organization

An action shares its sounds across ranks by default. Enable **Customize ranks**, choose a rank, and edit it to create an independent copy of the shared configuration. **Reset to shared** removes that override. Turning rank customization off keeps the overrides stored but uses shared sounds again.

Ranks are discovered from your spellbook, additional drops, and observed player casts. Future or unavailable ranks aren't guessed. Ranked spells are associated using the client's localized name and rank subtext; unrelated unranked spells are not merged by name. A new discovered rank inherits the shared configuration.

**+ Section**, the last row of this character's sections, asks for a name in place. Move an action with its **Section** menu or drag it onto another action or a section heading. A heading's **...**: Rename, Move up, Move down, **Only <character>** / Everyone, Delete. The first section (My actions) can only be renamed; Delete puts a section's actions back in it and never deletes an action. A section marked **Only <character>** plays for that character alone and is not sent to the party; on other characters it folds away under the character's name.

Under this character's sections, the actions it can't use fold away, greyed: one fold per class (**Warrior · 3**; an action's class is its creator's, older actions take their set's) and one per character for Only sections. Each fold opens on its own; the state is account-wide. Search filters your actions. Removing an action shows **Undo removal** in the footer until another removal or reload.

## Sound sets

Sets are account-wide, by name; each character uses one (kept by character and by GUID). New characters start on the set chosen under **New characters**. **Sound sets** shows:

- **This character**: its set (picker), **Shared with …** when others use it too, and **Make my own** (a copy named after the character, in use at once).
- **Sets**: every set with **Used by …** / **Unused** and its action count. A selected row: **Use here**, **Duplicate**, **Rename**, **Share** (text to copy), **Delete** (only when no character uses it and new characters don't start on it). **Import** adds pasted text as a new set; it never replaces one.
- **Safety copies**: the last 8 deleted sets with their time; **Restore as copy** makes a new set and keeps the copy.

Sets carry any class: actions this character can't use fold away by class. No specialization or talent-profile switching. Imported data is parsed and validated without executing Lua.

The first login on 2.7.0 moves the old per-character setups: a character with actions gets a set of its own named after it (first name; with the last name when another character shares the first name); a character without actions uses the set with the most actions among this client's characters, shared. The old per-character data stays in the file, unread. Custom sound identifiers travel in the set; custom library labels and favorites remain local.

## Sound library

The initial library contains 1,012 distinct file/kit candidates from the existing Resonance research (the precise number of symbolic sound kits can vary by client). Search by name, description, category, or identifier. Use favorites, category filtering, previews, and **Played only** to narrow it. Add your own numeric FileDataID or SoundKit ID at the bottom of the picker.

Availability is checked by playback, per client build:

- **Untried:** no playback result on this build.
- **Played:** the client's playback API accepted the sound.
- **No playback:** the client did not report successful playback.

“Played” does not prove the sound was audible at your current volume or that it has been artistically curated for an action. The inherited library has not been fully re-audited against the Forever archive. No external audio is bundled. Audio layers use the SFX channel.

## Items and limitations

Usable items are resolved to their activation spell. When the client reports that spell, Resonance plays the configured sound. Events do not identify which item caused a shared activation spell: actions with the same trigger are rejected with an explanation, and an item's spell may also trigger when activated another way. Passive items, passive abilities, and macros are rejected. An uncached item requests its details and asks you to drop it again once loaded.

Playback listens to the player's cast events, not other players or pet autocasts. The addon does not replace native audio or execute the dropped action. A sound set supports 200 actions, 40 sections, and 16 sound layers per moment.

## Persistence

`ResonanceForeverDB` is an account saved variable, partitioned by character name/realm, stored through the client's native SavedVariables. Retail's `ResonanceDB` and Retail addon files are not modified.

## Party sounds

Hear the sounds your party members made in Resonance. Settings:

- **Hear my party**: off until you turn it on.
- **Share my sounds**: on. Costs nothing unless a party member runs Resonance.
- **Party volume**: the game volume slider party sounds follow (Effects by default; Ambience gives them their own slider).

Setups are swapped out of combat, over party, raid or instance chat. The game hides other players' casts from addons (even out of combat), so while someone in the party hears, a sharer's client names each of its own casts that has a sound in one short message (combat too); the hearer's client plays the layers from the setup, within about 40 yards. A chat lockdown (some instance fights) drops those messages. In a raid: your subgroup. `/res party` shows setups heard, casts seen ("hidden": the game kept them secret), casts heard by message, far, played; and, for your own casts, sent, blocked and who hears.

## Commands

- `/res` or `/resonance`: toggle the editor.
- `/res on`, `/res off`: enable or disable action sounds.
- `/res style a|b|c|d`: switch the window style (Classic, Legacy, Flat, Clean Forever).
- `/res stop`: stop active Resonance audio and pending layers.
- `/res party`: party sounds status.
- `/res help`: show a short usage reminder.

## Verification

From the client root, with Lua 5.1:

```
lua5.1 Interface/AddOns/Resonance/tests/Behavior.lua
lua5.1 Interface/AddOns/Resonance/tests/UI.lua
lua5.1 Interface/AddOns/Resonance/tests/Scheduler.lua
lua5.1 Interface/AddOns/Resonance/tests/Party.lua
```

Behavior checks cover rank discovery/inheritance/overrides, cursor interpretation, passive and item rejection, trigger conflicts, player-only event dispatch, delays, interruption, channel stop, late events, duplicate success events, secret values, playback results, sound filtering, set round trips, invalid imports, shared sets and switching. `tests/Sets.lua`: the move from per-character setups (cards kept exactly, who points where, old data untouched), who uses which set, shared, Make my own, rename, delete only when unused, safety copies, import. UI mocks exercise construction, sound assignment, rank edits, previews, set sharing, removal/undo, filters, reopening, and reuse of pooled frames. Lua 5.1 syntax is checked for all shipped Lua files. These checks don't replace live visual, audible, and reload validation.
