import Foundation
import Testing
@testable import NonoScript

@Suite("Fuzz Safety")
struct FuzzTests {
    /// Deterministic xorshift64 PRNG so fuzz tests are reproducible across CI runs.
    private struct SeededRNG {
        var state: UInt64 = 0x5EED_CAFE_BEEF_1234

        mutating func next() -> UInt64 {
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            return state
        }

        mutating func nextInt(_ upperBound: Int) -> Int {
            guard upperBound > 0 else { return 0 }
            return Int(next() % UInt64(upperBound))
        }
    }

    @Test("Fuzzed and adversarial inputs never crash NNWReader, NNMMReader, or NonoScriptSyntax")
    func fuzzedInputsNeverCrash() {
        var rng = SeededRNG()
        let fragments = [
            "nonoscript: 1\n",
            "nonoscript: 999\n",
            "nonoscript: -1\n",
            "[widget]\n",
            "[time]\n",
            "[unknown-block]\n",
            "[asset a png]\n",
            "[asset ]\n",
            "name: \"unterminated\n",
            "text: \"\"\"\n",
            "\"\"\"\n",
            "x: NaN\n",
            "y: inf\n",
            "size: -999999\n",
            "color: #XYZ\n",
            "curve: arc-up NaN\n",
            "place: \"Tokyo\" 999 -999\n",
            "when: temperature above 99999999999999999999999 f\n",
            "do: change-text b1 \"hi \\\"\\\\\\n\"\n",
            "leading: countdown 2026-12-25 18:00 #FFF\n",
            "title: [[[[unbalanced\n",
            "artist: A\n",
            "[calm 0:00-1:30] [unknown 1:31-2:00] [bad\n",
            "# comment\r\n",
            "::::\n",
            "[]\n",
            "   \t  \n",
            "prop: a \"b\" c\n",
            "shuffle: 15 not-a-uuid\n",
        ]

        // 1. Structured random combinations of fragments.
        for _ in 0..<300 {
            let count = 1 + rng.nextInt(12)
            var candidate = ""
            for _ in 0..<count {
                candidate.append(fragments[rng.nextInt(fragments.count)])
            }
            _ = try? NonoScriptSyntax.parseDocument(candidate)
            if let parsed = try? NNWReader.parse(candidate) {
                _ = try? NNWWriter.write(parsed.document)
            }
            if let parsed = try? NNMMReader.parse(candidate, requireHeader: false) {
                _ = NNMMWriter.write(parsed.document)
            }
        }

        // 2. Arbitrary byte strings (including invalid UTF-8).
        for _ in 0..<200 {
            let length = rng.nextInt(128)
            var bytes: [UInt8] = []
            bytes.reserveCapacity(length)
            for _ in 0..<length {
                bytes.append(UInt8(rng.next() & 0xFF))
            }
            let data = Data(bytes)
            _ = try? NNWReader.parse(data)
            _ = try? NNMMReader.parse(data)
        }
    }
}
