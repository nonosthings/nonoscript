import Foundation

/// A single parsed `key: value` entry inside a NonoScript section.
public struct NonoScriptProperty: Equatable, Sendable {
    /// Lowercased property key.
    public var key: String
    /// Raw trimmed value string (for single-line properties) or decoded literal lines (for `"""` multi-line strings).
    public var rawValue: String
    /// True when the value was written using a `"""` multi-line block.
    public var isMultiline: Bool
    /// 1-based line number where this property started.
    public var line: Int

    public init(key: String, rawValue: String, isMultiline: Bool = false, line: Int = 1) {
        self.key = key
        self.rawValue = rawValue
        self.isMultiline = isMultiline
        self.line = line
    }
}

/// A parsed `[name args...]` section in a NonoScript document.
public struct NonoScriptSection: Equatable, Sendable {
    /// Lowercased section name (first token inside `[...]`).
    public var name: String
    /// Additional space-separated arguments from `[name arg1 arg2...]`.
    public var arguments: [String]
    /// Properties declared inside this section (for normal sections).
    public var properties: [NonoScriptProperty]
    /// Raw non-comment lines inside raw-body sections (such as `[asset ...]`).
    public var rawLines: [String]
    /// 1-based line number of the `[section]` header.
    public var line: Int

    public init(
        name: String,
        arguments: [String] = [],
        properties: [NonoScriptProperty] = [],
        rawLines: [String] = [],
        line: Int = 1
    ) {
        self.name = name
        self.arguments = arguments
        self.properties = properties
        self.rawLines = rawLines
        self.line = line
    }
}

/// Low-level parsed representation of any section-based NonoScript file (`.nnw` and future `.nns`).
public struct NonoScriptRawDocument: Equatable, Sendable {
    /// Version number from the `nonoscript: <version>` header.
    public var version: Int
    /// Ordered sections in the document.
    public var sections: [NonoScriptSection]

    public init(version: Int, sections: [NonoScriptSection]) {
        self.version = version
        self.sections = sections
    }
}

/// A single token extracted from a structured property value.
public struct NonoScriptValueToken: Equatable, Sendable {
    public var text: String
    public var wasQuoted: Bool

    public init(text: String, wasQuoted: Bool) {
        self.text = text
        self.wasQuoted = wasQuoted
    }
}

/// Tokenizer and low-level syntax utilities shared across NonoScript formats.
public enum NonoScriptSyntax {
    /// Splits text into lines handling both `\r\n` and `\n`.
    public static func splitLines(_ text: String) -> [String] {
        let normalized = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        return normalized.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    }

    /// Parses the leading `nonoscript: <version>` header from lines, returning the version and the next line index.
    public static func parseHeader(
        from lines: [String],
        requireHeader: Bool = true
    ) throws -> (version: Int, nextIndex: Int)? {
        var index = 0
        // Strip optional UTF-8 BOM from first line if present.
        while index < lines.count {
            var raw = lines[index]
            if index == 0, raw.hasPrefix("\u{FEFF}") {
                raw.removeFirst()
            }
            let trimmed = raw.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") {
                index += 1
                continue
            }
            if let colon = trimmed.firstIndex(of: ":") {
                let key = trimmed[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
                let value = trimmed[trimmed.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                if key == "nonoscript" {
                    guard let version = Int(value), version >= 1 else {
                        throw NonoScriptError.invalidHeader(line: index + 1, content: trimmed)
                    }
                    return (version, index + 1)
                }
            }
            if requireHeader {
                throw NonoScriptError.missingHeader
            }
            return nil
        }
        if requireHeader {
            throw NonoScriptError.missingHeader
        }
        return nil
    }

    /// Parses a section-based NonoScript document into its raw AST.
    ///
    /// - Parameters:
    ///   - text: UTF-8 NonoScript source text.
    ///   - rawBodySections: Section names (lowercased) whose body lines are collected verbatim
    ///     rather than parsed as `key: value` pairs (for example, `["asset"]`).
    public static func parseDocument(
        _ text: String,
        rawBodySections: Set<String> = ["asset"]
    ) throws -> NonoScriptRawDocument {
        if text.utf8.count > NonoScriptLimits.maxFileBytes {
            throw NonoScriptError.fileTooLarge(
                byteCount: text.utf8.count,
                limit: NonoScriptLimits.maxFileBytes
            )
        }

        let lines = splitLines(text)
        guard let header = try parseHeader(from: lines, requireHeader: true) else {
            throw NonoScriptError.missingHeader
        }

        var sections: [NonoScriptSection] = []
        var currentSection: NonoScriptSection?
        var index = header.nextIndex

        while index < lines.count {
            let lineNumber = index + 1
            let rawLine = lines[index]
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)

            if trimmed.isEmpty || trimmed.hasPrefix("#") {
                index += 1
                continue
            }

            if trimmed.hasPrefix("[") {
                guard trimmed.hasSuffix("]") else {
                    throw NonoScriptError.invalidLine(line: lineNumber, content: trimmed)
                }
                let inner = String(trimmed.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces)
                let tokens = inner.split(whereSeparator: { $0.isWhitespace }).map(String.init)
                guard let first = tokens.first, !first.isEmpty else {
                    throw NonoScriptError.invalidLine(line: lineNumber, content: trimmed)
                }
                if let finished = currentSection {
                    sections.append(finished)
                }
                currentSection = NonoScriptSection(
                    name: first.lowercased(),
                    arguments: Array(tokens.dropFirst()),
                    line: lineNumber
                )
                index += 1
                continue
            }

            guard var section = currentSection else {
                throw NonoScriptError.propertyOutsideSection(line: lineNumber, content: trimmed)
            }

            if rawBodySections.contains(section.name) {
                section.rawLines.append(trimmed)
                currentSection = section
                index += 1
                continue
            }

            guard let colon = trimmed.firstIndex(of: ":") else {
                throw NonoScriptError.invalidLine(line: lineNumber, content: trimmed)
            }

            let key = trimmed[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            guard !key.isEmpty else {
                throw NonoScriptError.invalidLine(line: lineNumber, content: trimmed)
            }
            let valuePart = trimmed[trimmed.index(after: colon)...].trimmingCharacters(in: .whitespaces)

            if valuePart == "\"\"\"" {
                var bodyLines: [String] = []
                index += 1
                var closed = false
                while index < lines.count {
                    let candidate = lines[index]
                    if candidate.trimmingCharacters(in: .whitespaces) == "\"\"\"" {
                        closed = true
                        index += 1
                        break
                    }
                    bodyLines.append(candidate)
                    index += 1
                }
                guard closed else {
                    throw NonoScriptError.unterminatedMultilineString(line: lineNumber)
                }
                section.properties.append(
                    NonoScriptProperty(
                        key: key,
                        rawValue: bodyLines.joined(separator: "\n"),
                        isMultiline: true,
                        line: lineNumber
                    )
                )
                currentSection = section
                continue
            }

            section.properties.append(
                NonoScriptProperty(
                    key: key,
                    rawValue: valuePart,
                    isMultiline: false,
                    line: lineNumber
                )
            )
            currentSection = section
            index += 1
        }

        if let finished = currentSection {
            sections.append(finished)
        }

        return NonoScriptRawDocument(version: header.version, sections: sections)
    }

    /// Decodes a single-line or multi-line text property value.
    public static func decodeText(_ property: NonoScriptProperty) throws -> String {
        if property.isMultiline {
            return property.rawValue
        }
        return try unquoteIfNeeded(property.rawValue, line: property.line)
    }

    /// Unquotes a quoted `"..."` string (supporting `\"`, `\\`, `\n`) or returns bare text unchanged.
    public static func unquoteIfNeeded(_ raw: String, line: Int = 1) throws -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasPrefix("\"") else {
            return trimmed
        }
        let tokens = try tokenizeValue(trimmed, line: line)
        guard tokens.count == 1, tokens[0].wasQuoted else {
            throw NonoScriptError.invalidLine(line: line, content: raw)
        }
        return tokens[0].text
    }

    /// Splits a structured value string into whitespace-delimited tokens, respecting `"..."` quotes and escapes.
    public static func tokenizeValue(_ raw: String, line: Int = 1) throws -> [NonoScriptValueToken] {
        var tokens: [NonoScriptValueToken] = []
        var index = raw.startIndex

        while index < raw.endIndex {
            while index < raw.endIndex, raw[index].isWhitespace {
                index = raw.index(after: index)
            }
            guard index < raw.endIndex else { break }

            if raw[index] == "\"" {
                index = raw.index(after: index)
                var buffer = ""
                var closed = false
                while index < raw.endIndex {
                    let ch = raw[index]
                    if ch == "\\" {
                        let next = raw.index(after: index)
                        guard next < raw.endIndex else {
                            throw NonoScriptError.unterminatedQuotedString(line: line, content: raw)
                        }
                        switch raw[next] {
                        case "\"": buffer.append("\"")
                        case "\\": buffer.append("\\")
                        case "n": buffer.append("\n")
                        default:
                            buffer.append("\\")
                            buffer.append(raw[next])
                        }
                        index = raw.index(after: next)
                    } else if ch == "\"" {
                        closed = true
                        index = raw.index(after: index)
                        break
                    } else {
                        buffer.append(ch)
                        index = raw.index(after: index)
                    }
                }
                guard closed else {
                    throw NonoScriptError.unterminatedQuotedString(line: line, content: raw)
                }
                // After closing quote, next character (if any) must be whitespace.
                if index < raw.endIndex && !raw[index].isWhitespace {
                    throw NonoScriptError.invalidLine(line: line, content: raw)
                }
                tokens.append(NonoScriptValueToken(text: buffer, wasQuoted: true))
            } else {
                var buffer = ""
                while index < raw.endIndex && !raw[index].isWhitespace {
                    buffer.append(raw[index])
                    index = raw.index(after: index)
                }
                tokens.append(NonoScriptValueToken(text: buffer, wasQuoted: false))
            }
        }

        return tokens
    }

    /// Formats a text value for writing: uses `"""` multi-line syntax when allowed and helpful,
    /// `"quoted"` when needed, or bare text when safe.
    public static func encodeText(_ text: String, allowMultiline: Bool = true) -> String {
        let normalized = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        if allowMultiline, normalized.contains("\n") {
            let lines = normalized.split(separator: "\n", omittingEmptySubsequences: false)
            let containsClosingFence = lines.contains {
                $0.trimmingCharacters(in: .whitespaces) == "\"\"\""
            }
            if !containsClosingFence {
                return "\"\"\"\n\(normalized)\n\"\"\""
            }
        }

        if needsQuoting(normalized) {
            return quote(normalized)
        }
        return normalized
    }

    /// Always wraps `text` in `"..."` with `\"`, `\\`, and `\n` escaped.
    public static func quote(_ text: String) -> String {
        let normalized = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        var escaped = "\""
        for ch in normalized {
            switch ch {
            case "\"": escaped.append("\\\"")
            case "\\": escaped.append("\\\\")
            case "\n": escaped.append("\\n")
            default: escaped.append(ch)
            }
        }
        escaped.append("\"")
        return escaped
    }

    /// Returns `true` if `text` requires quoting as a standalone property value.
    public static func needsQuoting(_ text: String) -> Bool {
        guard !text.isEmpty else { return true }
        if text.first?.isWhitespace == true || text.last?.isWhitespace == true {
            return true
        }
        if text.hasPrefix("#") || text.hasPrefix("\"") || text.hasPrefix("[") {
            return true
        }
        if text.contains(":") || text.contains("\"") || text.contains("\\") || text.contains("\n") || text.contains("\r") {
            return true
        }
        return false
    }

    /// Encodes a token inside a multi-token property line (e.g. `prop: key value`).
    /// Quotes if empty, contains whitespace, or would otherwise need quoting.
    public static func encodeInlineToken(_ text: String) -> String {
        if text.isEmpty || text.contains(where: { $0.isWhitespace }) || needsQuoting(text) {
            return quote(text)
        }
        return text
    }

    /// Parses a boolean value (`yes`/`no`/`true`/`false`, case-insensitive).
    public static func parseBool(_ raw: String) -> Bool? {
        switch raw.trimmingCharacters(in: .whitespaces).lowercased() {
        case "yes", "true": true
        case "no", "false": false
        default: nil
        }
    }

    /// Formats a boolean value as `yes` or `no`.
    public static func formatBool(_ value: Bool) -> String {
        value ? "yes" : "no"
    }

    /// Formats a floating-point number cleanly without trailing `.0` or `-0`.
    public static func formatNumber(_ value: Double, maxFractionDigits: Int = 4) -> String {
        guard value.isFinite else { return "0" }
        let factor = pow(10.0, Double(maxFractionDigits))
        var rounded = (value * factor).rounded() / factor
        if rounded == 0 { rounded = 0 } // eliminate -0.0
        if rounded.rounded() == rounded, abs(rounded) < 1e12 {
            return String(Int64(rounded))
        }
        var formatted = String(format: "%.\(maxFractionDigits)f", rounded)
        while formatted.contains(".") && (formatted.hasSuffix("0") || formatted.hasSuffix(".")) {
            formatted.removeLast()
        }
        return formatted == "-0" ? "0" : formatted
    }

    /// Wraps a base64 string at `width` characters per line (default 76).
    public static func wrapBase64(_ base64: String, width: Int = NonoScriptLimits.base64LineWidth) -> [String] {
        guard !base64.isEmpty, width > 0 else { return [] }
        var result: [String] = []
        var start = base64.startIndex
        while start < base64.endIndex {
            let end = base64.index(start, offsetBy: width, limitedBy: base64.endIndex) ?? base64.endIndex
            result.append(String(base64[start..<end]))
            start = end
        }
        return result
    }

    /// Returns `true` if `label` is a valid block label (non-empty letters, digits, `-`, or `_`).
    public static func isValidBlockLabel(_ label: String) -> Bool {
        guard !label.isEmpty else { return false }
        return label.unicodeScalars.allSatisfy { scalar in
            (scalar.value >= 48 && scalar.value <= 57) // 0-9
                || (scalar.value >= 65 && scalar.value <= 90) // A-Z
                || (scalar.value >= 97 && scalar.value <= 122) // a-z
                || scalar == "-" || scalar == "_"
        }
    }
}
