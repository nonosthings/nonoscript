# `.nns` Proposal (draft)

> **Status:** proposal for Noah's review. Design only: no app code, no UTType, SPEC.md unchanged.
> NOA-91 still holds: don't register or build `.nns` until a feature ships that uses it.

## 0. Summary

- **What `.nns` is:** the NonoScript file for things that aren't one widget (`.nnw`) or one song's moods (`.nnmm`):
  bundles and presets. The **first section** says what the file holds. Same syntax as SPEC.md §1, nothing new.
- **First uses:**
  1. **Ambient layout packs** (top pick): an Ambient Mode / Apple TV layout plus the widgets in its slots.
  2. **Player looks**: the Now Playing customization options as a shareable preset.
  3. *(not now)* Rule packs. Rules point at blocks inside one widget, so they belong in `.nnw`.
- **No own extension needed** for any of these yet. Reasons in §2.
- **Data only.** No variables, expressions, loops or functions. Conditional behavior stays in the fixed
  `[rule]` vocabulary from SPEC.md §3.4, which `.nns` doesn't extend. See §5.

---

## 1. Survey

| Feature | Where | Shareable today? | Fit for `.nns` |
|---|---|---|---|
| Ambient Mode layouts | `Shared/AmbientDashboardGroup.swift`, `Main/AmbientLibrary.swift`, `TV/TVLayoutEditor.swift` | No. Only syncs through the owner's iCloud. Slots are widget UUIDs, so they mean nothing on another account. | **Yes, top pick** |
| Now Playing customization | `Main/PlayerCustomization.swift` (`PlayerOption` `@AppStorage` keys) | No | **Yes**, small and safe |
| App accent theme | `Main/SettingsMenu.swift` (`AppAccentTheme`) | No | Only as one key of a player look / future "look" file. It's one fixed choice from a list, too small for its own file. Custom colors don't exist in the app, and a file must not add them (it would also sidestep the WB Purple gate). |
| Rules and the shared rule pool | `Main/WidgetDesign.swift` (`WidgetRule`, `RulePool`) | Inside `.wbw` / `.nnw` | **No.** Every action except `change-background` / `switch-widget` targets a block in the same widget. A standalone rule pack would need a new way to pick targets ("the first time block"), which is new design for little gain. Keep rules in `.nnw`. |
| Community blocks | `Blocks/LinkBlock.swift` (`CommunityBlock`, `CommunityBlockRegistry`), `WB for Devs/` | Swift source via PRs | **No.** A community block *is* Swift code (`makeView`). A file that defines a block's look or behavior is exactly what 2.5.2 forbids. Files can only *refer* to a compiled-in block by ID, which `.nnw` already does (`[community] block: dailyQuote`). |
| Mac screen saver layouts | `Shared/ScreenSaverLayout.swift` | No | Later. The feature is off (`ScreenSaverFeature.isEnabled = false`). If it returns, it fits the same bundle shape as §3 (`[screen-saver]` + widgets, with x/y/width per item). |
| Widget templates | `Main/WidgetTemplatePicker.swift` | n/a | Already widgets. Would be `.nnw`. |
| Saved weather locations | `WidgetDesign.swift` (`WeatherPlace`) | No | Weak. Personal data, rarely shared. Skip. |

## 2. Recommendations

### 2.1 Ambient layout packs (top pick)

Why:
- It's the one feature that **can't be shared at all** today. A layout is just widget UUIDs, so even a `.wbw`
  of each widget doesn't rebuild the layout on someone else's TV.
- Apple TV can't create widgets (the TV app only picks widgets into slots). Today a TV owner needs an iPhone/iPad/Mac
  to build widgets first. A pack gives them a complete, ready-to-play screen in one file.
- It reuses `.nnw` whole: a pack is a short `[ambient-layout]` section followed by normal widgets. The reader is
  the `.nnw` reader plus one section and one grouping rule.

### 2.2 Player looks (second)

Why: ~11 settings that people tweak to get a specific vibe (vinyl artwork, mesh background, word-by-word lyrics).
Small, no assets, no IDs, no tier tricks. Easy second test of the "first section decides the kind" idea. Sketch in §4.

### 2.3 Own extension?

No, for both. Reasons:
- `.nnw` and `.nnmm` got their own extensions because they replace existing ones (`.wbw`/`.ibw`, `.wbmm`) and are
  the high-volume files. Packs and looks are new and low-volume.
- One extension with a kind-defining first section means one UTType and one import path for every future
  feature, instead of a new registration each time.
- **Revisit** if Ambient packs become a headline feature that wants its own Files icon or "Open in" behavior.
  Then split them out as their own extension (name TBD; check for conflicts like SPEC.md §7.5).

---

## 3. Draft spec section: `.nns`

*(Written to drop into SPEC.md as §6, pushing the current §6–7 down, once approved.)*

### 3.1 Kinds

A `.nns` file is a NonoScript document (§1). The first section after the header is the **kind section** and says
what the file holds:

| Kind section | Holds | Spec |
|---|---|---|
| `[ambient-layout]` | One Ambient Mode layout and its widgets | §3.2 |
| `[player-look]` | Now Playing customization preset | §4 (sketch) |

If the kind section is missing or unknown, the file is **invalid** and the app says it was made for a newer
version of WidgetBlocks (same message as a higher `nonoscript:` version, §1.2). Unlike an unknown block, there's no
sensible partial import of a file whose kind is unknown.

### 3.2 `[ambient-layout]`

Sections, in this order:

1. `[ambient-layout]`, exactly once, first.
2. One **widget** per slot, in slot order (left to right). A widget is a `[widget]` section followed by its block,
   `[rule]` sections exactly as in a `.nnw` file (§2, §3). Each `[widget]` starts a new widget, so everything
   up to the next `[widget]` or the first `[asset]` belongs to it.
3. `[asset name type]` sections (§2.2), last, shared by all widgets in the file.

`[live-activity]` and `[watch]` sections are not allowed here (Ambient Mode only shows Home Screen sizes). A reader
skips them.

#### Keys

| Key | Type | Default | JSON (`AmbientDashboardGroup`) |
|---|---|---|---|
| `name` | text | `Ambient Trio` | `name` |
| `layout` | choice | `small-or-large` | `layout` |

`layout` values (JSON `AmbientLayoutStyle`):

| Value | JSON | Slots | Widget sizes that fit |
|---|---|---|---|
| `extra-large-landscape` | `extraLargeLandscape` | 1 | `extra-large-landscape` |
| `small-or-large` | `smallOrLarge` | up to 3 | `small`, `large` |
| `extra-large-portrait` | `extraLargePortrait` | up to 3 | `extra-large-portrait` |
| `portrait-screen` | `portraitScreen` | 1 | `extra-large-portrait` |

`id`, `createdAt` and `updatedAt` are never written. The app makes fresh ones on import.

#### Labels and assets

- Block labels (§2.1) are local to **their widget**. Two widgets in one pack may both use `b1`.
- Asset names are unique in the **file**. Two widgets can share one asset (e.g. the same background photo).
- Asset limits are per file, same as `.nnw`: 24 assets, 10 MB each, 50 MB total.

#### Import

1. Every widget is imported as a **new** widget, exactly like opening a `.nnw` (new UUIDs, assets renamed).
   No matching against widgets the user already has.
2. A new layout is saved with `slotWidgetIDs` pointing at those widgets, in file order.
3. Tier limits work as they already do, no new rules:
   - Layouts past `ambientLayoutLimit` are saved but locked (`AmbientLibrary.isLocked`).
   - Imported widgets' rules join the shared rule pool (`RulePool`) like any other widget's.
4. On Apple TV, import isn't offered (no Files / share sheet path). Packs imported on another device show up on
   the TV through iCloud, like layouts made by hand.

#### Writing

- Write the kind section, then each slot's widget as full `.nnw` content (minus header), then all assets.
- Skip slots whose widget was deleted or no longer fits the layout (same as `widgets(from:)`).
- Omit keys that equal their defaults (§1.4).

#### Things a reader doesn't know

| Unknown thing | Reader does |
|---|---|
| kind section | file invalid, "newer app" message (§3.1) |
| key in `[ambient-layout]` | ignores it |
| `layout` value | uses `small-or-large` (§1.5) |
| anything inside a widget | same as `.nnw` (§1.5) |
| `[live-activity]` / `[watch]` | skips the section |
| widget whose size doesn't fit `layout` | imports the widget, leaves it out of the layout |
| more widgets than the layout has slots | imports all, slots the first ones |
| zero widgets | imports an empty layout (valid; the user fills slots in the app) |

The file is **invalid** only when: the header is missing, the kind section is missing/unknown, or a line can't be
parsed (§1.5).

### 3.3 Full example

```
nonoscript: 1
# have fun exploring and modifying, friend - Noah :)

[ambient-layout]
name: "Living Room"
layout: small-or-large

[widget]
name: Clock
size: small
background: linear #1C1C3A #3A2D6B

[time]
id: b1
y: 45
size: 44
color: #FFFFFF
font: rounded
period: none

[date]
y: 70
color: #FFFFFF

[rule]
when: after 22:00
do: change-color b1 #FF9F0A

[widget]
name: "Now Playing"
size: large
background: photo
background-image: sky

[music]
layout: vertical
color: #FFFFFF
waveform: block-color

[widget]
name: Weather
size: small
background: photo
background-image: sky

[weather]
id: b1
display: detailed
color: #FFFFFF

[rule]
when: weather rain
do: change-color b1 #64D2FF

[asset sky jpg]
/9j/4AAQSkZJRgABAQAAAQABAAD...
```

Three widgets, one shared photo, two rules that each use their own `b1`.

### 3.4 Section 7 assumptions

This design depends on these open items. I assumed an option for each; none is decided here.

| SPEC.md §7 item | Assumed | If Noah picks the other option |
|---|---|---|
| 1. Short key names | Approved as written. New keys follow the same style (`layout`, `name`). | Rename here to match. |
| 2. x/y range | Not used by `[ambient-layout]` (slots are ordered, no positions). Embedded widgets follow whatever §7.2 decides. | No change here. |
| 3. Unknown values | General §1.5 rule (choice → default). The `.nnmm` mood question doesn't affect `.nns`. | No change. |
| 4. License | Package contents grow by an `NNSDocument` model; license covers it the same way. | No change. |
| 5. Extension conflicts | `.nns` needs the same check as `.nnw` / `.nnmm`. | Pick a new extension; nothing else here changes. |

---

## 4. Sketch: `[player-look]`

Not a full spec yet. Shows the second kind fits the same pattern.

```
nonoscript: 1

[player-look]
name: "Late Night Vinyl"
artwork-shape: vinyl
artwork-size: 70
background: music-mood
background-type: mesh
controls: compact
lyrics-sync: word
lyrics-font: serif
interlude: dots
volume: no
accent: ocean
```

- Keys map 1:1 to `PlayerOption` keys (`artworkPosition`, `artworkSize` 0.4–1 written as 40–100, `artworkShape`,
  `controlsStyle`, `background`, `backgroundType`, `showsVolume`, `explicitLabel`, `lyricsSync`, `lyricsFont`,
  `interludeStyle`). Defaults = today's `@AppStorage` defaults.
- `shuffle` and `repeat` are **not** part of a look (they're playback state).
- `accent` is an `AppAccentTheme` name only. A locked theme falls back to WB Purple, the same way Settings does
  (`isThemeUnlocked`). No hex colors.
- Import asks before applying, since it replaces the user's current player settings.

---

## 5. Data only or logic?

**Decision: data only.** `.nns` has no logic of its own.

In:
- Values from closed lists, numbers clamped to ranges, text, colors, dates, embedded images.
- The existing `[rule]` section inside widgets, unchanged. It's a fixed menu of ~6 conditions and ~5 actions the
  app already has. A rule is a setting ("after 18:00, turn b1 red"), not a program.

Out, and why:
- **Variables / references between values** (`$accent`, `color: same-as b1`). Saves a few characters, costs a
  resolver, cycles and error messages. Writers already copy values.
- **Expressions / math** (`x: 50 + 10`). Turns every number into a parser.
- **If/else, loops, user-defined functions or actions.** This is the line where a config file becomes a language.
- **New rule conditions or actions defined in a file.** Every condition and action must be Swift in the shipped
  app.
- **Fetching anything at import** (other files, URLs). `[rss] url:` and `[link] url:` stay plain data the
  existing blocks already use.

### 5.1 App Review 2.5.2

2.5.2 forbids apps from downloading or running code that adds or changes features. `.nns` stays clear because:

1. **Nothing in a file executes.** A reader maps keys to fields of existing Swift structs (`AmbientDashboardGroup`,
   `WidgetDesign`, `PlayerOption`). It's a lookup table, like the `.wbw` JSON it replaces.
2. **Files can only pick from what's compiled in.** Every block kind, rule condition, rule action, layout style
   and theme is a Swift enum case Apple reviewed. Unknown names are skipped or fall back to defaults (§1.5); they
   never turn into new behavior.
3. **No new capabilities, no bypassing tiers.** Imported layouts and rules go through the same `isLocked` /
   `RulePool` / `isThemeUnlocked` checks as hand-made ones.
4. **Community blocks stay Swift** reviewed through the app binary. A file can reference a block ID, never define
   one.

Rule of thumb for future kinds: if a proposed key would need the app to *interpret* something rather than *store*
it, it doesn't go in `.nns`.

---

## 6. Decisions needed from Noah

1. **One `.nns` with a kind section** (proposed) vs a separate extension per feature.
2. **Ambient layout packs as the first `.nns` use** (proposed), or wait for another feature.
3. **Multi-widget grouping**: "each `[widget]` starts a new widget" (proposed) vs an explicit wrapper section.
4. **Import always makes new widgets** (proposed) vs trying to reuse widgets the user already has.
5. **Player look**: include `accent`, or keep app theme out of `.nns` entirely.
