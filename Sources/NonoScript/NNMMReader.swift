import Foundation

/// Parses `.nnmm` (and optionally headerless legacy `.wbmm`) music mood files.
public enum NNMMReader {
    /// Parses a `.nnmm` file from UTF-8 `Data`.
    public static func parse(_ data: Data, requireHeader: Bool = true) throws -> NNMMParseResult {
        if data.count > NonoScriptLimits.maxFileBytes {
            throw NonoScriptError.fileTooLarge(
                byteCount: data.count,
                limit: NonoScriptLimits.maxFileBytes
            )
        }
        guard let text = String(data: data, encoding: .utf8) else {
            throw NonoScriptError.invalidUTF8
        }
        return try parse(text, requireHeader: requireHeader)
    }

    /// Parses a `.nnmm` file from a UTF-8 `String`.
    ///
    /// - Parameters:
    ///   - text: UTF-8 source text.
    ///   - requireHeader: When `true` (default), requires a leading `nonoscript: <version>` line.
    ///     Pass `false` to also accept legacy `.wbmm` files without a header.
    public static func parse(_ text: String, requireHeader: Bool = true) throws -> NNMMParseResult {
        if text.utf8.count > NonoScriptLimits.maxFileBytes {
            throw NonoScriptError.fileTooLarge(
                byteCount: text.utf8.count,
                limit: NonoScriptLimits.maxFileBytes
            )
        }

        let lines = NonoScriptSyntax.splitLines(text)
        let header = try NonoScriptSyntax.parseHeader(from: lines, requireHeader: requireHeader)
        let version = header?.version ?? 0
        let startIndex = header?.nextIndex ?? 0

        var metadata: [String: String] = [:]
        var sections: [NNMMSection] = []
        var skippedMoodNames: [String] = []

        for index in startIndex..<lines.count {
            let lineNumber = index + 1
            var rawLine = lines[index]
            if index == 0, rawLine.hasPrefix("\u{FEFF}") {
                rawLine.removeFirst()
            }
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }

            if line.hasPrefix("[") {
                try parseSectionLine(
                    line,
                    lineNumber: lineNumber,
                    sections: &sections,
                    skippedMoodNames: &skippedMoodNames
                )
            } else if let colon = line.firstIndex(of: ":") {
                let key = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
                let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                if !key.isEmpty {
                    metadata[key] = value
                }
            } else {
                throw NonoScriptError.invalidLine(line: lineNumber, content: line)
            }
        }

        let rawTitle = metadata["title"] ?? ""
        let titles = try parseTitles(rawTitle)
        let rawArtist = metadata["artist"] ?? ""
        let artist = rawArtist.hasPrefix("\"")
            ? (try NonoScriptSyntax.unquoteIfNeeded(rawArtist))
            : rawArtist

        guard let title = titles.first, !title.isEmpty, !artist.isEmpty else {
            throw NonoScriptError.missingTitleOrArtist
        }

        if sections.isEmpty && skippedMoodNames.isEmpty {
            throw NonoScriptError.noMoodSections
        }

        let isrc: String? = metadata["isrc"].flatMap { value in
            let cleaned = value.trimmingCharacters(in: .whitespaces).uppercased()
            return cleaned.isEmpty ? nil : cleaned
        }

        let bpm: Double? = metadata["bpm"].flatMap { value in
            guard let parsed = Double(value), parsed.isFinite, NNMMDocument.bpmRange.contains(parsed) else {
                return nil
            }
            return parsed
        }

        let sortedSections = sections.enumerated()
            .sorted { lhs, rhs in
                if lhs.element.start != rhs.element.start {
                    return lhs.element.start < rhs.element.start
                }
                return lhs.offset < rhs.offset
            }
            .map(\.element)

        let document = NNMMDocument(
            title: title,
            otherTitles: titles.count > 1 ? Array(titles.dropFirst()) : [],
            artist: artist,
            isrc: isrc,
            bpm: bpm,
            sections: sortedSections
        )
        return NNMMParseResult(
            document: document,
            formatVersion: version,
            skippedSectionCount: skippedMoodNames.count,
            skippedMoodNames: skippedMoodNames
        )
    }

    // MARK: - Helpers

    /// Parses single-title (`Euphoria`) or bracketed multi-title (`[Euphoria], [Euphoria (Deluxe Edition)]`).
    private static func parseTitles(_ value: String) throws -> [String] {
        let trimmed = value.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return [] }
        if trimmed.hasPrefix("\"") {
            let unquoted = try NonoScriptSyntax.unquoteIfNeeded(trimmed)
            return unquoted.isEmpty ? [] : [unquoted]
        }
        guard trimmed.hasPrefix("[") else {
            return [trimmed]
        }
        var titles: [String] = []
        var depth = 0
        var current = ""
        for ch in trimmed {
            if ch == "[" {
                depth += 1
                if depth == 1 {
                    current = ""
                    continue
                }
            } else if ch == "]" {
                depth -= 1
                if depth == 0 {
                    let candidate = current.trimmingCharacters(in: .whitespaces)
                    if !candidate.isEmpty {
                        titles.append(candidate)
                    }
                    continue
                }
                if depth < 0 { break }
            }
            if depth >= 1 {
                current.append(ch)
            }
        }
        return titles
    }

    /// Parses one or more `[mood start-end hint?]` sections on a single line.
    private static func parseSectionLine(
        _ line: String,
        lineNumber: Int,
        sections: inout [NNMMSection],
        skippedMoodNames: inout [String]
    ) throws {
        var index = line.startIndex
        var parsedAny = false

        while index < line.endIndex {
            while index < line.endIndex, line[index].isWhitespace {
                index = line.index(after: index)
            }
            guard index < line.endIndex else { break }

            guard line[index] == "[" else {
                throw NonoScriptError.invalidMoodSection(line: lineNumber, content: line)
            }
            let bodyStart = line.index(after: index)
            guard let closeIndex = line[bodyStart...].firstIndex(of: "]") else {
                throw NonoScriptError.invalidMoodSection(line: lineNumber, content: line)
            }
            let body = String(line[bodyStart..<closeIndex]).trimmingCharacters(in: .whitespaces)
            parsedAny = true

            if let section = try parseSectionBody(body, lineNumber: lineNumber, skippedMoodNames: &skippedMoodNames) {
                sections.append(section)
            }

            index = line.index(after: closeIndex)
        }

        if !parsedAny {
            throw NonoScriptError.invalidMoodSection(line: lineNumber, content: line)
        }
    }

    private static func parseSectionBody(
        _ body: String,
        lineNumber: Int,
        skippedMoodNames: inout [String]
    ) throws -> NNMMSection? {
        let parts = body.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard (2...3).contains(parts.count) else {
            throw NonoScriptError.invalidMoodSection(line: lineNumber, content: "[\(body)]")
        }

        let rangeParts = parts[1].split(separator: "-", omittingEmptySubsequences: false).map(String.init)
        guard rangeParts.count == 2,
              let start = NNMMDocument.parseTimestamp(rangeParts[0]),
              let end = NNMMDocument.parseTimestamp(rangeParts[1]),
              end > start
        else {
            throw NonoScriptError.invalidMoodSection(line: lineNumber, content: "[\(body)]")
        }

        let moodName = parts[0].lowercased()
        guard let mood = NNMMMood(rawValue: moodName) else {
            // Forward-compatibility rule (SPEC.md §5.3): skip and count unknown moods.
            skippedMoodNames.append(moodName)
            return nil
        }

        // Unknown hints are ignored (treated as nil) per SPEC.md §5.3.
        let hint: NNMMHint? = parts.count == 3 ? NNMMHint(rawValue: parts[2].lowercased()) : nil
        return NNMMSection(mood: mood, start: start, end: end, hint: hint)
    }
}
