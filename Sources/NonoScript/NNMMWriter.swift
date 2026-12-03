import Foundation

/// Serializes ``NNMMDocument`` values into `.nnmm` NonoScript text.
public enum NNMMWriter {
    /// Serializes `document` into a `.nnmm` UTF-8 string.
    public static func write(_ document: NNMMDocument) -> String {
        var lines: [String] = []
        lines.append("nonoscript: \(NonoScript.currentVersion)")

        let titleValue: String
        if !document.otherTitles.isEmpty {
            titleValue = document.allTitles.map { "[\($0)]" }.joined(separator: ", ")
        } else {
            titleValue = document.title
        }
        lines.append("title: \(titleValue)")
        lines.append("artist: \(document.artist)")

        if let isrc = document.isrc?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
           !isrc.isEmpty
        {
            lines.append("isrc: \(isrc)")
        }

        if let bpm = document.bpm, bpm.isFinite, NNMMDocument.bpmRange.contains(bpm) {
            lines.append("bpm: \(NonoScriptSyntax.formatNumber(bpm))")
        }

        lines.append("")

        for section in document.sections {
            let start = NNMMDocument.formatTimestamp(section.start)
            let end = NNMMDocument.formatTimestamp(section.end)
            if let hint = section.hint {
                lines.append("[\(section.mood.rawValue) \(start)-\(end) \(hint.rawValue)]")
            } else {
                lines.append("[\(section.mood.rawValue) \(start)-\(end)]")
            }
        }

        return lines.joined(separator: "\n") + "\n"
    }

    /// Serializes `document` into UTF-8 `Data`.
    public static func writeData(_ document: NNMMDocument) -> Data {
        Data(write(document).utf8)
    }
}
