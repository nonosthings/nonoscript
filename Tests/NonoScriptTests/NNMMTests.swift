import Foundation
import Testing
@testable import NonoScript

@Suite("NNMM Music Mood Format")
struct NNMMTests {
    @Test("Round-trips all 14 moods, all 4 hints, ISRC, BPM, and multi-title")
    func fullRoundTrip() throws {
        var sections: [NNMMSection] = []
        let hints: [NNMMHint?] = [nil, .dominant, .lightest, .darkest, .vivid]
        for (index, mood) in NNMMMood.allCases.enumerated() {
            let start = TimeInterval(index * 30)
            let end = start + 29
            sections.append(NNMMSection(mood: mood, start: start, end: end, hint: hints[index % hints.count]))
        }
        // Include an hour-long timestamp to verify h:mm:ss formatting/parsing.
        sections.append(NNMMSection(mood: .ethereal, start: 3600, end: 3723, hint: .vivid))

        let doc = NNMMDocument(
            title: "Euphoria",
            otherTitles: ["Euphoria (Deluxe Edition)", "Euphoria - 2026 Remaster"],
            artist: "Kendrick Lamar",
            isrc: "USUG12402840",
            bpm: 130,
            sections: sections
        )

        let text = NNMMWriter.write(doc)
        #expect(text.hasPrefix("nonoscript: 1\n"))
        #expect(text.contains("[ethereal 1:00:00-1:02:03 vivid]"))

        let parsed = try NNMMReader.parse(text)
        #expect(parsed.formatVersion == 1)
        #expect(!parsed.isNewerVersion)
        #expect(parsed.skippedSectionCount == 0)
        #expect(parsed.document == doc)
    }

    @Test("Parses multiple sections on one line and sorts by start time")
    func multiSectionLineAndSorting() throws {
        let text = """
        nonoscript: 1
        title: Test Song
        artist: Test Artist
        isrc: usug12400001
        [hype 1:31-2:00 vivid] [calm 0:00-1:30]
        """
        let parsed = try NNMMReader.parse(text).document
        #expect(parsed.isrc == "USUG12400001")
        #expect(parsed.sections.count == 2)
        #expect(parsed.sections[0] == NNMMSection(mood: .calm, start: 0, end: 90, hint: nil))
        #expect(parsed.sections[1] == NNMMSection(mood: .hype, start: 91, end: 120, hint: .vivid))
        #expect(parsed.section(at: 45)?.mood == .calm)
        #expect(parsed.section(at: 95)?.mood == .hype)
        #expect(parsed.nextBoundary(after: 45) == 90)
        #expect(parsed.nextBoundary(after: 90) == 91)
    }

    @Test("Skips unknown moods and ignores unknown hints (forward compatibility)")
    func skipsUnknownMoodsAndHints() throws {
        let text = """
        nonoscript: 2
        title: Future Track
        artist: Future Artist
        [cosmic 0:00-0:45 vivid]
        [calm 0:46-1:30 neon]
        [euphoric 1:31-2:15]
        [intense 2:16-3:00 darkest]
        """
        let parsed = try NNMMReader.parse(text)
        #expect(parsed.formatVersion == 2)
        #expect(parsed.isNewerVersion)
        #expect(parsed.skippedSectionCount == 2)
        #expect(parsed.skippedMoodNames == ["cosmic", "euphoric"])
        #expect(parsed.document.sections == [
            NNMMSection(mood: .calm, start: 46, end: 90, hint: nil),
            NNMMSection(mood: .intense, start: 136, end: 180, hint: .darkest),
        ])
    }

    @Test("Supports headerless legacy .wbmm when requireHeader is false")
    func legacyHeaderlessMode() throws {
        let legacy = """
        # Legacy wbmm file
        title: Euphoria
        artist: Kendrick Lamar
        [calm 0:00-1:30]
        """
        #expect(throws: NonoScriptError.missingHeader) {
            try NNMMReader.parse(legacy)
        }
        let parsed = try NNMMReader.parse(legacy, requireHeader: false)
        #expect(parsed.formatVersion == 0)
        #expect(parsed.document.title == "Euphoria")
        #expect(parsed.document.sections.count == 1)
    }

    @Test("Rejects missing metadata, empty sections, and invalid timestamps")
    func invalidMoodFilesThrow() {
        #expect(throws: NonoScriptError.missingTitleOrArtist) {
            try NNMMReader.parse("nonoscript: 1\ntitle: Only Title\n[calm 0:00-1:00]\n")
        }
        #expect(throws: NonoScriptError.noMoodSections) {
            try NNMMReader.parse("nonoscript: 1\ntitle: Song\nartist: Artist\n")
        }
        #expect(throws: NonoScriptError.invalidMoodSection(line: 4, content: "[calm 1:30-1:00]")) {
            try NNMMReader.parse("nonoscript: 1\ntitle: Song\nartist: Artist\n[calm 1:30-1:00]\n")
        }
        #expect(throws: NonoScriptError.invalidMoodSection(line: 4, content: "[calm 0:00-1:00")) {
            try NNMMReader.parse("nonoscript: 1\ntitle: Song\nartist: Artist\n[calm 0:00-1:00\n")
        }
    }
}
