import Foundation

// MARK: - Top-Level `.nnw` Document & Result

/// Complete parsed or constructed `.nnw` widget document.
public struct NNWDocument: Equatable, Sendable {
    public var widget: NNWWidget
    public var blocks: [NNWBlock]
    public var rules: [NNWRule]
    public var liveActivity: NNWLiveActivity?
    public var watch: NNWWatch?
    /// Rows and columns with their own cell fills (`[grid]`); nil when the widget has none.
    public var grid: NNWGrid?
    public var assets: [NNWAsset]

    public init(
        widget: NNWWidget = NNWWidget(),
        blocks: [NNWBlock] = [],
        rules: [NNWRule] = [],
        liveActivity: NNWLiveActivity? = nil,
        watch: NNWWatch? = nil,
        grid: NNWGrid? = nil,
        assets: [NNWAsset] = []
    ) {
        self.widget = widget
        self.blocks = blocks
        self.rules = rules
        self.liveActivity = liveActivity
        self.watch = watch
        self.grid = grid
        self.assets = assets
    }
}

/// Result returned by ``NNWReader`` containing the document and forward-compatibility diagnostics.
public struct NNWParseResult: Equatable, Sendable {
    /// The parsed widget document.
    public var document: NNWDocument
    /// The version number declared in the file's `nonoscript: <version>` header.
    public var formatVersion: Int
    /// Number of unrecognized block sections skipped during parsing.
    public var unsupportedBlockCount: Int
    /// Names of unrecognized block sections skipped during parsing, in order encountered.
    public var unsupportedBlockNames: [String]

    /// True when the file declares a newer `nonoscript:` version than ``NonoScript/currentVersion``.
    public var isNewerVersion: Bool {
        formatVersion > NonoScript.currentVersion
    }

    public init(
        document: NNWDocument,
        formatVersion: Int,
        unsupportedBlockCount: Int = 0,
        unsupportedBlockNames: [String] = []
    ) {
        self.document = document
        self.formatVersion = formatVersion
        self.unsupportedBlockCount = unsupportedBlockCount
        self.unsupportedBlockNames = unsupportedBlockNames
    }
}

// MARK: - Widget Section

/// Properties of the `[widget]` section.
public struct NNWWidget: Equatable, Sendable {
    public var name: String
    public var note: String
    public var size: NNWSize
    public var background: NNWBackground
    public var backgroundImage: String?
    public var nightDesignID: UUID?
    public var shuffle: NNWShuffle?

    public static let defaultName = "My Widget"

    public init(
        name: String = defaultName,
        note: String = "",
        size: NNWSize = .small,
        background: NNWBackground = .solid(.white),
        backgroundImage: String? = nil,
        nightDesignID: UUID? = nil,
        shuffle: NNWShuffle? = nil
    ) {
        self.name = name
        self.note = note
        self.size = size
        self.background = background
        self.backgroundImage = backgroundImage
        self.nightDesignID = nightDesignID
        self.shuffle = shuffle
    }
}

/// Widget canvas sizes supported by `.nnw`.
public enum NNWSize: String, CaseIterable, Hashable, Codable, Sendable {
    case small = "small"
    case medium = "medium"
    case large = "large"
    case extraLargeLandscape = "extra-large-landscape"
    case extraLargePortrait = "extra-large-portrait"
    case lockScreenSmall = "lock-screen-small"
    case lockScreenLarge = "lock-screen-large"
    case watchCircular = "watch-circular"
    case watchRectangular = "watch-rectangular"
    case watchCorner = "watch-corner"
    case liveActivity = "live-activity"
}

/// Background style and colors for `[widget]`.
public enum NNWBackground: Equatable, Hashable, Sendable {
    case solid(NonoScriptColor)
    case linear(NonoScriptColor, NonoScriptColor)
    case radial(NonoScriptColor, NonoScriptColor)
    case angular(NonoScriptColor, NonoScriptColor)
    case photo
    case solar
    case weather

    public static let `default`: NNWBackground = .solid(.white)
}

/// Device-local shuffle rotation configuration on `[widget]`.
public struct NNWShuffle: Equatable, Hashable, Sendable {
    public var minutes: Int
    public var designIDs: [UUID]

    public init(minutes: Int = 60, designIDs: [UUID]) {
        self.minutes = max(15, minutes)
        self.designIDs = designIDs
    }
}

// MARK: - Block Section

/// All 28 block kinds defined by NonoScript v1.
public enum NNWBlockKind: String, CaseIterable, Hashable, Codable, Sendable {
    case time = "time"
    case date = "date"
    case note = "note"
    case photo = "photo"
    case draw = "draw"
    case shape = "shape"
    case calendar = "calendar"
    case smallCalendar = "small-calendar"
    case reminders = "reminders"
    case countdown = "countdown"
    case link = "link"
    case app = "app"
    case battery = "battery"
    case health = "health"
    case weather = "weather"
    case sunTimes = "sun-times"
    case music = "music"
    case musicSuggestions = "music-suggestions"
    case rss = "rss"
    case community = "community"
    case variable = "variable"
    case dailyContent = "daily-content"
    case worldClocks = "world-clocks"
    case location = "location"
    case homeKit = "homekit"
    /// One person to message or call. Names and numbers are never written, so a shared file can't carry them.
    case contact = "contact"
    /// One SF Symbol, drawn at `size` points (24–320) in `color`.
    case symbol = "symbol"
    /// Today's Moon phase, computed by the reader from the date (no location or weather source).
    case moon = "moon"

    /// Whether this block uses `photoSize` (`24...320`) rather than `fontSize` (`8...96`).
    public var usesGraphicSize: Bool {
        switch self {
        case .photo, .draw, .shape, .symbol: true
        default: false
        }
    }

    /// Valid clamped range for the block's `size` property.
    public var sizeRange: ClosedRange<Double> {
        usesGraphicSize ? 24...320 : 8...96
    }

    /// Per-kind default `size` per SPEC.md §3.2.
    public var defaultSize: Double {
        switch self {
        case .photo, .draw, .shape:
            96
        case .symbol:
            64
        case .smallCalendar:
            10
        case .calendar, .reminders, .battery, .health, .music, .community, .rss,
             .musicSuggestions, .dailyContent, .worldClocks, .homeKit, .contact:
            14
        case .time, .date, .note, .countdown, .link, .app, .weather, .sunTimes, .moon, .variable, .location:
            18
        }
    }
}

/// Font choice for a block (`standard` through `handwriting`, or any `system:<Name>`).
public enum NNWFont: Hashable, Sendable {
    case standard
    case rounded
    case serif
    case monospaced
    case avenir
    case georgia
    case futura
    case courier
    case handwriting
    case system(String)

    public static let builtInCases: [NNWFont] = [
        .standard, .rounded, .serif, .monospaced,
        .avenir, .georgia, .futura, .courier, .handwriting,
    ]

    public var serializedValue: String {
        switch self {
        case .standard: "standard"
        case .rounded: "rounded"
        case .serif: "serif"
        case .monospaced: "monospaced"
        case .avenir: "avenir"
        case .georgia: "georgia"
        case .futura: "futura"
        case .courier: "courier"
        case .handwriting: "handwriting"
        case let .system(name): "system:\(name)"
        }
    }

    public init?(rawString: String) {
        let trimmed = rawString.trimmingCharacters(in: .whitespacesAndNewlines)
        switch trimmed.lowercased() {
        case "standard": self = .standard
        case "rounded": self = .rounded
        case "serif": self = .serif
        case "monospaced": self = .monospaced
        case "avenir": self = .avenir
        case "georgia": self = .georgia
        case "futura": self = .futura
        case "courier": self = .courier
        case "handwriting": self = .handwriting
        default:
            if trimmed.lowercased().hasPrefix("system:") {
                let name = String(trimmed.dropFirst("system:".count))
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { return nil }
                self = .system(name)
            } else {
                return nil
            }
        }
    }
}

/// Which widget corner curved corner text wraps around.
public enum NNWTextCorner: String, CaseIterable, Hashable, Codable, Sendable {
    case topLeading = "top-leading"
    case topTrailing = "top-trailing"
    case bottomLeading = "bottom-leading"
    case bottomTrailing = "bottom-trailing"
}

/// How a block's text bends (`curve:`).
public enum NNWTextCurve: Equatable, Hashable, Sendable {
    case straight
    case arcUp(amount: Double = 0.6)
    case arcDown(amount: Double = 0.6)
    case corner(NNWTextCorner = .topLeading)

    public static let defaultAmount: Double = 0.6
    public static let amountRange: ClosedRange<Double> = 0.2...1.0
}

/// Text/shape outline stroke (`outline: <width> <color>`).
public struct NNWOutline: Equatable, Hashable, Sendable {
    public var width: Double
    public var color: NonoScriptColor

    public init(width: Double = 1.0, color: NonoScriptColor = .white) {
        self.width = width
        self.color = color
    }
}

/// Block drop glow (`glow: <radius> <color>`).
public struct NNWGlow: Equatable, Hashable, Sendable {
    public var radius: Double
    public var color: NonoScriptColor

    public init(radius: Double = 8.0, color: NonoScriptColor = .blueAccent) {
        self.radius = radius
        self.color = color
    }
}

/// Vector shape choices for `[shape]`.
public enum NNWShape: String, CaseIterable, Hashable, Codable, Sendable {
    case circle = "circle"
    case square = "square"
    case rounded = "rounded"
    case capsule = "capsule"
    case star = "star"
    case heart = "heart"
}

/// Hour display format for `[time]` and `[world-clocks]`.
public enum NNWTimeFormat: String, CaseIterable, Hashable, Codable, Sendable {
    case system = "system"
    case twelveHour = "12h"
    case twentyFourHour = "24h"
}

/// Analog dial for `[time]` (`face:`) and world-clock faces.
public enum NNWAnalogFace: String, CaseIterable, Hashable, Codable, Sendable {
    case outline
    case numbers
    case ticks
    case cardinal
}

/// AM/PM suffix style for `[time]` and `[world-clocks]`.
public enum NNWTimePeriod: String, CaseIterable, Hashable, Codable, Sendable {
    case standard = "standard"
    case letter = "letter"
    case none = "none"
}

/// Date display format for `[date]`.
public enum NNWDateFormat: String, CaseIterable, Hashable, Codable, Sendable {
    case abbreviated = "abbreviated"
    case numeric = "numeric"
    case long = "long"
    case weekday = "weekday"
    case complete = "complete"
    case monthDay = "month-day"
}

/// Built-in app shortcuts for `[app]`.
public enum NNWAppPreset: String, CaseIterable, Hashable, Codable, Sendable {
    case messages = "messages"
    case mail = "mail"
    case safari = "safari"
    case music = "music"
    case spotify = "spotify"
    case maps = "maps"
    case calendar = "calendar"
    case reminders = "reminders"
    case notes = "notes"
    case photos = "photos"
    case camera = "camera"
    case settings = "settings"
    case custom = "custom"
}

/// Target device for `[battery]`.
public enum NNWBatteryDevice: String, CaseIterable, Hashable, Codable, Sendable {
    case thisDevice = "this-device"
    case airpods = "airpods"
    case watch = "watch"
    case `case` = "case"
}

/// Display mode for `[battery]`.
public enum NNWBatteryDisplay: String, CaseIterable, Hashable, Codable, Sendable {
    case compact = "compact"
    case percent = "percent"
    case icon = "icon"
}

/// What a `[moon]` block shows: icon and phase name, icon only, name only, or icon and illuminated percent.
public enum NNWMoonDisplay: String, CaseIterable, Hashable, Codable, Sendable {
    case compact = "compact"
    case icon = "icon"
    case name = "name"
    case illumination = "illumination"
}

/// Metric type for `[health]`.
public enum NNWHealthMetric: String, CaseIterable, Hashable, Codable, Sendable {
    case steps = "steps"
    case activeEnergy = "active-energy"
    case distance = "distance"
    case flightsClimbed = "flights"
    case exercise = "exercise"
    case stand = "stand"
    case heartRate = "heart-rate"
    case restingHeartRate = "resting-heart-rate"
    case sleep = "sleep"
    case water = "water"
    case mindful = "mindful"
}

/// What tapping a `[contact]` block does.
public enum NNWContactAction: String, CaseIterable, Hashable, Codable, Sendable {
    case message = "message"
    case call = "call"
}

/// Stroke weight of a `[symbol]`.
public enum NNWSymbolWeight: String, CaseIterable, Hashable, Codable, Sendable {
    case ultralight = "ultralight"
    case thin = "thin"
    case light = "light"
    case regular = "regular"
    case medium = "medium"
    case semibold = "semibold"
    case bold = "bold"
    case heavy = "heavy"
    case black = "black"
}

/// How a `[symbol]` uses color. `palette` takes a second color (`rendering: palette #RRGGBB`).
public enum NNWSymbolRendering: String, CaseIterable, Hashable, Codable, Sendable {
    case monochrome = "monochrome"
    case hierarchical = "hierarchical"
    case palette = "palette"
    case multicolor = "multicolor"
}

/// Display style for `[health]`.
public enum NNWHealthDisplay: String, CaseIterable, Hashable, Codable, Sendable {
    case compact = "compact"
    case stacked = "stacked"
    case number = "number"
    case list = "list"
}

/// Display mode for `[weather]`.
public enum NNWWeatherDisplay: String, CaseIterable, Hashable, Codable, Sendable {
    case compact = "compact"
    case detailed = "detailed"
    case icon = "icon"
    case temperature = "temperature"
    case conditions = "conditions"
    case sunrise, sunset
    case autoSun = "auto"
}

/// Data provider preference for `[weather]`.
public enum NNWWeatherProvider: String, CaseIterable, Hashable, Codable, Sendable {
    case `default` = "default"
    case weatherKit = "weatherkit"
    case weatherGov = "weather-gov"
}

/// Temperature unit preference for `[weather]`.
public enum NNWTemperatureUnit: String, CaseIterable, Hashable, Codable, Sendable {
    case system = "system"
    case fahrenheit = "f"
    case celsius = "c"
}

/// Fixed location for `[weather]`.
public struct NNWWeatherPlace: Equatable, Hashable, Codable, Sendable {
    public var name: String
    public var latitude: Double
    public var longitude: Double

    public init(name: String, latitude: Double, longitude: Double) {
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
    }
}

/// Orientation for `[music]`.
public enum NNWMusicLayout: String, CaseIterable, Hashable, Codable, Sendable {
    case horizontal = "horizontal"
    case vertical = "vertical"
}

/// Artwork clipping shape for `[music]`.
public enum NNWMusicArtworkShape: String, CaseIterable, Hashable, Codable, Sendable {
    case rounded = "rounded"
    case circle = "circle"
    case square = "square"
}

/// Waveform style for `[music]`.
public enum NNWMusicWaveform: String, CaseIterable, Hashable, Codable, Sendable {
    case off = "off"
    case artwork = "artwork"
    case blockColor = "block-color"
    case classicPink = "classic-pink"
}

/// Card background style for `[music]`.
public enum NNWMusicCard: Equatable, Hashable, Sendable {
    case none
    case material
    case subtle
    case solid(NonoScriptColor)
}

/// Explicit badge style for `[music]`.
public enum NNWMusicExplicitBadge: String, CaseIterable, Hashable, Codable, Sendable {
    case none = "none"
    case short = "short"
    case full = "full"
}

/// Daily content mode for `[daily-content]`.
public enum NNWDailyContentKind: String, CaseIterable, Hashable, Codable, Sendable {
    case quote = "quote"
    case word = "word"
    case bibleVerse = "bible-verse"
}

/// A single block in a `.nnw` widget document.
public struct NNWBlock: Equatable, Sendable {
    // Common (§3.2)
    public var kind: NNWBlockKind
    public var id: String?
    /// Horizontal center coordinate in `0...100` (`0` = left, `100` = right).
    public var x: Double
    /// Vertical center coordinate in `0...100` (`0` = top, `100` = bottom).
    public var y: Double
    /// Font size (`8...96`) or graphic size (`24...320`) depending on `kind`.
    public var size: Double
    public var color: NonoScriptColor
    public var font: NNWFont
    /// Rotation angle in degrees (`-180...180`).
    public var rotation: Double
    public var isHidden: Bool
    /// Extra letter spacing as a fraction of font size (`-0.1...0.6`).
    public var letterSpacing: Double
    public var curve: NNWTextCurve
    public var gradient: NonoScriptColor?
    public var outline: NNWOutline?
    public var glow: NNWGlow?

    // Kind-specific (§3.3)
    public var text: String
    public var timeFormat: NNWTimeFormat
    public var timePeriod: NNWTimePeriod
    public var timeIsStacked: Bool
    public var timeIsAnalog: Bool
    /// `[time]` and `[world-clocks]`: second hand or `:SS`. Omitted in the file means no.
    public var timeShowsSeconds: Bool = false
    /// `[time]` analog dial, and world-clock faces. Omitted means `outline`.
    public var analogFace: NNWAnalogFace = .outline
    public var dialColor: NonoScriptColor?
    public var markersColor: NonoScriptColor?
    public var hourHandColor: NonoScriptColor?
    public var minuteHandColor: NonoScriptColor?
    public var secondHandColor: NonoScriptColor?
    /// `[world-clocks]`: draw dials instead of the text list.
    public var worldClocksShowFaces: Bool = false
    public var dateFormat: NNWDateFormat
    public var timeZone: String?
    public var worldClockZones: [String]
    public var image: String?
    public var imagePlayground = false
    public var drawing: String?
    public var shape: NNWShape
    public var itemCount: Int
    public var countdownDate: NonoScriptDate?
    public var label: String
    public var variableName: String
    public var dailyContentKind: NNWDailyContentKind
    public var locationShowsRegion: Bool
    public var url: String
    public var appPreset: NNWAppPreset
    public var appShowsLabel: Bool
    public var batteryDevice: NNWBatteryDevice
    public var batteryDisplay: NNWBatteryDisplay
    public var moonDisplay: NNWMoonDisplay
    public var healthMetric: NNWHealthMetric
    public var healthDisplay: NNWHealthDisplay
    /// Rows shown by `display: list` (up to 4).
    public var healthMetrics: [NNWHealthMetric]
    public var contactAction: NNWContactAction
    /// `[symbol]`: the SF Symbol's name, such as `star.fill`.
    public var symbolName: String
    public var symbolWeight: NNWSymbolWeight
    public var symbolRendering: NNWSymbolRendering
    /// `[symbol]` with `palette` rendering: the second color.
    public var symbolSecondary: NonoScriptColor?
    public var weatherDisplay: NNWWeatherDisplay
    public var weatherProvider: NNWWeatherProvider
    public var temperatureUnit: NNWTemperatureUnit
    public var weatherPlace: NNWWeatherPlace?
    public var musicLayout: NNWMusicLayout
    public var musicArtworkShape: NNWMusicArtworkShape
    public var musicArtworkOnly: Bool
    public var musicWaveform: NNWMusicWaveform
    public var musicCard: NNWMusicCard
    public var musicExplicitBadge: NNWMusicExplicitBadge
    public var musicControls: Bool
    public var musicFormatBadge: Bool
    public var musicRemote: Bool
    public var musicLyricsButton: Bool
    public var musicSyncBackground: Bool
    public var communityBlockID: String
    public var communityProperties: [String: String]

    public static let defaultCommunityBlockID = "dailyQuote"
    public static let defaultSymbolName = "star.fill"
    /// Longest symbol name kept; real names are well under this.
    public static let maxSymbolNameLength = 100
    public static let letterSpacingRange: ClosedRange<Double> = -0.1...0.6
    public static let itemCountRange: ClosedRange<Int> = 1...5

    /// A symbol name as written by Apple (lowercase letters, digits and dots, like `star.fill` or
    /// `1.circle`), or the default for anything else, so a file can't smuggle other text through it.
    public static func sanitizedSymbolName(_ raw: String) -> String {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let allowed = Set("abcdefghijklmnopqrstuvwxyz0123456789.")
        guard !name.isEmpty, name.count <= maxSymbolNameLength,
              name.allSatisfy(allowed.contains),
              !name.hasPrefix("."), !name.hasSuffix("."), !name.contains("..")
        else { return defaultSymbolName }
        return name
    }

    /// Normalizes a rotation angle into `[-180, 180]` rounded to `0.1` degrees.
    public static func normalizeAngle(_ degrees: Double) -> Double {
        guard degrees.isFinite else { return 0 }
        var angle = degrees.truncatingRemainder(dividingBy: 360)
        if angle > 180 { angle -= 360 } else if angle < -180 { angle += 360 }
        let rounded = (angle * 10).rounded() / 10
        return rounded == 0 ? 0 : rounded
    }

    public init(
        kind: NNWBlockKind,
        id: String? = nil,
        x: Double = 50,
        y: Double = 50,
        size: Double? = nil,
        color: NonoScriptColor = .black,
        font: NNWFont = .standard,
        rotation: Double = 0,
        isHidden: Bool = false,
        letterSpacing: Double = 0,
        curve: NNWTextCurve = .straight,
        gradient: NonoScriptColor? = nil,
        outline: NNWOutline? = nil,
        glow: NNWGlow? = nil,
        text: String = "",
        timeFormat: NNWTimeFormat = .system,
        timePeriod: NNWTimePeriod = .standard,
        timeIsStacked: Bool = false,
        timeIsAnalog: Bool = false,
        dateFormat: NNWDateFormat = .abbreviated,
        timeZone: String? = nil,
        worldClockZones: [String] = [],
        image: String? = nil,
        drawing: String? = nil,
        shape: NNWShape = .circle,
        itemCount: Int = 3,
        countdownDate: NonoScriptDate? = nil,
        label: String = "",
        variableName: String = "",
        dailyContentKind: NNWDailyContentKind = .quote,
        locationShowsRegion: Bool = true,
        url: String = "",
        appPreset: NNWAppPreset = .messages,
        appShowsLabel: Bool = true,
        batteryDevice: NNWBatteryDevice = .thisDevice,
        batteryDisplay: NNWBatteryDisplay = .compact,
        moonDisplay: NNWMoonDisplay = .compact,
        healthMetric: NNWHealthMetric = .steps,
        healthDisplay: NNWHealthDisplay = .compact,
        healthMetrics: [NNWHealthMetric] = [],
        contactAction: NNWContactAction = .message,
        symbolName: String = defaultSymbolName,
        symbolWeight: NNWSymbolWeight = .regular,
        symbolRendering: NNWSymbolRendering = .monochrome,
        symbolSecondary: NonoScriptColor? = nil,
        weatherDisplay: NNWWeatherDisplay = .compact,
        weatherProvider: NNWWeatherProvider = .default,
        temperatureUnit: NNWTemperatureUnit = .system,
        weatherPlace: NNWWeatherPlace? = nil,
        musicLayout: NNWMusicLayout = .horizontal,
        musicArtworkShape: NNWMusicArtworkShape = .rounded,
        musicArtworkOnly: Bool = false,
        musicWaveform: NNWMusicWaveform = .artwork,
        musicCard: NNWMusicCard = .none,
        musicExplicitBadge: NNWMusicExplicitBadge = .none,
        musicControls: Bool = true,
        musicFormatBadge: Bool = false,
        musicRemote: Bool = false,
        musicLyricsButton: Bool = true,
        musicSyncBackground: Bool = false,
        communityBlockID: String = defaultCommunityBlockID,
        communityProperties: [String: String] = [:]
    ) {
        self.kind = kind
        self.id = id
        self.x = x
        self.y = y
        self.size = size ?? kind.defaultSize
        self.color = color
        self.font = font
        self.rotation = Self.normalizeAngle(rotation)
        self.isHidden = isHidden
        self.letterSpacing = letterSpacing
        self.curve = curve
        self.gradient = gradient
        self.outline = outline
        self.glow = glow
        self.text = text
        self.timeFormat = timeFormat
        self.timePeriod = timePeriod
        self.timeIsStacked = timeIsStacked
        self.timeIsAnalog = timeIsAnalog
        self.dateFormat = dateFormat
        self.timeZone = timeZone
        self.worldClockZones = worldClockZones
        self.image = image
        self.drawing = drawing
        self.shape = shape
        self.itemCount = itemCount
        self.countdownDate = countdownDate
        self.label = label
        self.variableName = variableName
        self.dailyContentKind = dailyContentKind
        self.locationShowsRegion = locationShowsRegion
        self.url = url
        self.appPreset = appPreset
        self.appShowsLabel = appShowsLabel
        self.batteryDevice = batteryDevice
        self.batteryDisplay = batteryDisplay
        self.moonDisplay = moonDisplay
        self.healthMetric = healthMetric
        self.healthDisplay = healthDisplay
        self.healthMetrics = healthMetrics
        self.contactAction = contactAction
        self.symbolName = symbolName
        self.symbolWeight = symbolWeight
        self.symbolRendering = symbolRendering
        self.symbolSecondary = symbolSecondary
        self.weatherDisplay = weatherDisplay
        self.weatherProvider = weatherProvider
        self.temperatureUnit = temperatureUnit
        self.weatherPlace = weatherPlace
        self.musicLayout = musicLayout
        self.musicArtworkShape = musicArtworkShape
        self.musicArtworkOnly = musicArtworkOnly
        self.musicWaveform = musicWaveform
        self.musicCard = musicCard
        self.musicExplicitBadge = musicExplicitBadge
        self.musicControls = musicControls
        self.musicFormatBadge = musicFormatBadge
        self.musicRemote = musicRemote
        self.musicLyricsButton = musicLyricsButton
        self.musicSyncBackground = musicSyncBackground
        self.communityBlockID = communityBlockID
        self.communityProperties = communityProperties
    }
}

// MARK: - Rule Section

/// How multiple `when:` conditions on a rule combine.
public enum NNWMatchMode: String, CaseIterable, Hashable, Codable, Sendable {
    case all = "all"
    case any = "any"
}

/// Weather condition category for `when: weather <category>`.
public enum NNWWeatherConditionCategory: String, CaseIterable, Hashable, Codable, Sendable {
    case clear = "clear"
    case cloudy = "cloudy"
    case rain = "rain"
    case snow = "snow"
    case storm = "storm"
    case fog = "fog"
    case windy = "windy"
}

/// Weather alert filter for `when: alert <filter>`.
public enum NNWWeatherAlertFilter: String, CaseIterable, Hashable, Codable, Sendable {
    case any = "any"
    case tornado = "tornado"
    case thunderstorm = "thunderstorm"
    case flood = "flood"
    case winter = "winter"
    case heat = "heat"
    case wind = "wind"
    case fire = "fire"
    case hurricane = "hurricane"
}

/// Comparison operator for `when: temperature <op> <n> <f|c>`.
public enum NNWTemperatureComparison: String, CaseIterable, Hashable, Codable, Sendable {
    case below = "below"
    case atOrBelow = "at-or-below"
    case equal = "equal"
    case atOrAbove = "at-or-above"
    case above = "above"
}

/// Explicit temperature unit for a temperature rule condition (`f` or `c`).
public enum NNWTemperatureRuleUnit: String, CaseIterable, Hashable, Codable, Sendable {
    case fahrenheit = "f"
    case celsius = "c"
}

/// A single `when:` condition inside `[rule]`.
public enum NNWCondition: Equatable, Hashable, Sendable {
    case timeAfter(NonoScriptTime)
    case timeBefore(NonoScriptTime)
    case batteryBelow(Int)
    case charging
    case weather(NNWWeatherConditionCategory)
    case alert(NNWWeatherAlertFilter)
    case temperature(comparison: NNWTemperatureComparison, threshold: Int, unit: NNWTemperatureRuleUnit)

    public static let `default`: NNWCondition = .timeAfter(NonoScriptTime(hour: 18, minute: 0))
}

/// Action executed when a `[rule]` matches (`do:`).
public enum NNWAction: Equatable, Hashable, Sendable {
    case hide(blockID: String)
    case changeColor(blockID: String, color: NonoScriptColor)
    case changeText(blockID: String, text: String)
    case changeBackground(color: NonoScriptColor)
    case switchWidget(widgetID: UUID)

    public static let `default`: NNWAction = .changeBackground(color: .black)
}

/// A single `[rule]` automation section.
public struct NNWRule: Equatable, Sendable {
    public var isEnabled: Bool
    public var conditions: [NNWCondition]
    public var match: NNWMatchMode
    public var action: NNWAction

    public init(
        isEnabled: Bool = true,
        conditions: [NNWCondition] = [.default],
        match: NNWMatchMode = .all,
        action: NNWAction = .default
    ) {
        self.isEnabled = isEnabled
        self.conditions = conditions.isEmpty ? [.default] : conditions
        self.match = match
        self.action = action
    }
}

// MARK: - Live Activity Section

/// One Dynamic Island leading or trailing item.
public enum NNWLiveActivityItem: Equatable, Hashable, Sendable {
    case none
    case symbol(name: String, color: NonoScriptColor = .white)
    case text(String, color: NonoScriptColor = .white)
    case countdown(NonoScriptDate, color: NonoScriptColor = .white)
    case temperature(color: NonoScriptColor = .white)
    case weatherIcon(color: NonoScriptColor = .white)

    public static let defaultLeading: NNWLiveActivityItem = .symbol(name: "star.fill", color: .white)
    public static let defaultTrailing: NNWLiveActivityItem = .none
}

/// Options declared in `[live-activity]`.
public struct NNWLiveActivity: Equatable, Hashable, Sendable {
    public var leading: NNWLiveActivityItem
    public var trailing: NNWLiveActivityItem

    public init(
        leading: NNWLiveActivityItem = .defaultLeading,
        trailing: NNWLiveActivityItem = .defaultTrailing
    ) {
        self.leading = leading
        self.trailing = trailing
    }
}

// MARK: - Watch Section

/// Apple Watch complication layout kinds (`[watch]` `layout:`).
public enum NNWWatchLayout: String, CaseIterable, Hashable, Codable, Sendable {
    case circularImage = "circular-image"
    case closedGauge = "closed-gauge"
    case openGauge = "open-gauge"
    case circularStack = "circular-stack"
    case circularCurvedText = "circular-curved-text"
    case cornerImage = "corner-image"
    case cornerTextImage = "corner-text-image"
    case cornerGauge = "corner-gauge"
    case rectangularBody = "rectangular-body"
    case rectangularGauge = "rectangular-gauge"
    case rectangularImage = "rectangular-image"
}

/// Time span for a Watch Time gauge (`[watch]` `source-span:`).
public enum NNWWatchTimeSpan: String, CaseIterable, Hashable, Codable, Sendable {
    case minute = "minute"
    case hour = "hour"
}

/// Options declared in `[watch]`.
public struct NNWWatch: Equatable, Hashable, Sendable {
    public var layout: NNWWatchLayout?
    public var sourceBlockID: String?
    public var sourceSpan: NNWWatchTimeSpan
    public var hideSource: Bool?
    public var slots: Bool?

    public init(
        layout: NNWWatchLayout? = nil,
        sourceBlockID: String? = nil,
        sourceSpan: NNWWatchTimeSpan = .minute,
        hideSource: Bool? = nil,
        slots: Bool? = nil
    ) {
        self.layout = layout
        self.sourceBlockID = sourceBlockID
        self.sourceSpan = sourceSpan
        self.hideSource = hideSource
        self.slots = slots
    }
}

// MARK: - Asset Section

/// Supported embedded binary payload types for `[asset <name> <type>]`.
public enum NNWAssetType: String, CaseIterable, Hashable, Codable, Sendable {
    case jpg = "jpg"
    case png = "png"
    case drawing = "drawing"
}

/// An embedded binary asset (photo or PencilKit drawing).
public struct NNWAsset: Equatable, Hashable, Sendable {
    public var name: String
    public var type: NNWAssetType
    public var data: Data

    public init(name: String, type: NNWAssetType, data: Data) {
        self.name = name
        self.type = type
        self.data = data
    }
}

// MARK: - Grid Section

/// One cell's own background in `[grid]`.
public enum NNWGridFill: Equatable, Hashable, Sendable {
    case color(NonoScriptColor)
    case gradient(NonoScriptColor, NonoScriptColor)
    /// An `[asset name image]` section's name.
    case photo(asset: String)
}

/// A filled cell. `column` and `row` count from 0 here and from 1 in the file.
public struct NNWGridCell: Equatable, Hashable, Sendable {
    public var column: Int
    public var row: Int
    public var fill: NNWGridFill

    public init(column: Int, row: Int, fill: NNWGridFill) {
        self.column = column
        self.row = row
        self.fill = fill
    }
}

/// Rows and columns on the widget's background (`[grid]`).
public struct NNWGrid: Equatable, Hashable, Sendable {
    public static let countRange = 1...4
    public static let spacingRange = 0.0...12.0
    public static let cornerRange = 0.0...16.0

    public var columns: Int
    public var rows: Int
    /// Points at the widget's own size.
    public var spacing: Double
    public var corners: Double
    public var cells: [NNWGridCell]

    public init(columns: Int = 2, rows: Int = 2, spacing: Double = 0, corners: Double = 0, cells: [NNWGridCell] = []) {
        self.columns = min(max(columns, Self.countRange.lowerBound), Self.countRange.upperBound)
        self.rows = min(max(rows, Self.countRange.lowerBound), Self.countRange.upperBound)
        self.spacing = min(max(spacing, Self.spacingRange.lowerBound), Self.spacingRange.upperBound)
        self.corners = min(max(corners, Self.cornerRange.lowerBound), Self.cornerRange.upperBound)
        self.cells = cells
    }
}
