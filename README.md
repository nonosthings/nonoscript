# NonoScript

NonoScript is a small, human-readable text format and open-source Swift package for WidgetBlocks files (`.nnw` widgets and `.nnmm` music mood maps).

- **Specification:** [SPEC.md](SPEC.md)
- **License:** [Apache License 2.0](LICENSE)
- **Dependencies:** Foundation only (no UIKit, AppKit, or SwiftUI)

## Usage

Add `NonoScript` to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/nonosthings/nonoscript.git", branch: "main"),
]
```

### Reading and writing `.nnw` widgets

```swift
import NonoScript

let parsed = try NNWReader.parse(sourceText)
let widget = parsed.document

if parsed.isNewerVersion {
    print("Created with NonoScript v\(parsed.formatVersion)")
}
if parsed.unsupportedBlockCount > 0 {
    print("Skipped \(parsed.unsupportedBlockCount) unknown block(s)")
}

let exported = try NNWWriter.write(widget)
```

### Reading and writing `.nnmm` music mood files

```swift
import NonoScript

let parsed = try NNMMReader.parse(moodText)
let moodFile = parsed.document

if let current = moodFile.section(at: 95) {
    print("Current mood: \(current.mood.rawValue)")
}

let exported = NNMMWriter.write(moodFile)
```

## Samples

See [`Samples/`](Samples/) for example `.nnw` and `.nnmm` files covering minimal widgets, WidgetBlocks v27.2 blocks, Apple Watch complications, Live Activities, embedded assets, and music moods.
