import Foundation
import Testing
@testable import NonoScript

@Suite("NonoScript Syntax")
struct SyntaxTests {
    @Test("Parses header, comments, CRLF, and hash inside values")
    func parsesHeaderCommentsAndCRLF() throws {
        let input = "\u{FEFF}# leading comment\r\nnonoscript: 1\r\n# another comment\r\n\r\n[widget]\r\nname: Morning\r\nbackground: solid #FF2D55\r\n"
        let doc = try NonoScriptSyntax.parseDocument(input)
        #expect(doc.version == 1)
        #expect(doc.sections.count == 1)
        #expect(doc.sections[0].name == "widget")
        #expect(doc.sections[0].properties.count == 2)
        #expect(doc.sections[0].properties[0].rawValue == "Morning")
        #expect(doc.sections[0].properties[1].rawValue == "solid #FF2D55")
    }

    @Test("Quoted strings support escapes and colons")
    func quotedStringsAndEscapes() throws {
        let original = "Work: \"Today\" \\ Path\nSecond line"
        let encoded = NonoScriptSyntax.quote(original)
        let decoded = try NonoScriptSyntax.unquoteIfNeeded(encoded)
        #expect(decoded == original)

        let raw = """
        nonoscript: 1
        [widget]
        name: "Work: Today"
        [note]
        text: "Line 1\\nLine 2 \\"quoted\\" \\\\ end"
        """
        let parsed = try NNWReader.parse(raw).document
        #expect(parsed.widget.name == "Work: Today")
        #expect(parsed.blocks[0].text == "Line 1\nLine 2 \"quoted\" \\ end")
    }

    @Test("Multi-line strings preserve literal hash and bracket lines")
    func multilinePreservesLiteralContent() throws {
        let input = """
        nonoscript: 1
        [widget]
        [note]
        text: \"\"\"
        # Not a comment
        [not-a-section]
        Groceries
        \"\"\"
        """
        let parsed = try NNWReader.parse(input).document
        #expect(parsed.blocks.count == 1)
        #expect(parsed.blocks[0].text == "# Not a comment\n[not-a-section]\nGroceries")
    }

    @Test("Text containing triple-quote line round-trips safely via quoted escapes")
    func tripleQuoteInsideTextRoundTrips() throws {
        let tricky = "Before\n\"\"\"\nAfter"
        var block = NNWBlock(kind: .note)
        block.text = tricky
        let doc = NNWDocument(blocks: [block])
        let written = try NNWWriter.write(doc)
        let parsed = try NNWReader.parse(written).document
        #expect(parsed.blocks[0].text == tricky)
    }

    @Test("Colors parse #RRGGBB and #RGB")
    func colorParsing() {
        #expect(NonoScriptColor(hex: "#FF00AA") == NonoScriptColor(red: 255, green: 0, blue: 170))
        #expect(NonoScriptColor(hex: "#f0a") == NonoScriptColor(red: 255, green: 0, blue: 170))
        #expect(NonoScriptColor(hex: "#007AFF")?.hexString == "#007AFF")
        #expect(NonoScriptColor(hex: "FFFFFF") == nil)
        #expect(NonoScriptColor(hex: "#12345") == nil)
        #expect(NonoScriptColor(hex: "#ZZZZZZ") == nil)
    }

    @Test("Date and time formatting and parsing")
    func dateAndTimeParsing() {
        let dateOnly = NonoScriptDate(string: "2026-12-25")
        #expect(dateOnly == NonoScriptDate(year: 2026, month: 12, day: 25))
        #expect(dateOnly?.formattedString == "2026-12-25")

        let dateTime = NonoScriptDate(string: "2026-12-25 18:05")
        #expect(dateTime == NonoScriptDate(year: 2026, month: 12, day: 25, hour: 18, minute: 5))
        #expect(dateTime?.formattedString == "2026-12-25 18:05")

        #expect(NonoScriptDate(string: "2026-13-01") == nil)
        #expect(NonoScriptDate(string: "2026-12-25 25:00") == nil)

        #expect(NonoScriptTime(string: "18:30")?.formattedString == "18:30")
        #expect(NonoScriptTime(string: "9:05")?.formattedString == "09:05")
        #expect(NonoScriptTime(string: "24:00") == nil)
    }

    @Test("Rejects missing or invalid headers and malformed lines")
    func invalidSyntaxThrows() {
        #expect(throws: NonoScriptError.missingHeader) {
            try NonoScriptSyntax.parseDocument("[widget]\nname: Test\n")
        }
        #expect(throws: NonoScriptError.invalidHeader(line: 1, content: "nonoscript: abc")) {
            try NonoScriptSyntax.parseDocument("nonoscript: abc\n[widget]\n")
        }
        #expect(throws: NonoScriptError.invalidHeader(line: 1, content: "nonoscript: 0")) {
            try NonoScriptSyntax.parseDocument("nonoscript: 0\n[widget]\n")
        }
        #expect(throws: NonoScriptError.propertyOutsideSection(line: 2, content: "name: Oops")) {
            try NonoScriptSyntax.parseDocument("nonoscript: 1\nname: Oops\n")
        }
        #expect(throws: NonoScriptError.unterminatedMultilineString(line: 3)) {
            try NonoScriptSyntax.parseDocument("nonoscript: 1\n[note]\ntext: \"\"\"\nhello\n")
        }
        #expect(throws: NonoScriptError.invalidLine(line: 2, content: "[unclosed")) {
            try NonoScriptSyntax.parseDocument("nonoscript: 1\n[unclosed\n")
        }
        #expect(throws: NonoScriptError.invalidUTF8) {
            try NNWReader.parse(Data([0xFF, 0xFE, 0xFD]))
        }
    }
}
