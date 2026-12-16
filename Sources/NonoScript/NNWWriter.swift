import Foundation

/// Serializes ``NNWDocument`` values into compact `.nnw` NonoScript text, omitting default-valued keys.
public enum NNWWriter {
    /// Serializes `document` into a `.nnw` UTF-8 string.
    public static func write(
        _ document: NNWDocument,
        includeSignatureComment: Bool = true
    ) throws -> String {
        if document.assets.count > NonoScriptLimits.maxAssetCount {
            throw NonoScriptError.tooManyAssets(
                count: document.assets.count,
                limit: NonoScriptLimits.maxAssetCount
            )
        }
        for asset in document.assets where asset.data.count > NonoScriptLimits.maxAssetBytes {
            throw NonoScriptError.assetTooLarge(
                name: asset.name,
                byteCount: asset.data.count,
                limit: NonoScriptLimits.maxAssetBytes
            )
        }

        var output: [String] = []
        output.append("nonoscript: \(NonoScript.currentVersion)")
        if includeSignatureComment {
            output.append(NonoScript.signatureComment)
        }

        // 1. [widget]
        output.append("")
        output.append(contentsOf: formatWidget(document.widget))

        // 2. Blocks
        for block in document.blocks {
            output.append("")
            output.append(contentsOf: formatBlock(block))
        }

        // 3. [rule]
        for rule in document.rules {
            output.append("")
            output.append(contentsOf: formatRule(rule))
        }

        // 4. [live-activity]
        if let liveActivity = document.liveActivity {
            output.append("")
            output.append(contentsOf: formatLiveActivity(liveActivity))
        }

        // 5. [watch]
        if let watch = document.watch {
            output.append("")
            output.append(contentsOf: formatWatch(watch))
        }

        // 6. [grid]
        if let grid = document.grid {
            output.append("")
            output.append(contentsOf: formatGrid(grid))
        }

        // 7. [asset name type]
        for asset in document.assets {
            output.append("")
            output.append(contentsOf: formatAsset(asset))
        }

        let result = output.joined(separator: "\n") + "\n"
        if result.utf8.count > NonoScriptLimits.maxFileBytes {
            throw NonoScriptError.fileTooLarge(
                byteCount: result.utf8.count,
                limit: NonoScriptLimits.maxFileBytes
            )
        }
        return result
    }

    /// Serializes `document` into UTF-8 `Data`.
    public static func writeData(
        _ document: NNWDocument,
        includeSignatureComment: Bool = true
    ) throws -> Data {
        let string = try write(document, includeSignatureComment: includeSignatureComment)
        return Data(string.utf8)
    }

    // MARK: - Section Formatters

    private static func formatWidget(_ widget: NNWWidget) -> [String] {
        var lines = ["[widget]"]
        if widget.name != NNWWidget.defaultName {
            lines.append("name: \(NonoScriptSyntax.encodeText(widget.name, allowMultiline: false))")
        }
        if !widget.note.isEmpty {
            lines.append("note: \(NonoScriptSyntax.encodeText(widget.note, allowMultiline: true))")
        }
        if widget.size != .small {
            lines.append("size: \(widget.size.rawValue)")
        }
        if widget.background != .default {
            lines.append("background: \(formatBackground(widget.background))")
        }
        if let image = widget.backgroundImage, !image.isEmpty {
            lines.append("background-image: \(NonoScriptSyntax.encodeText(image, allowMultiline: false))")
        }
        if let nightID = widget.nightDesignID {
            lines.append("night-design: \(nightID.uuidString)")
        }
        if let shuffle = widget.shuffle, !shuffle.designIDs.isEmpty {
            let ids = shuffle.designIDs.map(\.uuidString).joined(separator: " ")
            lines.append("shuffle: \(max(15, shuffle.minutes)) \(ids)")
        }
        return lines
    }

    private static func formatBackground(_ background: NNWBackground) -> String {
        switch background {
        case let .solid(color):
            "solid \(color.hexString)"
        case let .linear(first, second):
            "linear \(first.hexString) \(second.hexString)"
        case let .radial(first, second):
            "radial \(first.hexString) \(second.hexString)"
        case let .angular(first, second):
            "angular \(first.hexString) \(second.hexString)"
        case .photo:
            "photo"
        case .weather:
            "weather"
        case .solar:
            "solar"
        }
    }

    private static func formatBlock(_ block: NNWBlock) -> [String] {
        var lines = ["[\(block.kind.rawValue)]"]

        // Common keys (§3.2)
        if let id = block.id, NonoScriptSyntax.isValidBlockLabel(id) {
            lines.append("id: \(id)")
        }
        let clampedX = min(max(block.x.isFinite ? block.x : 50, 0), 100)
        if clampedX != 50 {
            lines.append("x: \(NonoScriptSyntax.formatNumber(clampedX))")
        }
        let clampedY = min(max(block.y.isFinite ? block.y : 50, 0), 100)
        if clampedY != 50 {
            lines.append("y: \(NonoScriptSyntax.formatNumber(clampedY))")
        }
        let sizeRange = block.kind.sizeRange
        let clampedSize = min(max(block.size.isFinite ? block.size : block.kind.defaultSize, sizeRange.lowerBound), sizeRange.upperBound)
        if clampedSize != block.kind.defaultSize {
            lines.append("size: \(NonoScriptSyntax.formatNumber(clampedSize))")
        }
        if block.color != .black {
            lines.append("color: \(block.color.hexString)")
        }
        if block.font != .standard {
            lines.append("font: \(NonoScriptSyntax.encodeText(block.font.serializedValue, allowMultiline: false))")
        }
        let normalizedRotation = NNWBlock.normalizeAngle(block.rotation)
        if normalizedRotation != 0 {
            lines.append("rotation: \(NonoScriptSyntax.formatNumber(normalizedRotation))")
        }
        if block.isHidden {
            lines.append("hidden: yes")
        }
        let spacingRange = NNWBlock.letterSpacingRange
        let clampedSpacing = min(max(block.letterSpacing.isFinite ? block.letterSpacing : 0, spacingRange.lowerBound), spacingRange.upperBound)
        if clampedSpacing != 0 {
            lines.append("letter-spacing: \(NonoScriptSyntax.formatNumber(clampedSpacing))")
        }
        if block.curve != .straight {
            lines.append("curve: \(formatCurve(block.curve))")
        }
        if let gradient = block.gradient {
            lines.append("gradient: \(gradient.hexString)")
        }
        if let outline = block.outline {
            let width = min(max(outline.width.isFinite ? outline.width : 1.0, 0), 20)
            lines.append("outline: \(NonoScriptSyntax.formatNumber(width)) \(outline.color.hexString)")
        }
        if let glow = block.glow {
            let radius = min(max(glow.radius.isFinite ? glow.radius : 8.0, 0), 50)
            lines.append("glow: \(NonoScriptSyntax.formatNumber(radius)) \(glow.color.hexString)")
        }

        if block.kind == .time || block.kind == .worldClocks {
            if let value = block.dialColor { lines.append("dial-color: \(value.hexString)") }
            if let value = block.markersColor { lines.append("marker-color: \(value.hexString)") }
            if let value = block.hourHandColor { lines.append("hour-color: \(value.hexString)") }
            if let value = block.minuteHandColor { lines.append("minute-color: \(value.hexString)") }
            if let value = block.secondHandColor { lines.append("second-color: \(value.hexString)") }
        }

        // Kind-specific keys (§3.3) — only keys belonging to this kind.
        switch block.kind {
        case .time:
            if block.timeFormat != .system {
                lines.append("format: \(block.timeFormat.rawValue)")
            }
            if block.timePeriod != .standard {
                lines.append("period: \(block.timePeriod.rawValue)")
            }
            if block.timeIsAnalog {
                lines.append("analog: yes")
            }
            if block.timeShowsSeconds {
                lines.append("seconds: yes")
            }
            if block.analogFace != .outline {
                lines.append("face: \(block.analogFace.rawValue)")
            }
            if block.timeIsStacked {
                lines.append("stacked: yes")
            }
            if let zone = block.timeZone, !zone.isEmpty {
                lines.append("zone: \(NonoScriptSyntax.encodeText(zone, allowMultiline: false))")
            }

        case .date:
            if block.dateFormat != .abbreviated {
                lines.append("format: \(block.dateFormat.rawValue)")
            }
            if let zone = block.timeZone, !zone.isEmpty {
                lines.append("zone: \(NonoScriptSyntax.encodeText(zone, allowMultiline: false))")
            }

        case .note:
            if !block.text.isEmpty {
                lines.append("text: \(NonoScriptSyntax.encodeText(block.text, allowMultiline: true))")
            }

        case .photo:
            if block.imagePlayground {
                lines.append("image-playground: yes")
            }
            if let image = block.image, !image.isEmpty {
                lines.append("image: \(NonoScriptSyntax.encodeText(image, allowMultiline: false))")
            }

        case .draw:
            if let drawing = block.drawing, !drawing.isEmpty {
                lines.append("drawing: \(NonoScriptSyntax.encodeText(drawing, allowMultiline: false))")
            }

        case .shape:
            if block.shape != .circle {
                lines.append("shape: \(block.shape.rawValue)")
            }

        case .calendar, .reminders, .musicSuggestions:
            let count = min(max(block.itemCount, NNWBlock.itemCountRange.lowerBound), NNWBlock.itemCountRange.upperBound)
            if count != 3 {
                lines.append("count: \(count)")
            }

        case .smallCalendar:
            break

        case .countdown:
            if let date = block.countdownDate {
                lines.append("date: \(date.formattedString)")
            }
            if !block.label.isEmpty {
                lines.append("label: \(NonoScriptSyntax.encodeText(block.label, allowMultiline: false))")
            }

        case .link:
            if !block.text.isEmpty {
                lines.append("text: \(NonoScriptSyntax.encodeText(block.text, allowMultiline: false))")
            }
            if !block.url.isEmpty {
                lines.append("url: \(NonoScriptSyntax.encodeText(block.url, allowMultiline: false))")
            }

        case .app:
            if block.appPreset != .messages {
                lines.append("app: \(block.appPreset.rawValue)")
            }
            if !block.text.isEmpty {
                lines.append("text: \(NonoScriptSyntax.encodeText(block.text, allowMultiline: false))")
            }
            if !block.url.isEmpty {
                lines.append("url: \(NonoScriptSyntax.encodeText(block.url, allowMultiline: false))")
            }
            if !block.appShowsLabel {
                lines.append("show-label: no")
            }

        case .battery:
            if block.batteryDevice != .thisDevice {
                lines.append("device: \(block.batteryDevice.rawValue)")
            }
            if block.batteryDisplay != .compact {
                lines.append("display: \(block.batteryDisplay.rawValue)")
            }

        case .moon:
            if block.moonDisplay != .compact {
                lines.append("display: \(block.moonDisplay.rawValue)")
            }

        case .health:
            if block.healthMetric != .steps {
                lines.append("metric: \(block.healthMetric.rawValue)")
            }
            if block.healthDisplay != .compact {
                lines.append("display: \(block.healthDisplay.rawValue)")
            }
            if !block.healthMetrics.isEmpty {
                lines.append("metrics: \(block.healthMetrics.prefix(4).map(\.rawValue).joined(separator: ", "))")
            }

        case .weather, .sunTimes:
            if block.weatherDisplay != .compact {
                lines.append("display: \(block.weatherDisplay.rawValue)")
            }
            if block.weatherProvider != .default {
                lines.append("provider: \(block.weatherProvider.rawValue)")
            }
            if block.temperatureUnit != .system {
                lines.append("unit: \(block.temperatureUnit.rawValue)")
            }
            if let place = block.weatherPlace {
                let lat = NonoScriptSyntax.formatNumber(min(max(place.latitude, -90), 90))
                let lon = NonoScriptSyntax.formatNumber(min(max(place.longitude, -180), 180))
                lines.append("place: \(NonoScriptSyntax.quote(place.name)) \(lat) \(lon)")
            }

        case .music:
            if block.musicLayout != .horizontal {
                lines.append("layout: \(block.musicLayout.rawValue)")
            }
            if block.musicArtworkShape != .rounded {
                lines.append("artwork: \(block.musicArtworkShape.rawValue)")
            }
            if block.musicArtworkOnly {
                lines.append("artwork-only: yes")
            }
            if block.musicWaveform != .artwork {
                lines.append("waveform: \(block.musicWaveform.rawValue)")
            }
            if block.musicCard != .none {
                lines.append("card: \(formatMusicCard(block.musicCard))")
            }
            if block.musicExplicitBadge != .none {
                lines.append("explicit: \(block.musicExplicitBadge.rawValue)")
            }
            if !block.musicControls {
                lines.append("controls: no")
            }
            if block.musicFormatBadge {
                lines.append("format-badge: yes")
            }
            if block.musicRemote { lines.append("remote: yes") }
            if !block.musicLyricsButton {
                lines.append("lyrics-button: no")
            }
            if block.musicSyncBackground {
                lines.append("sync-background: yes")
            }

        case .rss:
            if !block.url.isEmpty {
                lines.append("url: \(NonoScriptSyntax.encodeText(block.url, allowMultiline: false))")
            }
            let count = min(max(block.itemCount, NNWBlock.itemCountRange.lowerBound), NNWBlock.itemCountRange.upperBound)
            if count != 3 {
                lines.append("count: \(count)")
            }

        case .community:
            if block.communityBlockID != NNWBlock.defaultCommunityBlockID {
                lines.append("block: \(NonoScriptSyntax.encodeText(block.communityBlockID, allowMultiline: false))")
            }
            for key in block.communityProperties.keys.sorted() {
                if let value = block.communityProperties[key], !key.isEmpty {
                    let encodedKey = NonoScriptSyntax.encodeInlineToken(key)
                    let encodedValue = NonoScriptSyntax.encodeInlineToken(value)
                    lines.append("prop: \(encodedKey) \(encodedValue)")
                }
            }

        case .variable:
            if !block.variableName.isEmpty {
                lines.append("name: \(NonoScriptSyntax.encodeText(block.variableName, allowMultiline: false))")
            }
            if !block.text.isEmpty {
                lines.append("text: \(NonoScriptSyntax.encodeText(block.text, allowMultiline: false))")
            }
            if !block.label.isEmpty {
                lines.append("label: \(NonoScriptSyntax.encodeText(block.label, allowMultiline: false))")
            }

        case .dailyContent:
            if block.dailyContentKind != .quote {
                lines.append("kind: \(block.dailyContentKind.rawValue)")
            }

        case .worldClocks:
            let zones = block.worldClockZones
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .prefix(4)
            if !zones.isEmpty {
                lines.append("zones: \(zones.joined(separator: ", "))")
            }
            if block.timeFormat != .system {
                lines.append("format: \(block.timeFormat.rawValue)")
            }
            if block.timePeriod != .standard {
                lines.append("period: \(block.timePeriod.rawValue)")
            }
            if block.worldClocksShowFaces {
                lines.append("faces: yes")
            }
            if block.timeShowsSeconds {
                lines.append("seconds: yes")
            }
            if block.analogFace != .outline {
                lines.append("face: \(block.analogFace.rawValue)")
            }

        case .location:
            if !block.locationShowsRegion {
                lines.append("show-region: no")
            }

        case .homeKit:
            break

        case .contact:
            if block.contactAction != .message {
                lines.append("action: \(block.contactAction.rawValue)")
            }

        case .symbol:
            let name = NNWBlock.sanitizedSymbolName(block.symbolName)
            if name != NNWBlock.defaultSymbolName {
                lines.append("symbol: \(NonoScriptSyntax.encodeText(name, allowMultiline: false))")
            }
            if block.symbolWeight != .regular {
                lines.append("weight: \(block.symbolWeight.rawValue)")
            }
            switch block.symbolRendering {
            case .monochrome:
                break
            case .palette:
                let secondary = block.symbolSecondary ?? block.color
                lines.append("rendering: palette \(secondary.hexString)")
            case .hierarchical, .multicolor:
                lines.append("rendering: \(block.symbolRendering.rawValue)")
            }
        }

        return lines
    }

    private static func formatCurve(_ curve: NNWTextCurve) -> String {
        switch curve {
        case .straight:
            return "straight"
        case let .arcUp(amount):
            let clamped = min(max(amount.isFinite ? amount : NNWTextCurve.defaultAmount, NNWTextCurve.amountRange.lowerBound), NNWTextCurve.amountRange.upperBound)
            if clamped == NNWTextCurve.defaultAmount {
                return "arc-up"
            }
            return "arc-up \(NonoScriptSyntax.formatNumber(clamped))"
        case let .arcDown(amount):
            let clamped = min(max(amount.isFinite ? amount : NNWTextCurve.defaultAmount, NNWTextCurve.amountRange.lowerBound), NNWTextCurve.amountRange.upperBound)
            if clamped == NNWTextCurve.defaultAmount {
                return "arc-down"
            }
            return "arc-down \(NonoScriptSyntax.formatNumber(clamped))"
        case let .corner(corner):
            if corner == .topLeading {
                return "corner"
            }
            return "corner \(corner.rawValue)"
        }
    }

    private static func formatMusicCard(_ card: NNWMusicCard) -> String {
        switch card {
        case .none: "none"
        case .material: "material"
        case .subtle: "subtle"
        case let .solid(color): "solid \(color.hexString)"
        }
    }

    private static func formatRule(_ rule: NNWRule) -> [String] {
        var lines = ["[rule]"]
        if !rule.isEnabled {
            lines.append("enabled: no")
        }
        let conditions = rule.conditions.isEmpty ? [.default] : rule.conditions
        if !(conditions.count == 1 && conditions[0] == .default) {
            for condition in conditions {
                lines.append("when: \(formatCondition(condition))")
            }
        }
        if rule.match != .all {
            lines.append("match: \(rule.match.rawValue)")
        }
        if rule.action != .default {
            lines.append("do: \(formatAction(rule.action))")
        }
        return lines
    }

    private static func formatCondition(_ condition: NNWCondition) -> String {
        switch condition {
        case let .timeAfter(time):
            "after \(time.formattedString)"
        case let .timeBefore(time):
            "before \(time.formattedString)"
        case let .batteryBelow(threshold):
            "battery below \(min(max(threshold, 1), 100))"
        case .charging:
            "charging"
        case let .weather(category):
            "weather \(category.rawValue)"
        case let .alert(filter):
            "alert \(filter.rawValue)"
        case let .temperature(comparison, threshold, unit):
            "temperature \(comparison.rawValue) \(threshold) \(unit.rawValue)"
        }
    }

    private static func formatAction(_ action: NNWAction) -> String {
        switch action {
        case let .hide(blockID):
            "hide \(blockID)"
        case let .changeColor(blockID, color):
            "change-color \(blockID) \(color.hexString)"
        case let .changeText(blockID, text):
            "change-text \(blockID) \(NonoScriptSyntax.quote(text))"
        case let .changeBackground(color):
            "change-background \(color.hexString)"
        case let .switchWidget(widgetID):
            "switch-widget \(widgetID.uuidString)"
        }
    }

    private static func formatGrid(_ grid: NNWGrid) -> [String] {
        var lines = ["[grid]", "columns: \(grid.columns)", "rows: \(grid.rows)"]
        if grid.spacing != 0 { lines.append("spacing: \(NonoScriptSyntax.formatNumber(grid.spacing))") }
        if grid.corners != 0 { lines.append("corners: \(NonoScriptSyntax.formatNumber(grid.corners))") }
        for cell in grid.cells.sorted(by: { ($0.row, $0.column) < ($1.row, $1.column) }) {
            let fill: String
            switch cell.fill {
            case .color(let color): fill = "color \(color.hexString)"
            case .gradient(let first, let second): fill = "gradient \(first.hexString) \(second.hexString)"
            case .photo(let asset): fill = "photo \(asset)"
            }
            lines.append("cell: \(cell.column + 1) \(cell.row + 1) \(fill)")
        }
        return lines
    }

    private static func formatLiveActivity(_ liveActivity: NNWLiveActivity) -> [String] {
        var lines = ["[live-activity]"]
        if liveActivity.leading != .defaultLeading {
            lines.append("leading: \(formatLiveActivityItem(liveActivity.leading))")
        }
        if liveActivity.trailing != .defaultTrailing {
            lines.append("trailing: \(formatLiveActivityItem(liveActivity.trailing))")
        }
        return lines
    }

    private static func formatLiveActivityItem(_ item: NNWLiveActivityItem) -> String {
        switch item {
        case .none:
            "none"
        case let .symbol(name, color):
            "symbol \(NonoScriptSyntax.encodeInlineToken(name)) \(color.hexString)"
        case let .text(text, color):
            "text \(NonoScriptSyntax.quote(text)) \(color.hexString)"
        case let .countdown(date, color):
            "countdown \(date.formattedString) \(color.hexString)"
        case let .temperature(color):
            "temperature \(color.hexString)"
        case let .weatherIcon(color):
            "weather-icon \(color.hexString)"
        }
    }

    private static func formatWatch(_ watch: NNWWatch) -> [String] {
        var lines = ["[watch]"]
        if let layout = watch.layout {
            lines.append("layout: \(layout.rawValue)")
        }
        if let source = watch.sourceBlockID, !source.isEmpty {
            lines.append("source: \(source)")
        }
        if watch.sourceSpan != .minute {
            lines.append("source-span: \(watch.sourceSpan.rawValue)")
        }
        if let hideSource = watch.hideSource {
            lines.append("hide-source: \(NonoScriptSyntax.formatBool(hideSource))")
        }
        if let slots = watch.slots {
            lines.append("slots: \(NonoScriptSyntax.formatBool(slots))")
        }
        return lines
    }

    private static func formatAsset(_ asset: NNWAsset) -> [String] {
        var lines = ["[asset \(asset.name) \(asset.type.rawValue)]"]
        let encoded = asset.data.base64EncodedString()
        lines.append(contentsOf: NonoScriptSyntax.wrapBase64(encoded))
        return lines
    }
}
