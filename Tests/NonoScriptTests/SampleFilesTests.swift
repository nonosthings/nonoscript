import Foundation
import Testing
@testable import NonoScript

@Suite("Sample Files")
struct SampleFilesTests {
    private static var samplesDirectory: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // NonoScriptTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // package root
            .appendingPathComponent("Samples", isDirectory: true)
    }

    @Test("All .nnw and .nnmm files in Samples/ parse and round-trip cleanly")
    func allSamplesParseAndRoundTrip() throws {
        let dir = Self.samplesDirectory
        let urls = try FileManager.default.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ).sorted { $0.lastPathComponent < $1.lastPathComponent }

        let nnwURLs = urls.filter { $0.pathExtension == "nnw" }
        let nnmmURLs = urls.filter { $0.pathExtension == "nnmm" }
        #expect(!nnwURLs.isEmpty)
        #expect(!nnmmURLs.isEmpty)

        for url in nnwURLs {
            let data = try Data(contentsOf: url)
            let parsed = try NNWReader.parse(data)
            #expect(parsed.formatVersion == NonoScript.currentVersion)
            #expect(parsed.unsupportedBlockCount == 0)

            let rewritten = try NNWWriter.write(parsed.document)
            let reparsed = try NNWReader.parse(rewritten)
            #expect(reparsed.document == parsed.document, "Round-trip mismatch for \(url.lastPathComponent)")
        }

        for url in nnmmURLs {
            let data = try Data(contentsOf: url)
            let parsed = try NNMMReader.parse(data)
            #expect(parsed.formatVersion == NonoScript.currentVersion)
            #expect(parsed.skippedSectionCount == 0)

            let rewritten = NNMMWriter.write(parsed.document)
            let reparsed = try NNMMReader.parse(rewritten)
            #expect(reparsed.document == parsed.document, "Round-trip mismatch for \(url.lastPathComponent)")
        }
    }
}
