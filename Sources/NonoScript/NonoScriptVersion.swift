import Foundation

/// Top-level constants for the NonoScript specification.
public enum NonoScript {
    /// The NonoScript specification version implemented by this package.
    public static let currentVersion: Int = 1

    /// Noah's signature header comment included by writers in `.nnw` files.
    public static let signatureComment: String = "# have fun exploring and modifying, friend - Noah :)"
}

/// Resource limits enforced when reading or writing NonoScript files.
public enum NonoScriptLimits {
    /// Maximum total encoded file size in bytes (50 MB).
    public static let maxFileBytes: Int = 50 * 1024 * 1024
    /// Maximum number of `[asset]` sections in a single file.
    public static let maxAssetCount: Int = 24
    /// Maximum number of block sections in a single `.nnw` file.
    public static let maxBlockCount: Int = 200
    /// Maximum number of `[rule]` sections in a single `.nnw` file.
    public static let maxRuleCount: Int = 100
    /// Maximum decoded byte size of a single `[asset]` payload (10 MB).
    public static let maxAssetBytes: Int = 10 * 1024 * 1024
    /// Line wrap width for base64 asset payloads written by serializers.
    public static let base64LineWidth: Int = 76
}

/// Errors thrown when parsing or writing invalid NonoScript documents.
public enum NonoScriptError: Error, Equatable, Sendable, LocalizedError {
    case invalidUTF8
    case fileTooLarge(byteCount: Int, limit: Int)
    case missingHeader
    case invalidHeader(line: Int, content: String)
    case invalidLine(line: Int, content: String)
    case propertyOutsideSection(line: Int, content: String)
    case unterminatedMultilineString(line: Int)
    case unterminatedQuotedString(line: Int, content: String)
    case missingWidgetSection
    case duplicateWidgetSection(line: Int)
    case invalidAssetHeader(line: Int, content: String)
    case invalidAssetBase64(name: String)
    case tooManyAssets(count: Int, limit: Int)
    case tooManyBlocks(count: Int, limit: Int)
    case tooManyRules(count: Int, limit: Int)
    case assetTooLarge(name: String, byteCount: Int, limit: Int)
    case missingTitleOrArtist
    case invalidMoodSection(line: Int, content: String)
    case noMoodSections

    public var errorDescription: String? {
        switch self {
        case .invalidUTF8:
            "File is not valid UTF-8 text."
        case let .fileTooLarge(byteCount, limit):
            "File size (\(byteCount) bytes) exceeds the limit of \(limit) bytes."
        case .missingHeader:
            "Missing required `nonoscript: <version>` header."
        case let .invalidHeader(line, content):
            "Invalid `nonoscript` header on line \(line): \(content)"
        case let .invalidLine(line, content):
            "Could not parse line \(line): \(content)"
        case let .propertyOutsideSection(line, content):
            "Property outside any section on line \(line): \(content)"
        case let .unterminatedMultilineString(line):
            "Unterminated multi-line string starting on line \(line)."
        case let .unterminatedQuotedString(line, content):
            "Unterminated quoted string on line \(line): \(content)"
        case .missingWidgetSection:
            "Missing required `[widget]` section."
        case let .duplicateWidgetSection(line):
            "Duplicate `[widget]` section on line \(line)."
        case let .invalidAssetHeader(line, content):
            "Invalid `[asset]` header on line \(line): \(content)"
        case let .invalidAssetBase64(name):
            "Asset `\(name)` contains invalid base64 data."
        case let .tooManyAssets(count, limit):
            "Document contains \(count) assets, exceeding the limit of \(limit)."
        case let .tooManyBlocks(count, limit):
            "Document contains \(count) blocks, exceeding the limit of \(limit)."
        case let .tooManyRules(count, limit):
            "Document contains \(count) rules, exceeding the limit of \(limit)."
        case let .assetTooLarge(name, byteCount, limit):
            "Asset `\(name)` (\(byteCount) bytes) exceeds the limit of \(limit) bytes."
        case .missingTitleOrArtist:
            "Missing required `title` or `artist` metadata."
        case let .invalidMoodSection(line, content):
            "Invalid mood section on line \(line): \(content)"
        case .noMoodSections:
            "Mood file contains no mood sections."
        }
    }
}

/// Platform-independent sRGB color represented as 8-bit channels (`#RRGGBB`).
public struct NonoScriptColor: Hashable, Codable, Sendable, CustomStringConvertible {
    public var red: UInt8
    public var green: UInt8
    public var blue: UInt8

    public static let white = Self(red: 255, green: 255, blue: 255)
    public static let black = Self(red: 0, green: 0, blue: 0)
    public static let blueAccent = Self(red: 0, green: 122, blue: 255)

    public init(red: UInt8, green: UInt8, blue: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// Initializes from normalized `0.0...1.0` sRGB channel components.
    public init(redComponent: Double, greenComponent: Double, blueComponent: Double) {
        func clampToByte(_ value: Double) -> UInt8 {
            guard value.isFinite else { return 0 }
            let clamped = min(max(value, 0), 1)
            return UInt8((clamped * 255).rounded())
        }
        self.red = clampToByte(redComponent)
        self.green = clampToByte(greenComponent)
        self.blue = clampToByte(blueComponent)
    }

    /// Parses `#RRGGBB` or `#RGB` (case-insensitive).
    public init?(hex: String) {
        let trimmed = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("#") else { return nil }
        let digits = String(trimmed.dropFirst())
        if digits.count == 6, let value = UInt32(digits, radix: 16) {
            self.red = UInt8((value >> 16) & 0xFF)
            self.green = UInt8((value >> 8) & 0xFF)
            self.blue = UInt8(value & 0xFF)
        } else if digits.count == 3, let value = UInt32(digits, radix: 16) {
            let r = UInt8((value >> 8) & 0xF)
            let g = UInt8((value >> 4) & 0xF)
            let b = UInt8(value & 0xF)
            self.red = r * 17
            self.green = g * 17
            self.blue = b * 17
        } else {
            return nil
        }
    }

    public var redComponent: Double { Double(red) / 255.0 }
    public var greenComponent: Double { Double(green) / 255.0 }
    public var blueComponent: Double { Double(blue) / 255.0 }

    /// Canonical uppercase `#RRGGBB` string.
    public var hexString: String {
        String(format: "#%02X%02X%02X", red, green, blue)
    }

    public var description: String { hexString }
}

/// Local-time date value written as `YYYY-MM-DD` or `YYYY-MM-DD HH:MM`.
public struct NonoScriptDate: Hashable, Codable, Sendable, CustomStringConvertible {
    public var year: Int
    public var month: Int
    public var day: Int
    public var hour: Int?
    public var minute: Int?

    public init(year: Int, month: Int, day: Int, hour: Int? = nil, minute: Int? = nil) {
        self.year = min(max(year, 1), 9999)
        self.month = min(max(month, 1), 12)
        self.day = min(max(day, 1), 31)
        if let hour, let minute {
            self.hour = min(max(hour, 0), 23)
            self.minute = min(max(minute, 0), 59)
        } else {
            self.hour = nil
            self.minute = nil
        }
    }

    /// Creates a `NonoScriptDate` from a `Foundation.Date` in the given time zone.
    public init(date: Date, includeTime: Bool = false, timeZone: TimeZone = .current) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        self.year = comps.year ?? 2026
        self.month = comps.month ?? 1
        self.day = comps.day ?? 1
        if includeTime {
            self.hour = comps.hour ?? 0
            self.minute = comps.minute ?? 0
        } else {
            self.hour = nil
            self.minute = nil
        }
    }

    /// Parses `YYYY-MM-DD` or `YYYY-MM-DD HH:MM`.
    public init?(string: String) {
        let parts = string.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: " ", omittingEmptySubsequences: true)
        guard parts.count == 1 || parts.count == 2 else { return nil }
        let dateParts = parts[0].split(separator: "-", omittingEmptySubsequences: false)
        guard dateParts.count == 3,
              dateParts[0].count == 4,
              dateParts[1].count == 2,
              dateParts[2].count == 2,
              let year = Int(dateParts[0]),
              let month = Int(dateParts[1]), (1...12).contains(month),
              let day = Int(dateParts[2]), (1...31).contains(day)
        else { return nil }

        if parts.count == 2 {
            guard let time = NonoScriptTime(string: String(parts[1])) else { return nil }
            self.init(year: year, month: month, day: day, hour: time.hour, minute: time.minute)
        } else {
            self.init(year: year, month: month, day: day)
        }
    }

    /// Converts this local date to a `Foundation.Date` in the specified time zone.
    public func toDate(in timeZone: TimeZone = .current) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = hour ?? 0
        comps.minute = minute ?? 0
        comps.second = 0
        return calendar.date(from: comps)
    }

    public var formattedString: String {
        let base = String(format: "%04d-%02d-%02d", year, month, day)
        if let hour, let minute {
            return "\(base) \(String(format: "%02d:%02d", hour, minute))"
        }
        return base
    }

    public var description: String { formattedString }
}

/// 24-hour local time value written as `HH:MM`.
public struct NonoScriptTime: Hashable, Codable, Sendable, CustomStringConvertible {
    public var hour: Int
    public var minute: Int

    public init(hour: Int, minute: Int) {
        self.hour = min(max(hour, 0), 23)
        self.minute = min(max(minute, 0), 59)
    }

    /// Parses `H:MM` or `HH:MM` (24-hour).
    public init?(string: String) {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2,
              (1...2).contains(parts[0].count),
              parts[1].count == 2,
              let hour = Int(parts[0]), (0...23).contains(hour),
              let minute = Int(parts[1]), (0...59).contains(minute)
        else { return nil }
        self.hour = hour
        self.minute = minute
    }

    public var formattedString: String {
        String(format: "%02d:%02d", hour, minute)
    }

    public var description: String { formattedString }
}
