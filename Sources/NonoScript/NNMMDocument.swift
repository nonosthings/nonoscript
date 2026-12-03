import Foundation

/// Mood values supported by `.nnmm` v1.
public enum NNMMMood: String, CaseIterable, Hashable, Codable, Sendable {
    case neutral
    case calm
    case chill
    case happy
    case dreamy
    case romantic
    case nostalgic
    case ethereal
    case sad
    case hype
    case triumphant
    case anger
    case intense
    case dark
}

/// Optional cover-art color hint for a mood section.
public enum NNMMHint: String, CaseIterable, Hashable, Codable, Sendable {
    case dominant
    case lightest
    case darkest
    case vivid
}

/// A single timed mood section in a `.nnmm` file (`[mood start-end hint?]`).
public struct NNMMSection: Equatable, Hashable, Codable, Sendable {
    public var mood: NNMMMood
    /// Start timestamp in seconds from track beginning.
    public var start: TimeInterval
    /// End timestamp in seconds from track beginning (`end > start`).
    public var end: TimeInterval
    /// Optional color palette hint overriding the mood's default pick.
    public var hint: NNMMHint?

    public init(mood: NNMMMood, start: TimeInterval, end: TimeInterval, hint: NNMMHint? = nil) {
        self.mood = mood
        self.start = start
        self.end = end
        self.hint = hint
    }
}

/// Complete parsed or constructed `.nnmm` music mood document.
public struct NNMMDocument: Equatable, Hashable, Codable, Sendable {
    /// The primary track title.
    public var title: String
    /// Alternate release titles for the same recording (written as `title: [Title 1], [Title 2]`).
    public var otherTitles: [String]
    /// Track artist name.
    public var artist: String
    /// Optional recording ISRC (normalized to uppercase).
    public var isrc: String?
    /// Optional tempo in beats per minute (`20...300`).
    public var bpm: Double?
    /// Timed mood sections, ordered by `start`.
    public var sections: [NNMMSection]

    public static let bpmRange: ClosedRange<Double> = 20...300

    public init(
        title: String,
        otherTitles: [String] = [],
        artist: String,
        isrc: String? = nil,
        bpm: Double? = nil,
        sections: [NNMMSection]
    ) {
        self.title = title
        self.otherTitles = otherTitles
        self.artist = artist
        self.isrc = isrc
        self.bpm = bpm
        self.sections = sections
    }

    /// Primary title followed by any alternate titles.
    public var allTitles: [String] {
        [title] + otherTitles
    }

    /// Returns the first section covering `position` seconds, if any.
    public func section(at position: TimeInterval) -> NNMMSection? {
        sections.first { position >= $0.start && position <= $0.end }
    }

    /// Returns the next section boundary timestamp strictly after `position`.
    public func nextBoundary(after position: TimeInterval) -> TimeInterval? {
        sections.flatMap { [$0.start, $0.end] }.filter { $0 > position }.min()
    }

    /// Formats seconds as `m:ss` or `h:mm:ss` (`91` → `"1:31"`, `3723` → `"1:02:03"`).
    public static func formatTimestamp(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        let hours = total / 3600
        let minutes = (total / 60) % 60
        let secs = total % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, secs)
            : String(format: "%d:%02d", minutes, secs)
    }

    /// Parses `m:ss` or `h:mm:ss` into seconds (`"1:31"` → `91`, `"1:02:03"` → `3723`).
    public static func parseTimestamp(_ text: String) -> TimeInterval? {
        let parts = text.split(separator: ":", omittingEmptySubsequences: false)
        guard (2...3).contains(parts.count) else { return nil }
        guard parts.dropFirst().allSatisfy({ $0.count == 2 }) else { return nil }
        var values: [Int] = []
        values.reserveCapacity(parts.count)
        for part in parts {
            guard !part.isEmpty, let n = Int(part), n >= 0 else { return nil }
            values.append(n)
        }
        guard values.dropFirst().allSatisfy({ $0 < 60 }) else { return nil }
        let totalSeconds = values.reduce(0) { $0 * 60 + $1 }
        return TimeInterval(totalSeconds)
    }
}

/// Result returned by ``NNMMReader`` including forward-compatibility diagnostics.
public struct NNMMParseResult: Equatable, Sendable {
    public var document: NNMMDocument
    /// Version declared in `nonoscript: <version>` (or `0` if parsed with `requireHeader: false` and no header).
    public var formatVersion: Int
    /// Number of mood sections skipped because their mood name was unrecognized.
    public var skippedSectionCount: Int
    /// Unrecognized mood names skipped during parsing, in order encountered.
    public var skippedMoodNames: [String]

    /// True when the file declares a newer `nonoscript:` version than ``NonoScript/currentVersion``.
    public var isNewerVersion: Bool {
        formatVersion > NonoScript.currentVersion
    }

    public init(
        document: NNMMDocument,
        formatVersion: Int,
        skippedSectionCount: Int = 0,
        skippedMoodNames: [String] = []
    ) {
        self.document = document
        self.formatVersion = formatVersion
        self.skippedSectionCount = skippedSectionCount
        self.skippedMoodNames = skippedMoodNames
    }
}
