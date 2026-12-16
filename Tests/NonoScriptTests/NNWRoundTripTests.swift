import Foundation
import Testing
@testable import NonoScript

@Suite("NNW Round-Trip & Spec Compliance")
struct NNWRoundTripTests {
    @Test("A grid's size, spacing and filled cells round-trip; bad cells are skipped")
    func gridRoundTrip() throws {
        let grid = NNWGrid(columns: 3, rows: 2, spacing: 4, corners: 8, cells: [
            NNWGridCell(column: 0, row: 0, fill: .color(NonoScriptColor(red: 255, green: 45, blue: 85))),
            NNWGridCell(column: 2, row: 1, fill: .gradient(.blueAccent, .white)),
            NNWGridCell(column: 1, row: 0, fill: .photo(asset: "cell1")),
        ])
        let text = try NNWWriter.write(NNWDocument(grid: grid))
        #expect(text.contains("[grid]"))
        #expect(text.contains("cell: 1 1 color #FF2D55"))
        #expect(text.contains("cell: 3 2 gradient #007AFF #FFFFFF"))
        let parsed = try NNWReader.parse(text).document.grid
        #expect(parsed?.columns == 3)
        #expect(parsed?.rows == 2)
        #expect(parsed?.spacing == 4)
        #expect(parsed?.corners == 8)
        #expect(Set(parsed?.cells ?? []) == Set(grid.cells))
        #expect(try NNWReader.parse(try NNWWriter.write(NNWDocument())).document.grid == nil)

        let messy = """
        nonoscript: 1

        [widget]
        name: Grid

        [grid]
        columns: 9
        rows: 0
        spacing: 99
        cell: 1 1 color #000000
        cell: 1 1 color #FFFFFF
        cell: 5 1 color #FFFFFF
        cell: 2 1 sparkles
        cell: x 1 color #FFFFFF
        """
        let lenient = try NNWReader.parse(messy).document.grid
        #expect(lenient?.columns == 4)
        #expect(lenient?.rows == 1)
        #expect(lenient?.spacing == 12)
        #expect(lenient?.cells == [NNWGridCell(column: 0, row: 0, fill: .color(.white))])
    }

    @Test("Image Playground preserves its editor with or without an image")
    func imagePlaygroundPhotos() throws {
        for asset in [nil, "art"] as [String?] {
            var block = NNWBlock(kind: .photo, image: asset)
            let plain = try NNWWriter.write(NNWDocument(blocks: [block]))
            #expect(!plain.contains("image-playground"))
            #expect(try NNWReader.parse(plain).document.blocks.first?.imagePlayground == false)

            block.imagePlayground = true
            let text = try NNWWriter.write(NNWDocument(blocks: [block]))
            #expect(text.contains("[photo]"))
            #expect(text.contains("image-playground: yes"))
            let restored = try #require(NNWReader.parse(text).document.blocks.first)
            #expect(restored.imagePlayground)
            #expect(restored.image == asset)
        }
    }

    @Test("Every block kind round-trips with per-kind default sizes and kind-specific properties")
    func allBlockKindsRoundTrip() throws {
        var blocks: [NNWBlock] = []

        for (index, kind) in NNWBlockKind.allCases.enumerated() {
            var block = NNWBlock(kind: kind)
            block.id = "b\(index + 1)"
            block.x = Double((index * 7) % 100)
            block.y = Double((index * 11) % 100)
            block.color = NonoScriptColor(red: 240, green: 245, blue: 255)
            block.font = index.isMultiple(of: 2) ? .rounded : .system("AvenirNext-DemiBold")
            block.rotation = Double((index * 15) % 180) - 90
            block.isHidden = index == 3
            block.letterSpacing = 0.12
            block.curve = switch index % 4 {
            case 0: .straight
            case 1: .arcUp(amount: 0.75)
            case 2: .arcDown(amount: 0.4)
            default: .corner(.bottomTrailing)
            }
            block.gradient = NonoScriptColor(red: 88, green: 86, blue: 214)
            block.outline = NNWOutline(width: 2.5, color: .white)
            block.glow = NNWGlow(radius: 10, color: .blueAccent)

            // Populate kind-specific fields.
            switch kind {
            case .time:
                block.timeFormat = .twentyFourHour
                block.timePeriod = .none
                block.timeIsStacked = true
                block.timeIsAnalog = true
                block.timeShowsSeconds = true
                block.analogFace = .numbers
                block.dialColor = .black
                block.markersColor = .white
                block.hourHandColor = .blueAccent
                block.minuteHandColor = .white
                block.secondHandColor = .black
                block.timeZone = "Europe/Paris"
            case .date:
                block.dateFormat = .monthDay
                block.timeZone = "Asia/Tokyo"
            case .note:
                block.text = "Line 1\nLine 2"
            case .photo:
                block.image = "sunset"
                block.size = 128
            case .draw:
                block.drawing = "sketch1"
                block.size = 180
            case .shape:
                block.shape = .star
                block.size = 64
            case .calendar:
                block.itemCount = 5
            case .smallCalendar:
                block.size = 12
            case .reminders:
                block.itemCount = 2
            case .countdown:
                block.countdownDate = NonoScriptDate(year: 2026, month: 12, day: 25, hour: 9, minute: 30)
                block.label = "Holidays"
            case .link:
                block.text = "Docs"
                block.url = "https://example.com/docs"
            case .app:
                block.appPreset = .custom
                block.text = "Launch"
                block.url = "shortcuts://run-shortcut?name=Morning"
                block.appShowsLabel = false
            case .battery:
                block.batteryDevice = .airpods
                block.batteryDisplay = .percent
            case .health:
                block.healthMetric = .activeEnergy
                block.healthDisplay = .stacked
            case .weather, .sunTimes:
                block.weatherDisplay = kind == .weather ? .detailed : .sunset
                block.weatherProvider = .weatherKit
                block.temperatureUnit = .celsius
                block.weatherPlace = NNWWeatherPlace(name: "San Francisco", latitude: 37.7749, longitude: -122.4194)
            case .music:
                block.musicLayout = .vertical
                block.musicArtworkShape = .circle
                block.musicArtworkOnly = true
                block.musicWaveform = .classicPink
                block.musicCard = .solid(NonoScriptColor(red: 28, green: 28, blue: 30))
                block.musicExplicitBadge = .full
                block.musicControls = false
                block.musicFormatBadge = true
                block.musicRemote = true
                block.musicLyricsButton = false
                block.musicSyncBackground = true
            case .musicSuggestions:
                block.itemCount = 4
            case .rss:
                block.url = "https://example.com/feed.xml"
                block.itemCount = 4
            case .community:
                block.communityBlockID = "customTicker"
                block.communityProperties = [
                    "symbol": "AAPL",
                    "title": "Market Watch: Live",
                    "refresh": "5m",
                ]
            case .variable:
                block.variableName = "water"
                block.text = "0"
                block.label = "Glasses"
            case .dailyContent:
                block.dailyContentKind = .bibleVerse
            case .worldClocks:
                block.worldClockZones = ["America/New_York", "Europe/London", "Asia/Tokyo"]
                block.timeFormat = .twelveHour
                block.timePeriod = .letter
                block.worldClocksShowFaces = true
                block.timeShowsSeconds = true
                block.analogFace = .cardinal
                block.hourHandColor = .white
            case .location:
                block.locationShowsRegion = false
            case .homeKit:
                break
            case .contact:
                block.contactAction = .call
            case .symbol:
                block.symbolName = "heart.circle.fill"
                block.symbolWeight = .bold
                block.symbolRendering = .palette
                block.symbolSecondary = NonoScriptColor(red: 255, green: 45, blue: 85)
            case .moon:
                block.moonDisplay = .illumination
            }

            blocks.append(block)
        }

        let nightID = UUID()
        let shuffleIDs = [UUID(), UUID()]
        let switchID = UUID()

        let rules: [NNWRule] = [
            NNWRule(
                isEnabled: true,
                conditions: [
                    .timeAfter(NonoScriptTime(hour: 21, minute: 30)),
                    .batteryBelow(25),
                    .charging,
                    .weather(.storm),
                    .alert(.tornado),
                    .temperature(comparison: .atOrBelow, threshold: 32, unit: .fahrenheit),
                ],
                match: .any,
                action: .changeColor(blockID: "b1", color: NonoScriptColor(red: 255, green: 59, blue: 48))
            ),
            NNWRule(
                isEnabled: false,
                conditions: [.timeBefore(NonoScriptTime(hour: 7, minute: 0))],
                match: .all,
                action: .changeText(blockID: "b3", text: "Good morning: rise & shine")
            ),
            NNWRule(
                isEnabled: true,
                conditions: [.temperature(comparison: .above, threshold: 30, unit: .celsius)],
                match: .all,
                action: .hide(blockID: "b2")
            ),
            NNWRule(
                isEnabled: true,
                conditions: [.weather(.clear)],
                match: .all,
                action: .switchWidget(widgetID: switchID)
            ),
        ]

        let doc = NNWDocument(
            widget: NNWWidget(
                name: "Everything Widget",
                note: "Line A\nLine B",
                size: .extraLargePortrait,
                background: .solar,
                backgroundImage: "sunset",
                nightDesignID: nightID,
                shuffle: NNWShuffle(minutes: 180, designIDs: shuffleIDs)
            ),
            blocks: blocks,
            rules: rules,
            liveActivity: NNWLiveActivity(
                leading: .text("FLT 42", color: NonoScriptColor(red: 10, green: 132, blue: 255)),
                trailing: .countdown(NonoScriptDate(year: 2026, month: 12, day: 25, hour: 18, minute: 0), color: .white)
            ),
            watch: NNWWatch(
                layout: .cornerGauge,
                sourceBlockID: "b1",
                sourceSpan: .hour,
                hideSource: true,
                slots: true
            ),
            assets: [
                NNWAsset(name: "sunset", type: .jpg, data: Data(repeating: 0xAB, count: 120)),
                NNWAsset(name: "sketch1", type: .drawing, data: Data([1, 2, 3, 4, 5, 6, 7, 8])),
            ]
        )

        let text = try NNWWriter.write(doc)
        #expect(text.contains(NonoScript.signatureComment))
        let reparsed = try NNWReader.parse(text)
        #expect(reparsed.formatVersion == 1)
        #expect(!reparsed.isNewerVersion)
        #expect(reparsed.unsupportedBlockCount == 0)
        #expect(reparsed.document == doc)
    }

    @Test("Every enum choice round-trips cleanly")
    func allEnumChoicesRoundTrip() throws {
        // Sizes & backgrounds
        for size in NNWSize.allCases {
            let doc = NNWDocument(widget: NNWWidget(size: size))
            let parsed = try NNWReader.parse(try NNWWriter.write(doc)).document
            #expect(parsed.widget.size == size)
        }

        let backgrounds: [NNWBackground] = [
            .solid(.white),
            .solid(NonoScriptColor(red: 28, green: 28, blue: 58)),
            .linear(NonoScriptColor(red: 255, green: 45, blue: 85), NonoScriptColor(red: 88, green: 86, blue: 214)),
            .radial(.black, .blueAccent),
            .angular(NonoScriptColor(red: 255, green: 159, blue: 10), NonoScriptColor(red: 48, green: 209, blue: 88)),
            .photo,
            .solar,
            .weather,
        ]
        for bg in backgrounds {
            let doc = NNWDocument(widget: NNWWidget(background: bg))
            let parsed = try NNWReader.parse(try NNWWriter.write(doc)).document
            #expect(parsed.widget.background == bg)
        }

        // Fonts
        for font in NNWFont.builtInCases + [.system("Helvetica Neue"), .system("SFMono-Bold")] {
            var block = NNWBlock(kind: .note)
            block.font = font
            let doc = NNWDocument(blocks: [block])
            let parsed = try NNWReader.parse(try NNWWriter.write(doc)).document
            #expect(parsed.blocks[0].font == font)
        }

        // Text curves & corners
        let curves: [NNWTextCurve] = [
            .straight,
            .arcUp(amount: 0.6),
            .arcUp(amount: 0.9),
            .arcDown(amount: 0.6),
            .arcDown(amount: 0.25),
        ] + NNWTextCorner.allCases.map { .corner($0) }
        for curve in curves {
            var block = NNWBlock(kind: .note)
            block.curve = curve
            let doc = NNWDocument(blocks: [block])
            let parsed = try NNWReader.parse(try NNWWriter.write(doc)).document
            #expect(parsed.blocks[0].curve == curve)
        }

        // Shapes
        for shape in NNWShape.allCases {
            var block = NNWBlock(kind: .shape)
            block.shape = shape
            let parsed = try NNWReader.parse(try NNWWriter.write(NNWDocument(blocks: [block]))).document
            #expect(parsed.blocks[0].shape == shape)
        }

        // Date formats, time formats, periods
        for format in NNWDateFormat.allCases {
            var block = NNWBlock(kind: .date)
            block.dateFormat = format
            let parsed = try NNWReader.parse(try NNWWriter.write(NNWDocument(blocks: [block]))).document
            #expect(parsed.blocks[0].dateFormat == format)
        }
        for format in NNWTimeFormat.allCases {
            for period in NNWTimePeriod.allCases {
                var block = NNWBlock(kind: .time)
                block.timeFormat = format
                block.timePeriod = period
                let parsed = try NNWReader.parse(try NNWWriter.write(NNWDocument(blocks: [block]))).document
                #expect(parsed.blocks[0].timeFormat == format)
                #expect(parsed.blocks[0].timePeriod == period)
            }
        }

        // App presets, Battery, Health, Weather, Music, Daily Content, Watch, Live Activity
        for preset in NNWAppPreset.allCases {
            var block = NNWBlock(kind: .app)
            block.appPreset = preset
            let parsed = try NNWReader.parse(try NNWWriter.write(NNWDocument(blocks: [block]))).document
            #expect(parsed.blocks[0].appPreset == preset)
        }
        for device in NNWBatteryDevice.allCases {
            for display in NNWBatteryDisplay.allCases {
                var block = NNWBlock(kind: .battery)
                block.batteryDevice = device
                block.batteryDisplay = display
                let parsed = try NNWReader.parse(try NNWWriter.write(NNWDocument(blocks: [block]))).document
                #expect(parsed.blocks[0].batteryDevice == device)
                #expect(parsed.blocks[0].batteryDisplay == display)
            }
        }
        for display in NNWMoonDisplay.allCases {
            var block = NNWBlock(kind: .moon)
            block.moonDisplay = display
            let text = try NNWWriter.write(NNWDocument(blocks: [block]))
            #expect(text.contains("[moon]"))
            let parsed = try NNWReader.parse(text).document
            #expect(parsed.blocks[0].kind == .moon)
            #expect(parsed.blocks[0].moonDisplay == display)
            #expect(parsed.blocks[0].size == 18)
        }
        for metric in NNWHealthMetric.allCases {
            for display in NNWHealthDisplay.allCases {
                var block = NNWBlock(kind: .health)
                block.healthMetric = metric
                block.healthDisplay = display
                let parsed = try NNWReader.parse(try NNWWriter.write(NNWDocument(blocks: [block]))).document
                #expect(parsed.blocks[0].healthMetric == metric)
                #expect(parsed.blocks[0].healthDisplay == display)
            }
        }
        do {
            var block = NNWBlock(kind: .health)
            block.healthDisplay = .list
            block.healthMetrics = [.heartRate, .sleep, .water, .stand]
            let parsed = try NNWReader.parse(try NNWWriter.write(NNWDocument(blocks: [block]))).document
            #expect(parsed.blocks[0].healthMetrics == [.heartRate, .sleep, .water, .stand])
        }
        for action in NNWContactAction.allCases {
            var block = NNWBlock(kind: .contact)
            block.contactAction = action
            let parsed = try NNWReader.parse(try NNWWriter.write(NNWDocument(blocks: [block]))).document
            #expect(parsed.blocks[0].kind == .contact)
            #expect(parsed.blocks[0].contactAction == action)
        }
        for weight in NNWSymbolWeight.allCases {
            for rendering in NNWSymbolRendering.allCases {
                var block = NNWBlock(kind: .symbol)
                block.symbolName = "cloud.sun.rain.fill"
                block.symbolWeight = weight
                block.symbolRendering = rendering
                block.symbolSecondary = rendering == .palette ? NonoScriptColor(red: 0, green: 122, blue: 255) : nil
                let parsed = try NNWReader.parse(try NNWWriter.write(NNWDocument(blocks: [block]))).document
                #expect(parsed.blocks[0] == block)
            }
        }
        do {
            // Not a symbol name: falls back to the default instead of keeping arbitrary text.
            let plain = try NNWWriter.write(NNWDocument(blocks: [NNWBlock(kind: .symbol)]))
            let text = plain.replacingOccurrences(of: "[symbol]", with: "[symbol]\nsymbol: \"rm -rf /\"\nsize: 500")
            let parsed = try NNWReader.parse(text).document
            #expect(parsed.blocks[0].symbolName == NNWBlock.defaultSymbolName)
            #expect(parsed.blocks[0].size <= 320)
            let defaults = try NNWReader.parse(plain).document.blocks[0]
            #expect(defaults.size == 64)
            #expect(defaults.symbolRendering == .monochrome)
        }
        for display in [NNWWeatherDisplay.compact, .sunrise, .sunset] {
            var block = NNWBlock(kind: .sunTimes)
            block.weatherDisplay = display
            block.weatherProvider = .weatherKit
            block.weatherPlace = NNWWeatherPlace(name: "Tokyo", latitude: 35.68, longitude: 139.69)
            let document = NNWDocument(widget: NNWWidget(background: .weather), blocks: [block])
            let parsed = try NNWReader.parse(try NNWWriter.write(document)).document
            #expect(parsed.widget.background == .weather)
            #expect(parsed.blocks.first == block)
        }
        for display in NNWWeatherDisplay.allCases {
            for provider in NNWWeatherProvider.allCases {
                for unit in NNWTemperatureUnit.allCases {
                    var block = NNWBlock(kind: .weather)
                    block.weatherDisplay = display
                    block.weatherProvider = provider
                    block.temperatureUnit = unit
                    let parsed = try NNWReader.parse(try NNWWriter.write(NNWDocument(blocks: [block]))).document
                    #expect(parsed.blocks[0].weatherDisplay == display)
                    #expect(parsed.blocks[0].weatherProvider == provider)
                    #expect(parsed.blocks[0].temperatureUnit == unit)
                }
            }
        }
        let cards: [NNWMusicCard] = [.none, .material, .subtle, .solid(.black), .solid(.blueAccent)]
        for layout in NNWMusicLayout.allCases {
            for artwork in NNWMusicArtworkShape.allCases {
                for waveform in NNWMusicWaveform.allCases {
                    var block = NNWBlock(kind: .music)
                    block.musicLayout = layout
                    block.musicArtworkShape = artwork
                    block.musicWaveform = waveform
                    let parsed = try NNWReader.parse(try NNWWriter.write(NNWDocument(blocks: [block]))).document
                    #expect(parsed.blocks[0].musicLayout == layout)
                    #expect(parsed.blocks[0].musicArtworkShape == artwork)
                    #expect(parsed.blocks[0].musicWaveform == waveform)
                }
            }
        }
        for card in cards {
            for badge in NNWMusicExplicitBadge.allCases {
                var block = NNWBlock(kind: .music)
                block.musicCard = card
                block.musicExplicitBadge = badge
                let parsed = try NNWReader.parse(try NNWWriter.write(NNWDocument(blocks: [block]))).document
                #expect(parsed.blocks[0].musicCard == card)
                #expect(parsed.blocks[0].musicExplicitBadge == badge)
            }
        }
        for dailyKind in NNWDailyContentKind.allCases {
            var block = NNWBlock(kind: .dailyContent)
            block.dailyContentKind = dailyKind
            let parsed = try NNWReader.parse(try NNWWriter.write(NNWDocument(blocks: [block]))).document
            #expect(parsed.blocks[0].dailyContentKind == dailyKind)
        }
        for layout in NNWWatchLayout.allCases {
            for span in NNWWatchTimeSpan.allCases {
                let doc = NNWDocument(watch: NNWWatch(layout: layout, sourceSpan: span))
                let parsed = try NNWReader.parse(try NNWWriter.write(doc)).document
                #expect(parsed.watch?.layout == layout)
                #expect(parsed.watch?.sourceSpan == span)
            }
        }
        let items: [NNWLiveActivityItem] = [
            .none,
            .symbol(name: "flame.fill", color: NonoScriptColor(red: 255, green: 149, blue: 0)),
            .text("GATE B4", color: .white),
            .countdown(NonoScriptDate(year: 2026, month: 12, day: 25), color: .white),
            .countdown(NonoScriptDate(year: 2026, month: 12, day: 25, hour: 18, minute: 30), color: .blueAccent),
            .temperature(color: .white),
            .weatherIcon(color: .white),
        ]
        for item in items {
            let doc = NNWDocument(liveActivity: NNWLiveActivity(leading: item, trailing: item))
            let parsed = try NNWReader.parse(try NNWWriter.write(doc)).document
            #expect(parsed.liveActivity?.leading == item)
            #expect(parsed.liveActivity?.trailing == item)
        }
    }

    @Test("Writer omits default-valued keys for compact output")
    func omitsDefaultValues() throws {
        let doc = NNWDocument(
            widget: NNWWidget(),
            blocks: [NNWBlock(kind: .time), NNWBlock(kind: .smallCalendar), NNWBlock(kind: .photo)]
        )
        let text = try NNWWriter.write(doc)
        let expected = """
        nonoscript: 1
        # have fun exploring and modifying, friend - Noah :)

        [widget]

        [time]

        [small-calendar]

        [photo]

        """
        #expect(text == expected)

        // Reading back restores exact per-kind default sizes.
        let parsed = try NNWReader.parse(text).document
        #expect(parsed.blocks[0].size == 18)
        #expect(parsed.blocks[1].size == 10)
        #expect(parsed.blocks[2].size == 96)
    }

    @Test("Forward compatibility: unknown blocks, unknown keys, unknown choices, clamping, and newer versions")
    func forwardCompatibility() throws {
        let futureFile = """
        nonoscript: 3
        [widget]
        name: Future Widget
        size: hyper-cube
        future-key: ignored
        [hologram]
        intensity: 9000
        [time]
        x: -25
        y: 250
        size: 500
        rotation: 540
        letter-spacing: 5
        curve: arc-up 9.9
        format: stardate
        unknown-prop: 123
        [teleporter]
        destination: Mars
        """
        let result = try NNWReader.parse(futureFile)
        #expect(result.formatVersion == 3)
        #expect(result.isNewerVersion)
        #expect(result.unsupportedBlockCount == 2)
        #expect(result.unsupportedBlockNames == ["hologram", "teleporter"])
        #expect(result.document.widget.size == .small) // unknown choice → default
        #expect(result.document.blocks.count == 1)

        let time = result.document.blocks[0]
        #expect(time.x == 0)
        #expect(time.y == 100)
        #expect(time.size == 96)
        #expect(time.rotation == 180)
        #expect(time.letterSpacing == 0.6)
        #expect(time.curve == .arcUp(amount: 1.0))
        #expect(time.timeFormat == .system) // unknown choice → default
    }

    @Test("Enforces widget section uniqueness and asset limits")
    func validationAndAssetLimits() throws {
        #expect(throws: NonoScriptError.missingWidgetSection) {
            try NNWReader.parse("nonoscript: 1\n[time]\n")
        }
        #expect(throws: NonoScriptError.duplicateWidgetSection(line: 3)) {
            try NNWReader.parse("nonoscript: 1\n[widget]\n[widget]\n")
        }
        #expect(throws: NonoScriptError.invalidAssetBase64(name: "bad")) {
            try NNWReader.parse("nonoscript: 1\n[widget]\n[asset bad png]\n***not-base64***\n")
        }

        // 25 assets exceeds 24-asset limit on both write and read.
        let tooMany = (1...25).map { NNWAsset(name: "a\($0)", type: .png, data: Data([0x01])) }
        #expect(throws: NonoScriptError.tooManyAssets(count: 25, limit: 24)) {
            try NNWWriter.write(NNWDocument(assets: tooMany))
        }

        var rawTooMany = "nonoscript: 1\n[widget]\n"
        for i in 1...25 {
            rawTooMany += "[asset a\(i) png]\nAQ==\n"
        }
        #expect(throws: NonoScriptError.tooManyAssets(count: 25, limit: 24)) {
            try NNWReader.parse(rawTooMany)
        }

        // Base64 wrapping at 76 characters.
        let payload = Data((0..<200).map { UInt8($0 & 0xFF) })
        let written = try NNWWriter.write(NNWDocument(assets: [NNWAsset(name: "blob", type: .jpg, data: payload)]))
        let lines = written.split(separator: "\n")
        let assetHeaderIndex = try #require(lines.firstIndex(of: "[asset blob jpg]"))
        let base64Lines = lines[(assetHeaderIndex + 1)...]
        #expect(base64Lines.count > 1)
        #expect(base64Lines.allSatisfy { $0.count <= 76 })

        let reparsed = try NNWReader.parse(written).document
        #expect(reparsed.assets.first?.data == payload)
    }
}
