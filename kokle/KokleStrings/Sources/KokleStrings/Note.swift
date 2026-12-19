import Foundation

/// A written pitch such as A3 or C#5, and its equal-tempered frequency.
struct Pitch: Equatable {
    let name: String
    let frequencyHertz: Double

    /// Parses scientific pitch notation. The letter is case-insensitive.
    /// Accidentals may be `#`, `b`, `♯`, or `♭`. Octave is required.
    static func parse(_ raw: String) -> Pitch? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        var characters = Array(text)
        let letter = characters.removeFirst().uppercased()
        guard let semitoneFromC = letterSemitone[letter] else { return nil }

        var accidental = 0
        if let mark = characters.first, let shift = accidentalShift[mark] {
            accidental = shift
            characters.removeFirst()
        }

        let octaveText = String(characters)
        guard let octave = Int(octaveText), (0...8).contains(octave) else { return nil }

        let midi = (octave + 1) * 12 + semitoneFromC + accidental
        let frequency = StringPhysics.referenceFrequencyHertz * pow(2, Double(midi - 69) / 12)
        let accidentalName = accidental == 1 ? "#" : (accidental == -1 ? "b" : "")
        return Pitch(name: "\(letter)\(accidentalName)\(octave)", frequencyHertz: frequency)
    }

    /// MIDI note number, A4 = 69.
    var midi: Int {
        let letter = String(name.prefix(1))
        let accidental: Int
        if name.contains("#") { accidental = 1 }
        else if name.dropFirst().hasPrefix("b") { accidental = -1 }
        else { accidental = 0 }
        let octave = Int(name.suffix(1)) ?? 4
        let semitone = (Self.letterSemitone[letter] ?? 9) + accidental
        return (octave + 1) * 12 + semitone
    }

    static func fromMidi(_ midi: Int) -> Pitch {
        let names = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
        let octave = midi / 12 - 1
        let name = "\(names[((midi % 12) + 12) % 12])\(octave)"
        return parse(name) ?? Pitch(name: name, frequencyHertz: 440)
    }

    private static let letterSemitone = [
        "C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11,
    ]

    private static let accidentalShift: [Character: Int] = [
        "#": 1, "♯": 1, "b": -1, "♭": -1,
    ]
}
