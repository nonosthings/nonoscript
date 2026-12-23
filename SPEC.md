# NonoScript — Specification (v1)

> **Status:** v1 specification (updated for WidgetBlocks v27.2). Licensed under the [Apache License 2.0](LICENSE).

NonoScript is a small, human-readable text syntax for WidgetBlocks files. It is the *syntax*, the way JSON is a
syntax; each file type below is a NonoScript document with its own sections and keys.

| Extension | What it holds | Replaces | UTI |
|---|---|---|---|
| `.nnw` | One widget (blocks, background, rules, embedded images) | `.wbw`, `.ibw` | `com.nonosthings.widgetblocks.nnw` |
| `.nnmm` | One song's music mood sections | `.wbmm` | `com.nonosthings.widgetblocks.nnmm` |
| `.nns` | *Reserved* for future features (bundles and presets). Not registered until a feature uses it. | — | — |

**Compatibility promise:** the app keeps importing `.wbw`, `.ibw` and `.wbmm` forever. Only *export* moves to the
new formats. Storage inside the app, iCloud sync and the watch stay JSON; NonoScript is only for files people share
and edit.

---

## 1. Syntax

```
nonoscript: 1
# have fun exploring and modifying, friend - Noah :)

[widget]
name: "Morning"
size: small
background: solid #FFFFFF

[time]
x: 50
y: 40
size: 50
```

### 1.1 Lines

| Line | Meaning |
|---|---|
| empty | ignored |
| starts with `#` (after optional spaces) | comment, ignored. `#` **inside a value** (e.g. `color: #FF0000`) is not a comment. |
| `[name args…]` | starts a section |
| `key: value` | a property of the current section; the first `:` splits key from value |

- Encoding is UTF-8. Line endings `\n` or `\r\n`.
- Keys are lowercase kebab-case (`lyrics-button`). Matching is case-insensitive.
- Leading and trailing spaces around keys and values are trimmed.
- Same as `.wbmm`: `#` comments and `[section]` headers.

### 1.2 Header

The first non-comment, non-empty line must be `nonoscript: <version>` where `<version>` is a positive integer. This
spec is version `1`. A reader that sees a higher version still tries to read the file (unknown things are skipped,
see §1.5) and reports that the file came from a newer version so the app can notify the user.

### 1.3 Values

| Type | Written as | Examples |
|---|---|---|
| text | bare, or `"quoted"` when it has a leading/trailing space, `:`, `#` at the start, a line break, quotes, or is empty | `name: Morning`, `name: "Work: Today"`, `text: ""` |
| multi-line text | `"""` on its own line, lines, `"""` on its own line | see below |
| number | decimal, `.` separator | `18`, `12.5`, `-45` |
| yes/no | `yes` / `no` (`true` / `false` also accepted) | `controls: no` |
| color | `#RRGGBB` (also `#RGB`) | `#000000`, `#007AFF` |
| choice | one word from that key's list (case-insensitive) | `format: 24h` |
| date | `YYYY-MM-DD` or `YYYY-MM-DD HH:MM` (local time) | `2026-12-25`, `2026-12-25 18:00` |
| time | `HH:MM` (24-hour) | `18:30` |

Inside quoted text, `\"` is a quote, `\\` a backslash and `\n` a line break.

```
[note]
text: """
Groceries
Call mom
"""
```

### 1.4 Defaults

A writer **omits every key that equals its default**. A reader fills in the default for every missing key. That is
why a clock-only widget is ~10 lines instead of the ~60 fields `.wbw` repeats for every block. The defaults are the
ones listed in §3 and are part of the spec: changing a default later is a breaking change and needs a new
`nonoscript:` version.

### 1.5 Things a reader doesn't know

| Unknown thing | Reader does |
|---|---|
| block section (e.g. `[hologram]`) | skips the section and counts it → the app shows the "This widget is blocked (sorry 🥀)." alert |
| key | ignores it |
| choice value | uses that key's default |
| number out of range | clamps it to the range |

A file is only **invalid** (nothing imported) when the header is missing or malformed, there is no `[widget]`
section (in `.nnw`), or a line can't be parsed at all.

---

## 2. `.nnw` structure

Sections, in this order:

1. `[widget]` — exactly once.
2. One section per block, named by its block kind (§3.3). **Order = layering**: the first block is at the back.
3. `[rule]` sections (§3.4), optional.
4. `[live-activity]` (§3.5), only for Live Activity widgets.
5. `[watch]` (§3.6), only for Apple Watch widgets.
6. `[grid]` (§3.7), optional.
7. `[asset name type]` sections (§2.2), last.

### 2.1 Block labels

Any block may have `id: <label>` (letters, digits, `-`, `_`). Rules and `[watch]` refer to blocks by label. Writers
only add labels to blocks something refers to, as `b1`, `b2`, …. Labels are local to the file; the app assigns new
internal IDs on import.

### 2.2 Embedded images and drawings

```
[photo]
image: sunset

[asset sunset jpg]
/9j/4AAQSkZJRgABAQAAAQABAAD...
```

- `[asset <name> <type>]` where type is `jpg`, `png` or `drawing` (PencilKit data).
- The section body is base64; whitespace and line breaks inside it are ignored. Writers wrap at 76 characters.
- Blocks and the widget background refer to assets by name (`image:`, `drawing:`, `background-image:`).
- Same limits as `.wbw`: at most 24 assets, 10 MB decoded per asset, 50 MB total file size. The app renames assets
  to fresh UUIDs on import.

---

## 3. Field map

`JSON` is the current `WidgetDesign` / `DesignBlock` property the key maps to, so the converter is a lookup table.

### 3.1 `[widget]`

| Key | Type | Default | JSON | Notes |
|---|---|---|---|---|
| `name` | text | `My Widget` | `name` | |
| `note` | multi-line text | empty | `note` | |
| `size` | choice | `small` | `size` | |
| `background` | `<style> [<color>] [<color2>]` | `solid #FFFFFF` | `backgroundStyle`, `background`, `backgroundSecondaryColor` | |
| `background-image` | asset name | none | `backgroundPhotoName` | |
| `night-design` | UUID | none | `nightDesignId` | Device-local; ignored on another device if no widget has that ID |
| `shuffle` | `<minutes> <uuid>…` | none | `shuffle` (`minutes`, `designIds`) | Device-local; `minutes` clamped to ≥ 15 (default 60) |

`size`: `small`, `medium`, `large`, `extra-large-landscape`, `extra-large-portrait`, `lock-screen-small`,
`lock-screen-large`, `watch-circular`, `watch-rectangular`, `watch-corner`, `live-activity`.

`background` style: `solid`, `linear`, `radial`, `angular`, `photo`, `solar`, `weather`.
- `solid` takes one color (default `#FFFFFF`).
- `linear`, `radial`, and `angular` take two colors (defaults `#FFFFFF` and `#007AFF`).
- `photo`, `solar` and `weather` take no colors (e.g. `background: photo`, `background: solar`).

Examples: `background: solid #FFFFFF`, `background: linear #FF2D55 #5856D6`, `background: photo`, `background: solar`.

### 3.2 Keys every block can use

| Key | Type | Default | JSON | Notes |
|---|---|---|---|---|
| `id` | label | none | — | §2.1 |
| `x` | number 0–100 | `50` | `x` (0–1) | 0 = left, 100 = right, even in right-to-left languages |
| `y` | number 0–100 | `50` | `y` (0–1) | 0 = top |
| `size` | number | per kind, below | `fontSize` or `photoSize` | text size 8–96; photo/draw/shape/symbol 24–320 |
| `color` | color | `#000000` | `color` | |
| `font` | choice or `"system:<name>"` | `standard` | `font` | `standard`, `rounded`, `serif`, `monospaced`, `avenir`, `georgia`, `futura`, `courier`, `handwriting`, or `system:<FontName>` |
| `rotation` | number −180–180 | `0` | `rotation` | degrees |
| `hidden` | yes/no | `no` | `isHidden` | hides the block on the widget while keeping it in the editor |
| `letter-spacing` | number −0.1–0.6 | `0` | `letterSpacing` | extra space between letters, as a fraction of font size |
| `curve` | `<style> [amount\|corner]` | `straight` | `textCurve`, `textCurveAmount`, `textCorner` | `straight`, `arc-up [0.2–1.0]`, `arc-down [0.2–1.0]`, `corner [top-leading\|top-trailing\|bottom-leading\|bottom-trailing]` |
| `gradient` | color | none | `hasGradient` + `secondaryColor` | present = on |
| `outline` | `<width> <color>` | none | `hasOutline`, `outlineWidth`, `outlineColor` | e.g. `outline: 2 #FFFFFF` |
| `glow` | `<radius> <color>` | none | `hasGlow`, `glowRadius`, `glowColor` | e.g. `glow: 8 #007AFF` |

`size` default by block kind:
- `photo`, `draw`, `shape` → `96`
- `symbol` → `64`
- `small-calendar` → `10`
- `calendar`, `reminders`, `battery`, `health`, `music`, `community`, `rss`, `music-suggestions`, `daily-content`, `world-clocks`, `homekit`, `contact` → `14`
- everything else (`time`, `date`, `note`, `countdown`, `link`, `app`, `weather`, `variable`, `location`) → `18`

`curve` defaults when the second argument is omitted:
- `arc-up` / `arc-down` → amount `0.6` (clamped to `0.2–1.0`). Writers omit the amount when it equals `0.6`.
- `corner` → `top-leading`. Writers omit the corner when it equals `top-leading`.

> **Note on defaults:** in the app, a new block gets its per-kind size, while the JSON *decoder*'s fallback is 18
> for every kind. The `.nnw` reader uses the per-kind default above so files round-trip with exact sizes.

### 3.3 Block sections

The section name is the block kind. Keys not listed for a kind are still read and kept (harmless), but writers
only write the keys that kind uses.

| Section | JSON `kind` | Keys (besides §3.2) |
|---|---|---|
| `[time]` | `time` | `format`, `period`, `stacked`, `analog`, `seconds`, `face`, `zone` |
| `[date]` | `date` | `format`, `zone` |
| `[note]` | `note` | `text` |
| `[photo]` | `photo` | `image`, `image-playground` |
| `[draw]` | `draw` | `drawing` |
| `[shape]` | `shape` | `shape` |
| `[calendar]` | `calendarEvents` | `count` |
| `[small-calendar]` | `smallCalendar` | — |
| `[reminders]` | `reminders` | `count` |
| `[countdown]` | `timeSinceUntil` | `date`, `label` |
| `[link]` | `link` | `text`, `url` |
| `[app]` | `appLauncher` | `app`, `text`, `url`, `show-label` |
| `[battery]` | `battery` | `device`, `display` |
| `[health]` | `health` | `metric`, `display`, `metrics` |
| `[sun-times]` | `sunTimes` | `display` (compact for both, sunrise or sunset), `provider`, `place` |
| `[weather]` | `weather` | `display`, `provider`, `unit`, `place` |
| `[music]` | `music` | `layout`, `artwork`, `artwork-only`, `waveform`, `card`, `explicit`, `controls`, `format-badge`, `remote`, `lyrics-button`, `sync-background` |
| `[music-suggestions]` | `musicSuggestions` | `count` |
| `[rss]` | `rss` | `url`, `count` |
| `[community]` | `community` | `block`, `prop` (repeatable) |
| `[variable]` | `variable` | `name`, `text`, `label` |
| `[daily-content]` | `dailyContent` | `kind` |
| `[world-clocks]` | `worldClocks` | `zones`, `format`, `period`, `faces`, `seconds`, `face` |
| `[homekit]` | `homeKit` | — (the accessory is never written, so the block asks to be set up again after import) |
| `[contact]` | `contact` | `action` |
| `[symbol]` | `sfSymbol` | `symbol`, `weight`, `rendering` |
| `[moon]` | `moonPhase` | `display` (compact for icon and phase name, icon, name, or illumination for icon and lit percent). The reader computes the phase from the current date. |
| `[location]` | `location` | `show-region` |

| Key | Type | Default | JSON | Values |
|---|---|---|---|---|
| `text` | text / multi-line | empty | `text` | note content, link label, custom app label, or variable placeholder |
| `format` (time / world-clocks) | choice | `system` | `timeFormat` | `system`, `12h`, `24h` |
| `period` (time / world-clocks) | choice | `standard` | `timePeriodFormat` | `standard` (PM), `letter` (P), `none` |
| `analog` | yes/no | `no` | `timeIsAnalog` | Analog face takes precedence over stacked digits. |
| `seconds` | yes/no | `no` | `timeShowsSeconds` | Second hand on an analog face, or `:SS` on a digital time. On `[world-clocks]`, the same for every city. |
| `face` | choice | `outline` | `analogClockStyle` | `outline`, `numbers`, `ticks`, `cardinal`. Used by analog time and by world clocks when `faces: yes`. |
| `dial-color`, `marker-color`, `hour-color`, `minute-color`, `second-color` | color | automatic | `clockPalette` | Optional analog dial, markings and individual hands on `[time]` and `[world-clocks]`. |
| `faces` | yes/no | `no` | `worldClocksShowFaces` | `[world-clocks]` only. Dials instead of the text list. |
| `stacked` | yes/no | `no` | `timeIsStacked` | |
| `format` (date) | choice | `abbreviated` | `dateFormat` | `abbreviated`, `numeric`, `long`, `weekday`, `complete`, `month-day` |
| `zone` | text | device zone | `timeZoneIdentifier` | IANA name, e.g. `Europe/Paris` |
| `zones` | comma-separated text | empty (app default: NY, London, Tokyo) | `worldClockTimeZoneIdentifiers` | up to 4 IANA names, e.g. `America/New_York, Europe/London, Asia/Tokyo` |
| `image` | asset name | none | `photoName` | |
| `image-playground` | yes/no | no | Image Playground block | Only for `[photo]`. Older readers display the image as a regular photo. |
| `drawing` | asset name | none | `drawingName` | |
| `shape` | choice | `circle` | `shapeType` | `circle`, `square` (JSON `rectangle`), `rounded` (JSON `roundedRectangle`), `capsule`, `star`, `heart` |
| `count` | number 1–5 | `3` | `itemCount` | |
| `date` (countdown) | date | today, 00:00 | `targetDate` | |
| `label` | text | empty | `countLabel` | countdown label or variable caption |
| `name` (variable) | text | empty | `variableName` | name of the `VariableStore` variable |
| `kind` (daily-content) | choice | `quote` | `dailyContentKind` | `quote`, `word`, `bible-verse` |
| `show-region` | yes/no | `yes` | `locationShowsRegion` | |
| `url` | text | empty | `urlString` | |
| `app` | choice | `messages` | `appLauncherPreset` | `messages`, `mail`, `safari`, `music`, `spotify`, `maps`, `calendar`, `reminders`, `notes`, `photos`, `camera`, `settings`, `custom` (uses `url`) |
| `show-label` | yes/no | `yes` | `appLauncherShowsLabel` | |
| `device` | choice | `this-device` | `batteryDevice` | `this-device`, `airpods`, `watch`, `case` |
| `display` (battery) | choice | `compact` | `batteryDisplayMode` | `compact`, `percent`, `icon` |
| `metric` | choice | `steps` | `healthMetric` | `steps`, `active-energy`, `distance`, `flights`, `exercise`, `stand`, `heart-rate`, `resting-heart-rate`, `sleep`, `water`, `mindful` |
| `display` (health) | choice | `compact` | `healthDisplayStyle` | `compact`, `stacked`, `number`, `list` |
| `metrics` | comma-separated choices | empty (app default: steps, active-energy, distance) | `healthListMetrics` | up to 4 `metric` values, shown as rows by `display: list`; unknown values are skipped |
| `action` (contact) | choice | `message` | `contactAction` | `message`, `call`. The person (name, number, photo) is never written, so shared files don't carry it; the block asks to be set up again after import. |
| `symbol` | text | `star.fill` | `symbolName` | an SF Symbol name: lowercase letters, digits and dots (`heart.fill`, `1.circle`). Anything else reads as `star.fill`. An app that doesn't have the symbol (an older OS) draws `questionmark.square.dashed` and keeps the name. |
| `weight` | choice | `regular` | `symbolWeight` | `ultralight`, `thin`, `light`, `regular`, `medium`, `semibold`, `bold`, `heavy`, `black` |
| `rendering` | `<mode> [<color>]` | `monochrome` | `symbolRendering` (+ `secondaryColor` for `palette`) | `monochrome`, `hierarchical`, `palette #RRGGBB` (second color; `color` is the first), `multicolor` (the symbol's own colors where it has them) |
| `display` (weather) | choice | `compact` | `weatherDisplayMode` | `compact`, `detailed`, `icon`, `temperature`, `conditions` |
| `provider` | choice | `default` | `weatherProviderSelection` | `default`, `weatherkit`, `weather-gov` |
| `unit` | choice | `system` | `temperatureUnit` | `system`, `f`, `c` |
| `place` | `"<name>" <lat> <lon>` | current location | `weatherPlace` | e.g. `place: "Tokyo" 35.68 139.69` |
| `layout` | choice | `horizontal` | `musicLayout` | `horizontal`, `vertical` |
| `artwork` | choice | `rounded` | `musicArtworkShape` | `rounded`, `circle`, `square` |
| `artwork-only` | yes/no | `no` | `musicArtworkOnly` | |
| `waveform` | choice | `artwork` | `musicShowsWaveform` + `musicWaveformStyle` | `off`, `artwork`, `block-color`, `classic-pink` |
| `card` | `<style> [<color>]` | `none` | `musicCardBackground` + `musicCardColor` | `none`, `material`, `subtle`, `solid #RRGGBB` |
| `explicit` | choice | `none` | `musicExplicitBadge` | `none`, `short`, `full` |
| `controls` | yes/no | `yes` | `musicShowsPlaybackControls` | |
| `format-badge` | yes/no | `no` | `musicShowsAudioFormatBadge` | |
| `remote` | yes/no | `no` | `musicRemote` | Uses the paired player. Pairing credentials stay on the device. |
| `lyrics-button` | yes/no | `yes` | `musicShowsLyricsButton` | |
| `sync-background` | yes/no | `no` | `musicSyncsWidgetBackground` | |
| `block` (community) | text | `dailyQuote` | `communityBlockId` | community block ID |
| `prop` (community, repeatable) | `<key> <value>` | none | `communityProperties` | e.g. `prop: unit metric`, `prop: title "My Feed"` |

### 3.4 `[rule]`

```
[rule]
when: after 18:00
when: battery below 20
match: all
do: change-color b1 #FF3B30
```

| Key | Default | JSON |
|---|---|---|
| `enabled` | `yes` | `isEnabled` |
| `when` (repeatable; first is the main condition, the rest are extra conditions) | `after 18:00` | `condition` + fields, `extraConditions` |
| `match` | `all` | `matchMode` (`all`, `any`) |
| `do` | `change-background #000000` | `action` + fields |

`when` forms:

| Written | JSON `RuleConditionKind` |
|---|---|
| `after HH:MM` / `before HH:MM` | `timeAfter` / `timeBefore` (+ `triggerHour`, `triggerMinute`) |
| `battery below <n>` | `batteryBelow` (+ `batteryThreshold`, clamped 1–100, default 20) |
| `charging` | `isCharging` |
| `weather <clear\|cloudy\|rain\|snow\|storm\|fog\|windy>` | `weatherCondition` (+ `weatherCategory`) |
| `alert <any\|tornado\|thunderstorm\|flood\|winter\|heat\|wind\|fire\|hurricane>` | `weatherAlert` (+ `alertFilter`) |
| `temperature <below\|at-or-below\|equal\|at-or-above\|above> <n> <f\|c>` | `temperature` (+ comparison, threshold, unit) |

`do` forms:

| Written | JSON `RuleActionKind` |
|---|---|
| `hide <block>` | `hideBlock` |
| `change-color <block> <color>` | `changeBlockColor` |
| `change-text <block> "<text>"` | `changeBlockText` |
| `change-background <color>` | `changeWidgetBackground` |
| `switch-widget <uuid>` | `switchWidget` — only meaningful on the device that made the file; readers keep the rule but it does nothing if no widget has that ID |

### 3.5 `[live-activity]`

```
[live-activity]
leading: symbol star.fill #FFFFFF
trailing: countdown 2026-12-25 #FFFFFF
```

| Key | Default | JSON |
|---|---|---|
| `leading` | `symbol star.fill #FFFFFF` | `liveActivity.leading` |
| `trailing` | `none` | `liveActivity.trailing` |

Item forms (color defaults to `#FFFFFF` when omitted):
- `none`
- `symbol <sf-symbol> [<color>]`
- `text "<text>" [<color>]`
- `countdown <date> [<color>]`
- `temperature [<color>]`
- `weather-icon [<color>]`

### 3.6 `[watch]`

| Key | Default | JSON | Values |
|---|---|---|---|
| `layout` | none | `watchLayout` | `circular-image`, `closed-gauge`, `open-gauge`, `circular-stack`, `circular-curved-text`, `corner-image`, `corner-text-image`, `corner-gauge`, `rectangular-body`, `rectangular-gauge`, `rectangular-image` |
| `source` | none | `watchSource.blockID` | block label |
| `source-span` | `minute` | `watchSource.timeSpan` | `minute`, `hour` |
| `hide-source` | none (layout default) | `watchSource.hidesSourceBlock` | `yes`, `no` |
| `slots` | none | `watchCornerSlots` / `watchCircularSlots` | `yes`, `no` |

### 3.7 `[grid]`

Rows and columns on the widget's background, with fills for single cells, drawn behind the blocks. Blocks stay
freely placed. Sizes without their own background (Lock Screen, watch faces) ignore it.

```
[grid]
columns: 3
rows: 2
spacing: 4
corners: 8
cell: 1 1 color #FF2D55
cell: 3 2 gradient #FF2D55 #5856D6
cell: 2 1 photo cell1
```

| Key | Default | JSON | Notes |
|---|---|---|---|
| `columns` | `2` | `layoutGrid.columns` | 1–4, clamped |
| `rows` | `2` | `layoutGrid.rows` | 1–4, clamped |
| `spacing` | `0` | `layoutGrid.spacing` | Points at the widget's own size, between cells and around them; 0–12 |
| `corners` | `0` | `layoutGrid.cornerRadius` | Each cell's corner radius in points; 0–16 |
| `cell` | none | `layoutGrid.fills[]` | Repeatable: `<column> <row> <fill>`, counting from 1 at the top left |

Fills: `color <color>` (default `#007AFF`), `gradient <color> <color2>` (defaults `#007AFF` `#FFFFFF`, top left to
bottom right), `photo <asset name>` (an `[asset name image]` section). A reader skips cells outside the grid, fills it
doesn't know and malformed lines; when a cell repeats, the last line wins.

---

## 4. Full example

```
nonoscript: 1
# have fun exploring and modifying, friend - Noah :)

[widget]
name: Morning
size: medium
background: linear #1C1C3A #3A2D6B

[time]
id: b1
x: 30
y: 40
size: 44
color: #FFFFFF
font: rounded
period: none

[weather]
x: 75
y: 40
display: detailed
color: #FFFFFF

[music]
x: 50
y: 80
waveform: block-color
lyrics-button: no

[rule]
when: after 21:00
do: change-color b1 #FF9F0A
```

The same widget as `.wbw` JSON is roughly 6 KB (about 2 KB per block); this is under 400 bytes.

---

## 5. `.nnmm`

`.nnmm` is the `.wbmm` Music Mood format with the `nonoscript: 1` header added:

```
nonoscript: 1
title: Euphoria
artist: Kendrick Lamar
bpm: 130

[calm 0:00-1:30]
[hype 1:31-4:50 lightest]
[intense 4:51-6:23 darkest]
```

### 5.1 Metadata keys

| Key | Required | Format |
|---|---|---|
| `title` | yes | single title (`title: Euphoria`) or multiple names for the same recording (`title: [Euphoria], [Euphoria (Deluxe Edition)]`) |
| `artist` | yes | non-empty text |
| `isrc` | no | recording ISRC, normalized to uppercase |
| `bpm` | no | number in `20–300` (out-of-range values are ignored) |

### 5.2 Mood sections

Each section has the form `[<mood> <start>-<end> [<hint>]]`, where `<start>` and `<end>` are `m:ss` or `h:mm:ss`
timestamps with `end > start`. Multiple sections may appear on the same line (e.g.
`[neutral 0:00-1:30] [anger 1:31-2:00]`). Sections are sorted by `start` time on read.

- **Moods (14):** `neutral`, `calm`, `chill`, `happy`, `dreamy`, `romantic`, `nostalgic`, `ethereal`, `sad`, `hype`,
  `triumphant`, `anger`, `intense`, `dark`.
- **Hints (4):** `dominant`, `lightest`, `darkest`, `vivid`.

### 5.3 Forward compatibility

- **Unknown mood:** skipped and counted (`skippedSectionCount`) rather than failing the whole file, so newer moods
  can be added in future versions without breaking older readers.
- **Unknown hint:** ignored (treated as no hint).
- **Malformed section** (bad bracket syntax, bad timestamp, or `end <= start`): invalid file.

---

## 6. Open-source package

- Swift package `NonoScript`, licensed under **Apache 2.0** (`LICENSE`), with zero dependency on WidgetBlocks or UI
  frameworks (Foundation only).
- Contents: tokenizer, `NNWDocument` / `NNMMDocument` models, reader, writer, this spec, sample files, and unit
  tests.
- WidgetBlocks depends on the same package and adds only the mapping to `WidgetDesign` / `MusicMoodFile` (the
  tables in §3 and §5), so the public parser and the app's parser stay in sync.
- Tests verify: every block kind and choice value round-trips cleanly, defaults are omitted on write, sample files
  parse, forward-compatibility rules hold, and fuzzed/malformed input never crashes.

---

## 7. Design Decisions (v1)

1. **Key names:** lowercase kebab-case as specified in §3.
2. **Coordinates:** `x` and `y` use `0–100` (mapped to `0–1` in `DesignBlock`).
3. **Unknown moods in `.nnmm`:** skip unknown mood sections and report the skipped count (forward-compatible).
4. **License:** Apache 2.0.
5. **Extensions:** `.nnw` and `.nnmm` finalized; `.nns` reserved for future bundle/preset features.
