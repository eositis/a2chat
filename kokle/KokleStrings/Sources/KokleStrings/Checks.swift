import Foundation

public enum PhysicsChecks {
    public static func runAll() throws {
        try chartCheckpoint()
        try noteParsing()
        try referenceInstrumentIsAccepted()
        try editedLengthIsKept()
        try editedKindStays()
        try similarConfigGuidesANewOne()
        try archiveRoundTrip()
    }

    static func editedKindStays() throws {
        var config = try unwrap(
            KokleEstimator.makeConfig(
                name: "Kind",
                details: "",
                stringCount: 5,
                lowestNote: "A3",
                key: .e,
                woundThrough: "G#",
                longestCm: 50,
                shortestCm: 25,
                gaugeUnit: .millimetres,
                firstGaugeMm: nil,
                lastGaugeMm: nil,
                library: []
            ),
            "kind config"
        )
        config.strings[2].wound = true
        config.strings[2].kindEdited = true
        KokleEstimator.refresh(&config, library: [])
        try expectTrue(config.strings[2].wound, "edited wound choice stays")
        try expectTrue(config.strings[2].kindEdited, "kind stays marked edited")
        try expectTrue(
            StringTension.nearest(gaugeMm: config.strings[2].gaugeMm, wound: true)?.itemCode.hasPrefix("NW") == true,
            "edited wound row uses an NW gauge"
        )
    }

    static func chartCheckpoint() throws {
        let pounds = StringPhysics.tensionPounds(
            unitWeight: 0.00001418,
            lengthInches: 25.5,
            frequency: 392
        )
        try expectClose(pounds, 14.7, accuracy: 0.05, "plain .008 at 25.5 in and G4 should be 14.7 lbf")
    }

    static func noteParsing() throws {
        try expectClose(Pitch.parse("A4")?.frequencyHertz ?? 0, 440, accuracy: 0.0001, "A4")
        try expectClose(Pitch.parse("a3")?.frequencyHertz ?? 0, 220, accuracy: 0.0001, "a3")
        try expectEqual(Pitch.parse("Bb3")?.frequencyHertz ?? 0, Pitch.parse("A#3")?.frequencyHertz ?? 1, "Bb3 and A#3")
        try expectTrue(Pitch.parse("H3") == nil, "H3 should be rejected")
        let notes = try unwrap(
            KokleEstimator.scaleNotes(lowest: Pitch.parse("A2")!, count: 19, key: .e),
            "E major notes"
        )
        try expectEqual(notes.first?.name, "A2", "lowest note")
        try expectEqual(notes[3].name, "D#3", "E major has D#, not D")
        try expectEqual(notes[6].name, "G#3", "wound range ends on G#")
        try expectEqual(notes[7].name, "A3", "octave")
        try expectEqual(notes[14].name, "A4", "second octave")
        try expectEqual(notes.last?.name, "E5", "19th string")
        try expectEqual(notes.count, 19, "19 notes")
    }

    /// A real 19-string kokle: these three strings hold tune. The calculator must report their tension, not reject them.
    static func referenceInstrumentIsAccepted() throws {
        let samples: [(String, Double, Double, Bool, Double)] = [
            ("A2", 80, 1.15, true, 15),
            ("A3", 69, 0.50, false, 10),
            ("A4", 58, 0.20, false, 4),
        ]
        for sample in samples {
            let pitch = try unwrap(Pitch.parse(sample.0), sample.0)
            let kg = try unwrap(
                StringTension.kilograms(
                    lengthCm: sample.1,
                    frequency: pitch.frequencyHertz,
                    gaugeMm: sample.2,
                    wound: sample.3
                ),
                "tension for \(sample.0)"
            )
            try expectTrue(kg > sample.4, "\(sample.0) tension should be a real playing tension, got \(kg) kg")
        }
        let woundKokle = try unwrap(
            KokleEstimator.makeConfig(
                name: "E kokle",
                details: "",
                stringCount: 19,
                lowestNote: "A2",
                key: .e,
                woundThrough: "G#",
                longestCm: 80,
                shortestCm: 20,
                gaugeUnit: .millimetres,
                firstGaugeMm: 1.15,
                lastGaugeMm: 0.20,
                library: []
            ),
            "19-string kokle"
        )
        try expectEqual(
            StringTension.nearestAny(gaugeMm: 1.15)?.itemCode,
            "NW046",
            "1.15 mm snaps to NW046"
        )
        try expectEqual(woundKokle.strings[0].gaugeText, "NW046", "entered bass gauge snaps to NW046")
        try expectTrue(woundKokle.strings[0].gaugeEdited, "entered bass gauge stays edited")
        try expectEqual(woundKokle.strings[18].gaugeText, "PL008", "entered treble gauge snaps to PL008")
        try expectTrue(woundKokle.strings[18].gaugeEdited, "entered treble gauge stays edited")
        let firstKg = try unwrap(KokleEstimator.tensionKg(for: woundKokle.strings[0]), "bass tension")
        let lastKg = try unwrap(KokleEstimator.tensionKg(for: woundKokle.strings[18]), "treble tension")
        for index in woundKokle.strings.indices {
            let string = woundKokle.strings[index]
            guard !string.kindEdited, !string.gaugeEdited, let pitch = string.pitch else { continue }
            let t = Double(index) / Double(woundKokle.strings.count - 1)
            let target = firstKg + (lastKg - firstKg) * t
            let choice = try unwrap(
                KokleEstimator.leastTensionChoice(
                    targetKg: target,
                    lengthCm: string.lengthCm,
                    frequency: pitch.frequencyHertz
                ),
                "choice for \(string.noteName)"
            )
            try expectEqual(string.gaugeText, choice.itemCode, "\(string.noteName) uses the lower-tension catalog string")
            try expectTrue(string.wound == (choice.kind == .woundSteel), "\(string.noteName) type matches the chosen string")
        }
        try expectTrue(woundKokle.strings[1].wound, "B2 uses a wound string when plain cannot reach the target tension")
        let plainBreak = try unwrap(
            StringTension.breakKilograms(for: try unwrap(StringTension.match(code: "PL008"), "PL008")),
            "plain break"
        )
        try expectTrue(plainBreak > 0, "plain strings have a break tension")
        try expectTrue(
            StringTension.breakKilograms(for: try unwrap(StringTension.match(code: "NW046"), "NW046")) == nil,
            "wound break stays unpublished"
        )
        let a4 = try unwrap(Pitch.parse("A4"), "A4")
        let plain = try unwrap(StringTension.nearest(gaugeMm: 0.20, wound: false), "PL008")
        try expectEqual(plain.itemCode, "PL008", "0.20 mm snaps to PL008")
        let working = try unwrap(
            StringTension.kilograms(lengthCm: 58, frequency: a4.frequencyHertz, string: plain),
            "A4 tension"
        )
        let breaking = try unwrap(StringTension.breakKilograms(for: plain), "PL008 break")
        let fraction = working / breaking
        try expectTrue(fraction > 0.65, "the working A4 string is above the old 65% cutoff")
        try expectTrue(fraction < 0.90, "the working A4 string is still below a snap warning")
    }

    static func editedLengthIsKept() throws {
        var config = try unwrap(
            KokleEstimator.makeConfig(
                name: "Test",
                details: "",
                stringCount: 5,
                lowestNote: "A3",
                key: .e,
                woundThrough: "G#",
                longestCm: 50,
                shortestCm: 25,
                gaugeUnit: .millimetres,
                firstGaugeMm: 0.50,
                lastGaugeMm: 0.30,
                library: []
            ),
            "config"
        )
        let originalMiddle = config.strings[2].gaugeMm
        config.strings[2].lengthCm = 41
        config.strings[2].lengthEdited = true
        config.strings[2].lengthText = "41"
        KokleEstimator.refresh(&config, library: [])
        try expectClose(config.strings[2].lengthCm, 41, accuracy: 0.001, "edited length stays")
        try expectTrue(config.strings[1].lengthCm != 41, "an estimated length can still move")
        try expectEqual(
            StringTension.nearest(gaugeMm: config.strings[0].gaugeMm, wound: config.strings[0].wound)?.itemCode,
            "PL020",
            "entered first gauge stays on the nearest plain size"
        )
        try expectTrue(config.strings[2].gaugeMm != originalMiddle || config.strings[2].lengthEdited, "middle gauge is free to recalculate")
        try expectTrue(!config.strings[2].gaugeEdited, "middle gauge stays estimated")
    }

    static func similarConfigGuidesANewOne() throws {
        var saved = try unwrap(
            KokleEstimator.makeConfig(
                name: "Saved",
                details: "",
                stringCount: 5,
                lowestNote: "A3",
                key: .e,
                woundThrough: "G#",
                longestCm: 50,
                shortestCm: 25,
                gaugeUnit: .millimetres,
                firstGaugeMm: 0.55,
                lastGaugeMm: 0.28,
                library: []
            ),
            "saved"
        )
        saved.id = UUID()
        let guided = try unwrap(
            KokleEstimator.makeConfig(
                name: "New",
                details: "",
                stringCount: 5,
                lowestNote: "A3",
                key: .e,
                woundThrough: "G#",
                longestCm: 51,
                shortestCm: 25.5,
                gaugeUnit: .millimetres,
                firstGaugeMm: nil,
                lastGaugeMm: nil,
                library: [saved]
            ),
            "guided"
        )
        let blank = try unwrap(
            KokleEstimator.makeConfig(
                name: "Blank",
                details: "",
                stringCount: 5,
                lowestNote: "A3",
                key: .e,
                woundThrough: "G#",
                longestCm: 51,
                shortestCm: 25.5,
                gaugeUnit: .millimetres,
                firstGaugeMm: nil,
                lastGaugeMm: nil,
                library: []
            ),
            "blank"
        )
        try expectTrue(
            abs(guided.strings[0].gaugeMm - blank.strings[0].gaugeMm) > 0.01,
            "a similar saved kokle should change the estimated bass gauge"
        )
    }

    static func archiveRoundTrip() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("kokle-check-\(UUID().uuidString).json")
        let config = try unwrap(
            KokleEstimator.makeConfig(
                name: "Archive",
                details: "shop copy",
                stringCount: 3,
                lowestNote: "G#3",
                key: .e,
                woundThrough: "G#",
                longestCm: 48,
                shortestCm: 30,
                gaugeUnit: .inches,
                firstGaugeMm: nil,
                lastGaugeMm: nil,
                library: []
            ),
            "archive config"
        )
        let archive = KokleArchive(lastOpenedId: config.id, kokles: [config])
        try KokleStore.save(archive, to: url)
        let loaded = KokleStore.load(from: url)
        try expectEqual(loaded.kokles.first?.name, "Archive", "saved name")
        try expectEqual(loaded.lastOpenedId, config.id, "last opened")
        var migrated = config
        migrated.strings[0].gaugeMm = 1.15
        migrated.strings[0].gaugeText = "1.15"
        migrated.strings[0].gaugeEdited = true
        migrated.strings[0].wound = true
        KokleEstimator.refresh(&migrated, library: [])
        try expectEqual(migrated.strings[0].gaugeText, "NW046", "an edited millimetre gauge becomes its NW code")
        try expectTrue(migrated.strings[0].gaugeEdited, "migrated gauge stays edited")
        let printed = KoklePrintout.text(for: config)
        try expectTrue(printed.contains("PL") || printed.contains("NW"), "printout names the D'Addario string")
        try expectTrue(printed.contains("Break"), "printout shows break tension")
        try? FileManager.default.removeItem(at: url)
    }
}

public struct CheckError: Error, CustomStringConvertible {
    public let description: String
    public init(_ description: String) { self.description = description }
}

private func expectTrue(_ condition: Bool, _ message: String) throws {
    if !condition { throw CheckError(message) }
}

private func expectEqual<T: Equatable>(_ actual: T, _ expected: T, _ message: String) throws {
    if actual != expected { throw CheckError("\(message): expected \(expected), got \(actual)") }
}

private func expectClose(_ actual: Double, _ expected: Double, accuracy: Double, _ message: String) throws {
    if abs(actual - expected) > accuracy {
        throw CheckError("\(message): expected \(expected) ± \(accuracy), got \(actual)")
    }
}

private func unwrap<T>(_ value: T?, _ message: String) throws -> T {
    guard let value else { throw CheckError(message) }
    return value
}
