import Foundation

/// Parses `.nnw` widget files into ``NNWParseResult``.
public enum NNWReader {
    /// Parses a `.nnw` document from UTF-8 `Data`.
    public static func parse(_ data: Data) throws -> NNWParseResult {
        if data.count > NonoScriptLimits.maxFileBytes {
            throw NonoScriptError.fileTooLarge(
                byteCount: data.count,
                limit: NonoScriptLimits.maxFileBytes
            )
        }
        guard let text = String(data: data, encoding: .utf8) else {
            throw NonoScriptError.invalidUTF8
        }
        return try parse(text)
    }

    /// Parses a `.nnw` document from a UTF-8 `String`.
    public static func parse(_ text: String) throws -> NNWParseResult {
        let raw = try NonoScriptSyntax.parseDocument(text, rawBodySections: ["asset"])

        var widget: NNWWidget?
        var blocks: [NNWBlock] = []
        var rules: [NNWRule] = []
        var liveActivity: NNWLiveActivity?
        var watch: NNWWatch?
        var grid: NNWGrid?
        var assets: [NNWAsset] = []
        var unsupportedNames: [String] = []

        for section in raw.sections {
            switch section.name {
            case "widget":
                if widget != nil {
                    throw NonoScriptError.duplicateWidgetSection(line: section.line)
                }
                widget = try parseWidget(section)

            case "rule":
                if rules.count >= NonoScriptLimits.maxRuleCount {
                    throw NonoScriptError.tooManyRules(
                        count: rules.count + 1,
                        limit: NonoScriptLimits.maxRuleCount
                    )
                }
                rules.append(try parseRule(section))

            case "live-activity":
                liveActivity = try parseLiveActivity(section)

            case "watch":
                watch = try parseWatch(section)

            case "grid":
                grid = try parseGrid(section)

            case "asset":
                if assets.count >= NonoScriptLimits.maxAssetCount {
                    throw NonoScriptError.tooManyAssets(
                        count: assets.count + 1,
                        limit: NonoScriptLimits.maxAssetCount
                    )
                }
                assets.append(try parseAsset(section))

            default:
                if let kind = NNWBlockKind(rawValue: section.name) {
                    if blocks.count >= NonoScriptLimits.maxBlockCount {
                        throw NonoScriptError.tooManyBlocks(
                            count: blocks.count + 1,
                            limit: NonoScriptLimits.maxBlockCount
                        )
                    }
                    blocks.append(try parseBlock(kind: kind, section: section))
                } else {
                    unsupportedNames.append(section.name)
                }
            }
        }

        guard let resolvedWidget = widget else {
            throw NonoScriptError.missingWidgetSection
        }

        let document = NNWDocument(
            widget: resolvedWidget,
            blocks: blocks,
            rules: rules,
            liveActivity: liveActivity,
            watch: watch,
            grid: grid,
            assets: assets
        )
        return NNWParseResult(
            document: document,
            formatVersion: raw.version,
            unsupportedBlockCount: unsupportedNames.count,
            unsupportedBlockNames: unsupportedNames
        )
    }

    // MARK: - Section Parsers

    private static func parseWidget(_ section: NonoScriptSection) throws -> NNWWidget {
        var widget = NNWWidget()
        for prop in section.properties {
            switch prop.key {
            case "name":
                let decoded = try NonoScriptSyntax.decodeText(prop)
                widget.name = decoded
            case "note":
                widget.note = try NonoScriptSyntax.decodeText(prop)
            case "size":
                let val = try NonoScriptSyntax.decodeText(prop).lowercased()
                widget.size = NNWSize(rawValue: val) ?? .small
            case "background":
                widget.background = try parseBackground(prop)
            case "background-image":
                let val = try NonoScriptSyntax.decodeText(prop)
                widget.backgroundImage = val.isEmpty ? nil : val
            case "night-design":
                let val = try NonoScriptSyntax.decodeText(prop)
                widget.nightDesignID = UUID(uuidString: val)
            case "shuffle":
                widget.shuffle = try parseShuffle(prop)
            default:
                break // Unknown keys are ignored per §1.5.
            }
        }
        return widget
    }

    private static func parseBackground(_ prop: NonoScriptProperty) throws -> NNWBackground {
        let tokens = try NonoScriptSyntax.tokenizeValue(prop.rawValue, line: prop.line)
        guard let styleToken = tokens.first?.text.lowercased() else {
            return .default
        }
        switch styleToken {
        case "solid":
            let color = tokens.count >= 2 ? (NonoScriptColor(hex: tokens[1].text) ?? .white) : .white
            return .solid(color)
        case "linear":
            let first = tokens.count >= 2 ? (NonoScriptColor(hex: tokens[1].text) ?? .white) : .white
            let second = tokens.count >= 3 ? (NonoScriptColor(hex: tokens[2].text) ?? .blueAccent) : .blueAccent
            return .linear(first, second)
        case "radial":
            let first = tokens.count >= 2 ? (NonoScriptColor(hex: tokens[1].text) ?? .white) : .white
            let second = tokens.count >= 3 ? (NonoScriptColor(hex: tokens[2].text) ?? .blueAccent) : .blueAccent
            return .radial(first, second)
        case "angular":
            let first = tokens.count >= 2 ? (NonoScriptColor(hex: tokens[1].text) ?? .white) : .white
            let second = tokens.count >= 3 ? (NonoScriptColor(hex: tokens[2].text) ?? .blueAccent) : .blueAccent
            return .angular(first, second)
        case "photo":
            return .photo
        case "weather":
            return .weather
        case "solar":
            return .solar
        default:
            return .default
        }
    }

    private static func parseShuffle(_ prop: NonoScriptProperty) throws -> NNWShuffle? {
        let tokens = try NonoScriptSyntax.tokenizeValue(prop.rawValue, line: prop.line)
        guard tokens.count >= 2, let minutes = Int(tokens[0].text) else {
            return nil
        }
        let ids = tokens.dropFirst().compactMap { UUID(uuidString: $0.text) }
        guard !ids.isEmpty else { return nil }
        return NNWShuffle(minutes: max(15, minutes), designIDs: ids)
    }

    private static func parseBlock(kind: NNWBlockKind, section: NonoScriptSection) throws -> NNWBlock {
        var block = NNWBlock(kind: kind)

        for prop in section.properties {
            switch prop.key {
            // Common keys (§3.2)
            case "id":
                let val = try NonoScriptSyntax.decodeText(prop)
                if NonoScriptSyntax.isValidBlockLabel(val) {
                    block.id = val
                }
            case "x":
                if let n = Double(prop.rawValue), n.isFinite {
                    block.x = min(max(n, 0), 100)
                }
            case "y":
                if let n = Double(prop.rawValue), n.isFinite {
                    block.y = min(max(n, 0), 100)
                }
            case "size":
                if let n = Double(prop.rawValue), n.isFinite {
                    let range = kind.sizeRange
                    block.size = min(max(n, range.lowerBound), range.upperBound)
                }
            case "color":
                if let color = NonoScriptColor(hex: prop.rawValue) {
                    block.color = color
                }
            case "font":
                let decoded = try NonoScriptSyntax.decodeText(prop)
                block.font = NNWFont(rawString: decoded) ?? .standard
            case "rotation":
                if let n = Double(prop.rawValue), n.isFinite {
                    block.rotation = NNWBlock.normalizeAngle(n)
                }
            case "hidden":
                if let flag = NonoScriptSyntax.parseBool(prop.rawValue) {
                    block.isHidden = flag
                }
            case "letter-spacing":
                if let n = Double(prop.rawValue), n.isFinite {
                    let range = NNWBlock.letterSpacingRange
                    block.letterSpacing = min(max(n, range.lowerBound), range.upperBound)
                }
            case "curve":
                block.curve = try parseCurve(prop)
            case "gradient":
                block.gradient = NonoScriptColor(hex: prop.rawValue)
            case "outline":
                let tokens = try NonoScriptSyntax.tokenizeValue(prop.rawValue, line: prop.line)
                if tokens.count >= 2,
                   let width = Double(tokens[0].text), width.isFinite,
                   let color = NonoScriptColor(hex: tokens[1].text)
                {
                    block.outline = NNWOutline(width: min(max(width, 0), 20), color: color)
                } else if tokens.count == 1, tokens[0].text.lowercased() == "none" {
                    block.outline = nil
                }
            case "glow":
                let tokens = try NonoScriptSyntax.tokenizeValue(prop.rawValue, line: prop.line)
                if tokens.count >= 2,
                   let radius = Double(tokens[0].text), radius.isFinite,
                   let color = NonoScriptColor(hex: tokens[1].text)
                {
                    block.glow = NNWGlow(radius: min(max(radius, 0), 50), color: color)
                } else if tokens.count == 1, tokens[0].text.lowercased() == "none" {
                    block.glow = nil
                }

            // Kind-specific keys (§3.3)
            case "text":
                block.text = try NonoScriptSyntax.decodeText(prop)
            case "format":
                let val = try NonoScriptSyntax.decodeText(prop).lowercased()
                if kind == .date {
                    block.dateFormat = NNWDateFormat(rawValue: val) ?? .abbreviated
                } else {
                    block.timeFormat = NNWTimeFormat(rawValue: val) ?? .system
                }
            case "period":
                let val = try NonoScriptSyntax.decodeText(prop).lowercased()
                block.timePeriod = NNWTimePeriod(rawValue: val) ?? .standard
            case "analog":
                if let flag = NonoScriptSyntax.parseBool(prop.rawValue) {
                    block.timeIsAnalog = flag
                }
            case "seconds":
                if let flag = NonoScriptSyntax.parseBool(prop.rawValue) {
                    block.timeShowsSeconds = flag
                }
            case "dial-color": block.dialColor = NonoScriptColor(hex: prop.rawValue)
            case "marker-color": block.markersColor = NonoScriptColor(hex: prop.rawValue)
            case "hour-color": block.hourHandColor = NonoScriptColor(hex: prop.rawValue)
            case "minute-color": block.minuteHandColor = NonoScriptColor(hex: prop.rawValue)
            case "second-color": block.secondHandColor = NonoScriptColor(hex: prop.rawValue)
            case "face":
                let face = try NonoScriptSyntax.decodeText(prop).lowercased()
                block.analogFace = NNWAnalogFace(rawValue: face) ?? .outline
            case "faces":
                if let flag = NonoScriptSyntax.parseBool(prop.rawValue) {
                    block.worldClocksShowFaces = flag
                }
            case "stacked":
                if let flag = NonoScriptSyntax.parseBool(prop.rawValue) {
                    block.timeIsStacked = flag
                }
            case "zone":
                let val = try NonoScriptSyntax.decodeText(prop)
                block.timeZone = val.isEmpty ? nil : val
            case "zones":
                let decoded = try NonoScriptSyntax.decodeText(prop)
                let zones = decoded
                    .split(separator: ",")
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                block.worldClockZones = Array(zones.prefix(4))
            case "image-playground" where kind == .photo:
                block.imagePlayground = NonoScriptSyntax.parseBool(prop.rawValue) ?? false
            case "image":
                let val = try NonoScriptSyntax.decodeText(prop)
                block.image = val.isEmpty ? nil : val
            case "drawing":
                let val = try NonoScriptSyntax.decodeText(prop)
                block.drawing = val.isEmpty ? nil : val
            case "shape":
                let val = try NonoScriptSyntax.decodeText(prop).lowercased()
                switch val {
                case "rectangle": block.shape = .square
                case "roundedrectangle", "rounded-rectangle": block.shape = .rounded
                default: block.shape = NNWShape(rawValue: val) ?? .circle
                }
            case "count":
                if let n = Int(prop.rawValue) {
                    let range = NNWBlock.itemCountRange
                    block.itemCount = min(max(n, range.lowerBound), range.upperBound)
                }
            case "date":
                let val = try NonoScriptSyntax.decodeText(prop)
                if let parsed = NonoScriptDate(string: val) {
                    block.countdownDate = parsed
                }
            case "label":
                block.label = try NonoScriptSyntax.decodeText(prop)
            case "name":
                block.variableName = try NonoScriptSyntax.decodeText(prop)
            case "kind":
                let val = try NonoScriptSyntax.decodeText(prop).lowercased()
                block.dailyContentKind = NNWDailyContentKind(rawValue: val) ?? .quote
            case "show-region":
                if let flag = NonoScriptSyntax.parseBool(prop.rawValue) {
                    block.locationShowsRegion = flag
                }
            case "url":
                block.url = try NonoScriptSyntax.decodeText(prop)
            case "app":
                let val = try NonoScriptSyntax.decodeText(prop).lowercased()
                block.appPreset = NNWAppPreset(rawValue: val) ?? .messages
            case "show-label":
                if let flag = NonoScriptSyntax.parseBool(prop.rawValue) {
                    block.appShowsLabel = flag
                }
            case "device":
                let val = try NonoScriptSyntax.decodeText(prop).lowercased()
                block.batteryDevice = NNWBatteryDevice(rawValue: val) ?? .thisDevice
            case "display":
                let val = try NonoScriptSyntax.decodeText(prop).lowercased()
                switch kind {
                case .battery:
                    block.batteryDisplay = NNWBatteryDisplay(rawValue: val) ?? .compact
                case .moon:
                    block.moonDisplay = NNWMoonDisplay(rawValue: val) ?? .compact
                case .health:
                    block.healthDisplay = NNWHealthDisplay(rawValue: val) ?? .compact
                case .weather, .sunTimes:
                    block.weatherDisplay = NNWWeatherDisplay(rawValue: val) ?? .compact
                default:
                    // Keep harmlessly on non-matching kinds if someone wrote a valid mode.
                    if let d = NNWWeatherDisplay(rawValue: val) { block.weatherDisplay = d }
                }
            case "metric":
                let val = try NonoScriptSyntax.decodeText(prop).lowercased()
                block.healthMetric = NNWHealthMetric(rawValue: val) ?? .steps
            case "action":
                let val = try NonoScriptSyntax.decodeText(prop).lowercased()
                block.contactAction = NNWContactAction(rawValue: val) ?? .message
            case "symbol":
                block.symbolName = NNWBlock.sanitizedSymbolName(try NonoScriptSyntax.decodeText(prop))
            case "weight":
                let val = try NonoScriptSyntax.decodeText(prop).lowercased()
                block.symbolWeight = NNWSymbolWeight(rawValue: val) ?? .regular
            case "rendering":
                let tokens = try NonoScriptSyntax.tokenizeValue(prop.rawValue, line: prop.line)
                let mode = tokens.first.map { NNWSymbolRendering(rawValue: $0.text.lowercased()) } ?? nil
                block.symbolRendering = mode ?? .monochrome
                block.symbolSecondary = mode == .palette && tokens.count >= 2
                    ? NonoScriptColor(hex: tokens[1].text)
                    : nil
            case "metrics":
                let decoded = try NonoScriptSyntax.decodeText(prop).lowercased()
                let metrics = decoded
                    .split(separator: ",")
                    .compactMap { NNWHealthMetric(rawValue: $0.trimmingCharacters(in: .whitespacesAndNewlines)) }
                block.healthMetrics = Array(metrics.prefix(4))
            case "provider":
                let val = try NonoScriptSyntax.decodeText(prop).lowercased()
                block.weatherProvider = NNWWeatherProvider(rawValue: val) ?? .default
            case "unit":
                let val = try NonoScriptSyntax.decodeText(prop).lowercased()
                block.temperatureUnit = NNWTemperatureUnit(rawValue: val) ?? .system
            case "place":
                block.weatherPlace = try parseWeatherPlace(prop)
            case "layout":
                let val = try NonoScriptSyntax.decodeText(prop).lowercased()
                block.musicLayout = NNWMusicLayout(rawValue: val) ?? .horizontal
            case "artwork":
                let val = try NonoScriptSyntax.decodeText(prop).lowercased()
                block.musicArtworkShape = NNWMusicArtworkShape(rawValue: val) ?? .rounded
            case "artwork-only":
                if let flag = NonoScriptSyntax.parseBool(prop.rawValue) {
                    block.musicArtworkOnly = flag
                }
            case "waveform":
                let val = try NonoScriptSyntax.decodeText(prop).lowercased()
                block.musicWaveform = NNWMusicWaveform(rawValue: val) ?? .artwork
            case "card":
                block.musicCard = try parseMusicCard(prop)
            case "explicit":
                let val = try NonoScriptSyntax.decodeText(prop).lowercased()
                block.musicExplicitBadge = NNWMusicExplicitBadge(rawValue: val) ?? .none
            case "controls":
                if let flag = NonoScriptSyntax.parseBool(prop.rawValue) {
                    block.musicControls = flag
                }
            case "format-badge":
                if let flag = NonoScriptSyntax.parseBool(prop.rawValue) {
                    block.musicFormatBadge = flag
                }
            case "remote":
                if let flag = NonoScriptSyntax.parseBool(prop.rawValue) {
                    block.musicRemote = flag
                }
            case "lyrics-button":
                if let flag = NonoScriptSyntax.parseBool(prop.rawValue) {
                    block.musicLyricsButton = flag
                }
            case "sync-background":
                if let flag = NonoScriptSyntax.parseBool(prop.rawValue) {
                    block.musicSyncBackground = flag
                }
            case "block":
                let val = try NonoScriptSyntax.decodeText(prop)
                block.communityBlockID = val.isEmpty ? NNWBlock.defaultCommunityBlockID : val
            case "prop":
                let tokens = try NonoScriptSyntax.tokenizeValue(prop.rawValue, line: prop.line)
                if tokens.count >= 2 {
                    let key = tokens[0].text
                    let value = tokens.count == 2
                        ? tokens[1].text
                        : tokens.dropFirst().map(\.text).joined(separator: " ")
                    if !key.isEmpty {
                        block.communityProperties[key] = value
                    }
                }
            default:
                break // Unknown keys are ignored per §1.5.
            }
        }

        return block
    }

    private static func parseCurve(_ prop: NonoScriptProperty) throws -> NNWTextCurve {
        let tokens = try NonoScriptSyntax.tokenizeValue(prop.rawValue, line: prop.line)
        guard let style = tokens.first?.text.lowercased() else {
            return .straight
        }
        switch style {
        case "straight":
            return .straight
        case "arc-up":
            if tokens.count >= 2, let n = Double(tokens[1].text), n.isFinite {
                let range = NNWTextCurve.amountRange
                return .arcUp(amount: min(max(n, range.lowerBound), range.upperBound))
            }
            return .arcUp(amount: NNWTextCurve.defaultAmount)
        case "arc-down":
            if tokens.count >= 2, let n = Double(tokens[1].text), n.isFinite {
                let range = NNWTextCurve.amountRange
                return .arcDown(amount: min(max(n, range.lowerBound), range.upperBound))
            }
            return .arcDown(amount: NNWTextCurve.defaultAmount)
        case "corner":
            let corner = tokens.count >= 2
                ? (NNWTextCorner(rawValue: tokens[1].text.lowercased()) ?? .topLeading)
                : .topLeading
            return .corner(corner)
        default:
            return .straight
        }
    }

    private static func parseWeatherPlace(_ prop: NonoScriptProperty) throws -> NNWWeatherPlace? {
        let tokens = try NonoScriptSyntax.tokenizeValue(prop.rawValue, line: prop.line)
        guard tokens.count >= 3,
              let lat = Double(tokens[tokens.count - 2].text), lat.isFinite,
              let lon = Double(tokens[tokens.count - 1].text), lon.isFinite
        else { return nil }
        let name: String
        if tokens.count == 3 {
            name = tokens[0].text
        } else {
            name = tokens.dropLast(2).map(\.text).joined(separator: " ")
        }
        guard !name.isEmpty else { return nil }
        let clampedLat = min(max(lat, -90), 90)
        let clampedLon = min(max(lon, -180), 180)
        return NNWWeatherPlace(name: name, latitude: clampedLat, longitude: clampedLon)
    }

    private static func parseMusicCard(_ prop: NonoScriptProperty) throws -> NNWMusicCard {
        let tokens = try NonoScriptSyntax.tokenizeValue(prop.rawValue, line: prop.line)
        guard let style = tokens.first?.text.lowercased() else {
            return .none
        }
        switch style {
        case "none":
            return .none
        case "material":
            return .material
        case "subtle":
            return .subtle
        case "solid":
            let color = tokens.count >= 2 ? (NonoScriptColor(hex: tokens[1].text) ?? .black) : .black
            return .solid(color)
        default:
            return .none
        }
    }

    private static func parseRule(_ section: NonoScriptSection) throws -> NNWRule {
        var isEnabled = true
        var conditions: [NNWCondition] = []
        var match: NNWMatchMode = .all
        var action: NNWAction = .default

        for prop in section.properties {
            switch prop.key {
            case "enabled":
                if let flag = NonoScriptSyntax.parseBool(prop.rawValue) {
                    isEnabled = flag
                }
            case "when":
                if let parsed = try parseCondition(prop) {
                    conditions.append(parsed)
                }
            case "match":
                let val = try NonoScriptSyntax.decodeText(prop).lowercased()
                match = NNWMatchMode(rawValue: val) ?? .all
            case "do":
                if let parsed = try parseAction(prop) {
                    action = parsed
                }
            default:
                break
            }
        }

        return NNWRule(
            isEnabled: isEnabled,
            conditions: conditions.isEmpty ? [.default] : conditions,
            match: match,
            action: action
        )
    }

    private static func parseCondition(_ prop: NonoScriptProperty) throws -> NNWCondition? {
        let tokens = try NonoScriptSyntax.tokenizeValue(prop.rawValue, line: prop.line)
        guard let head = tokens.first?.text.lowercased() else { return nil }

        switch head {
        case "after":
            guard tokens.count >= 2, let time = NonoScriptTime(string: tokens[1].text) else { return nil }
            return .timeAfter(time)
        case "before":
            guard tokens.count >= 2, let time = NonoScriptTime(string: tokens[1].text) else { return nil }
            return .timeBefore(time)
        case "battery":
            if tokens.count >= 3, tokens[1].text.lowercased() == "below", let n = Int(tokens[2].text) {
                return .batteryBelow(min(max(n, 1), 100))
            }
            return .batteryBelow(20)
        case "charging":
            return .charging
        case "weather":
            let cat = tokens.count >= 2
                ? (NNWWeatherConditionCategory(rawValue: tokens[1].text.lowercased()) ?? .rain)
                : .rain
            return .weather(cat)
        case "alert":
            let filter = tokens.count >= 2
                ? (NNWWeatherAlertFilter(rawValue: tokens[1].text.lowercased()) ?? .any)
                : .any
            return .alert(filter)
        case "temperature":
            guard tokens.count >= 4,
                  let threshold = Int(tokens[2].text)
            else { return nil }
            let comp = NNWTemperatureComparison(rawValue: tokens[1].text.lowercased()) ?? .atOrAbove
            let unit = NNWTemperatureRuleUnit(rawValue: tokens[3].text.lowercased()) ?? .fahrenheit
            return .temperature(comparison: comp, threshold: threshold, unit: unit)
        default:
            return nil
        }
    }

    private static func parseAction(_ prop: NonoScriptProperty) throws -> NNWAction? {
        let tokens = try NonoScriptSyntax.tokenizeValue(prop.rawValue, line: prop.line)
        guard let head = tokens.first?.text.lowercased() else { return nil }

        switch head {
        case "hide":
            guard tokens.count >= 2 else { return nil }
            return .hide(blockID: tokens[1].text)
        case "change-color":
            guard tokens.count >= 3, let color = NonoScriptColor(hex: tokens[2].text) else { return nil }
            return .changeColor(blockID: tokens[1].text, color: color)
        case "change-text":
            guard tokens.count >= 3 else { return nil }
            let text = tokens.count == 3
                ? tokens[2].text
                : tokens.dropFirst(2).map(\.text).joined(separator: " ")
            return .changeText(blockID: tokens[1].text, text: text)
        case "change-background":
            let color = tokens.count >= 2 ? (NonoScriptColor(hex: tokens[1].text) ?? .black) : .black
            return .changeBackground(color: color)
        case "switch-widget":
            guard tokens.count >= 2, let uuid = UUID(uuidString: tokens[1].text) else { return nil }
            return .switchWidget(widgetID: uuid)
        default:
            return nil
        }
    }

    private static func parseLiveActivity(_ section: NonoScriptSection) throws -> NNWLiveActivity {
        var result = NNWLiveActivity()
        for prop in section.properties {
            switch prop.key {
            case "leading":
                result.leading = try parseLiveActivityItem(prop, fallback: .defaultLeading)
            case "trailing":
                result.trailing = try parseLiveActivityItem(prop, fallback: .defaultTrailing)
            default:
                break
            }
        }
        return result
    }

    private static func parseLiveActivityItem(
        _ prop: NonoScriptProperty,
        fallback: NNWLiveActivityItem
    ) throws -> NNWLiveActivityItem {
        let tokens = try NonoScriptSyntax.tokenizeValue(prop.rawValue, line: prop.line)
        guard let head = tokens.first?.text.lowercased() else { return fallback }

        switch head {
        case "none":
            return .none
        case "symbol":
            let name = tokens.count >= 2 ? tokens[1].text : "star.fill"
            let color = tokens.count >= 3 ? (NonoScriptColor(hex: tokens[2].text) ?? .white) : .white
            return .symbol(name: name, color: color)
        case "text":
            guard tokens.count >= 2 else { return .text("", color: .white) }
            if tokens.count >= 3, let color = NonoScriptColor(hex: tokens[tokens.count - 1].text) {
                let text = tokens.count == 3
                    ? tokens[1].text
                    : tokens[1..<(tokens.count - 1)].map(\.text).joined(separator: " ")
                return .text(text, color: color)
            }
            let text = tokens.count == 2
                ? tokens[1].text
                : tokens.dropFirst().map(\.text).joined(separator: " ")
            return .text(text, color: .white)
        case "countdown":
            guard tokens.count >= 2 else { return fallback }
            if tokens.count >= 3,
               let dateWithTime = NonoScriptDate(string: "\(tokens[1].text) \(tokens[2].text)")
            {
                let color = tokens.count >= 4 ? (NonoScriptColor(hex: tokens[3].text) ?? .white) : .white
                return .countdown(dateWithTime, color: color)
            }
            guard let dateOnly = NonoScriptDate(string: tokens[1].text) else { return fallback }
            let color = tokens.count >= 3 ? (NonoScriptColor(hex: tokens[2].text) ?? .white) : .white
            return .countdown(dateOnly, color: color)
        case "temperature":
            let color = tokens.count >= 2 ? (NonoScriptColor(hex: tokens[1].text) ?? .white) : .white
            return .temperature(color: color)
        case "weather-icon":
            let color = tokens.count >= 2 ? (NonoScriptColor(hex: tokens[1].text) ?? .white) : .white
            return .weatherIcon(color: color)
        default:
            return fallback
        }
    }

    /// `columns`, `rows`, `spacing`, `corners`, then one `cell: <column> <row> <fill>` per filled cell (counting
    /// from 1). Cells outside the grid, repeats (the last wins) and fills this reader doesn't know are skipped.
    private static func parseGrid(_ section: NonoScriptSection) throws -> NNWGrid {
        var columns = 2, rows = 2
        var spacing = 0.0, corners = 0.0
        var cells: [NNWGridCell] = []
        for prop in section.properties {
            switch prop.key {
            case "columns":
                if let n = Int(prop.rawValue) { columns = n }
            case "rows":
                if let n = Int(prop.rawValue) { rows = n }
            case "spacing":
                if let n = Double(prop.rawValue), n.isFinite { spacing = n }
            case "corners":
                if let n = Double(prop.rawValue), n.isFinite { corners = n }
            case "cell":
                let tokens = try NonoScriptSyntax.tokenizeValue(prop.rawValue, line: prop.line).map(\.text)
                guard tokens.count >= 3, let column = Int(tokens[0]), let row = Int(tokens[1]) else { continue }
                let fill: NNWGridFill?
                switch tokens[2].lowercased() {
                case "color":
                    fill = .color(tokens.count >= 4 ? (NonoScriptColor(hex: tokens[3]) ?? .blueAccent) : .blueAccent)
                case "gradient":
                    fill = .gradient(
                        tokens.count >= 4 ? (NonoScriptColor(hex: tokens[3]) ?? .blueAccent) : .blueAccent,
                        tokens.count >= 5 ? (NonoScriptColor(hex: tokens[4]) ?? .white) : .white
                    )
                case "photo":
                    fill = tokens.count >= 4 && !tokens[3].isEmpty ? .photo(asset: tokens[3]) : nil
                default:
                    fill = nil
                }
                guard let fill else { continue }
                cells.removeAll { $0.column == column - 1 && $0.row == row - 1 }
                cells.append(NNWGridCell(column: column - 1, row: row - 1, fill: fill))
            default:
                break
            }
        }
        var grid = NNWGrid(columns: columns, rows: rows, spacing: spacing, corners: corners)
        grid.cells = cells.filter { $0.column >= 0 && $0.column < grid.columns && $0.row >= 0 && $0.row < grid.rows }
        return grid
    }

    private static func parseWatch(_ section: NonoScriptSection) throws -> NNWWatch {
        var watch = NNWWatch()
        for prop in section.properties {
            switch prop.key {
            case "layout":
                let val = try NonoScriptSyntax.decodeText(prop).lowercased()
                watch.layout = NNWWatchLayout(rawValue: val)
            case "source":
                let val = try NonoScriptSyntax.decodeText(prop)
                watch.sourceBlockID = val.isEmpty ? nil : val
            case "source-span":
                let val = try NonoScriptSyntax.decodeText(prop).lowercased()
                watch.sourceSpan = NNWWatchTimeSpan(rawValue: val) ?? .minute
            case "hide-source":
                watch.hideSource = NonoScriptSyntax.parseBool(prop.rawValue)
            case "slots":
                watch.slots = NonoScriptSyntax.parseBool(prop.rawValue)
            default:
                break
            }
        }
        return watch
    }

    private static func parseAsset(_ section: NonoScriptSection) throws -> NNWAsset {
        guard section.arguments.count == 2,
              let type = NNWAssetType(rawValue: section.arguments[1].lowercased())
        else {
            let header = ([section.name] + section.arguments).joined(separator: " ")
            throw NonoScriptError.invalidAssetHeader(line: section.line, content: "[\(header)]")
        }
        let name = section.arguments[0]
        guard !name.isEmpty,
              name.count <= 128,
              !name.contains("/"),
              !name.contains("\\"),
              !name.contains(".."),
              !name.contains("\0")
        else {
            let header = ([section.name] + section.arguments).joined(separator: " ")
            throw NonoScriptError.invalidAssetHeader(line: section.line, content: "[\(header)]")
        }

        let joined = section.rawLines.joined()
        let cleaned = joined.filter { !$0.isWhitespace }
        guard let data = Data(base64Encoded: cleaned) else {
            throw NonoScriptError.invalidAssetBase64(name: name)
        }
        if data.count > NonoScriptLimits.maxAssetBytes {
            throw NonoScriptError.assetTooLarge(
                name: name,
                byteCount: data.count,
                limit: NonoScriptLimits.maxAssetBytes
            )
        }
        return NNWAsset(name: name, type: type, data: data)
    }
}
