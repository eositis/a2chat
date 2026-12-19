import Foundation

enum GaugeUnit: String, Codable, CaseIterable, Identifiable {
    case millimetres
    case inches

    var id: String { rawValue }
    var title: String { self == .millimetres ? "mm" : "in" }

    func millimetres(from value: Double) -> Double {
        self == .millimetres ? value : value * 25.4
    }

    func display(millimetres: Double) -> String {
        switch self {
        case .millimetres: return String(format: "%.2f", millimetres)
        case .inches: return String(format: "%.3f", millimetres / 25.4)
        }
    }
}

/// Typical kokles are in E. Notes are the major scale of the chosen key.
enum KokleKey: String, Codable, CaseIterable, Identifiable {
    case c, g, d, a, e, b, fSharp, cSharp
    case f, bFlat, eFlat, aFlat, dFlat, gFlat

    var id: String { rawValue }

    var title: String {
        switch self {
        case .c: return "C"
        case .g: return "G"
        case .d: return "D"
        case .a: return "A"
        case .e: return "E"
        case .b: return "B"
        case .fSharp: return "F#"
        case .cSharp: return "C#"
        case .f: return "F"
        case .bFlat: return "Bb"
        case .eFlat: return "Eb"
        case .aFlat: return "Ab"
        case .dFlat: return "Db"
        case .gFlat: return "Gb"
        }
    }

    /// Major-scale pitch classes, C = 0.
    var pitchClasses: Set<Int> {
        let tonic: Int
        switch self {
        case .c: tonic = 0
        case .g: tonic = 7
        case .d: tonic = 2
        case .a: tonic = 9
        case .e: tonic = 4
        case .b: tonic = 11
        case .fSharp: tonic = 6
        case .cSharp: tonic = 1
        case .f: tonic = 5
        case .bFlat: tonic = 10
        case .eFlat: tonic = 3
        case .aFlat: tonic = 8
        case .dFlat: tonic = 1
        case .gFlat: tonic = 6
        }
        return Set([0, 2, 4, 5, 7, 9, 11].map { (tonic + $0) % 12 })
    }

    var usesFlats: Bool {
        switch self {
        case .f, .bFlat, .eFlat, .aFlat, .dFlat, .gFlat: return true
        default: return false
        }
    }

    func noteName(midi: Int) -> String {
        let sharp = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
        let flat = ["C", "Db", "D", "Eb", "E", "F", "Gb", "G", "Ab", "A", "Bb", "B"]
        let names = usesFlats ? flat : sharp
        let octave = midi / 12 - 1
        return "\(names[((midi % 12) + 12) % 12])\(octave)"
    }
}

struct KokleString: Codable, Identifiable, Equatable {
    var id: UUID
    var noteName: String
    var lengthCm: Double
    var lengthText: String
    var lengthEdited: Bool
    var gaugeMm: Double
    var gaugeText: String
    var gaugeEdited: Bool
    var wound: Bool
    var kindEdited: Bool

    var pitch: Pitch? { Pitch.parse(noteName) }

    enum CodingKeys: String, CodingKey {
        case id, noteName, lengthCm, lengthText, lengthEdited
        case gaugeMm, gaugeText, gaugeEdited, wound, kindEdited
    }

    init(
        id: UUID,
        noteName: String,
        lengthCm: Double,
        lengthText: String,
        lengthEdited: Bool,
        gaugeMm: Double,
        gaugeText: String,
        gaugeEdited: Bool,
        wound: Bool,
        kindEdited: Bool = false
    ) {
        self.id = id
        self.noteName = noteName
        self.lengthCm = lengthCm
        self.lengthText = lengthText
        self.lengthEdited = lengthEdited
        self.gaugeMm = gaugeMm
        self.gaugeText = gaugeText
        self.gaugeEdited = gaugeEdited
        self.wound = wound
        self.kindEdited = kindEdited
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        noteName = try container.decode(String.self, forKey: .noteName)
        lengthCm = try container.decode(Double.self, forKey: .lengthCm)
        lengthText = try container.decode(String.self, forKey: .lengthText)
        lengthEdited = try container.decode(Bool.self, forKey: .lengthEdited)
        gaugeMm = try container.decode(Double.self, forKey: .gaugeMm)
        gaugeText = try container.decode(String.self, forKey: .gaugeText)
        gaugeEdited = try container.decode(Bool.self, forKey: .gaugeEdited)
        wound = try container.decode(Bool.self, forKey: .wound)
        kindEdited = try container.decodeIfPresent(Bool.self, forKey: .kindEdited) ?? false
    }
}

struct KokleConfig: Codable, Identifiable, Equatable {
    var id: UUID
    var name: String
    var details: String
    var stringCount: Int
    var lowestNote: String
    var key: KokleKey
    /// Wound from the lowest string through the first string of this pitch. Typical kokles wind through G#.
    var woundThrough: String
    var longestCm: Double
    var shortestCm: Double
    var gaugeUnit: GaugeUnit
    var strings: [KokleString]
    var updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id, name, details, stringCount, lowestNote, key, woundThrough
        case longestCm, shortestCm, gaugeUnit, strings, updatedAt
    }

    init(
        id: UUID,
        name: String,
        details: String,
        stringCount: Int,
        lowestNote: String,
        key: KokleKey,
        woundThrough: String,
        longestCm: Double,
        shortestCm: Double,
        gaugeUnit: GaugeUnit,
        strings: [KokleString],
        updatedAt: Date
    ) {
        self.id = id
        self.name = name
        self.details = details
        self.stringCount = stringCount
        self.lowestNote = lowestNote
        self.key = key
        self.woundThrough = woundThrough
        self.longestCm = longestCm
        self.shortestCm = shortestCm
        self.gaugeUnit = gaugeUnit
        self.strings = strings
        self.updatedAt = updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        details = try container.decode(String.self, forKey: .details)
        stringCount = try container.decode(Int.self, forKey: .stringCount)
        lowestNote = try container.decode(String.self, forKey: .lowestNote)
        key = try container.decodeIfPresent(KokleKey.self, forKey: .key) ?? .e
        woundThrough = try container.decodeIfPresent(String.self, forKey: .woundThrough) ?? "G#"
        longestCm = try container.decode(Double.self, forKey: .longestCm)
        shortestCm = try container.decode(Double.self, forKey: .shortestCm)
        gaugeUnit = try container.decode(GaugeUnit.self, forKey: .gaugeUnit)
        strings = try container.decode([KokleString].self, forKey: .strings)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
    }
}

struct KokleArchive: Codable {
    var lastOpenedId: UUID?
    var kokles: [KokleConfig]
}

enum KokleStore {
    static var fileURL: URL {
        let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return root.appendingPathComponent("KokleStrings/kokles.json")
    }

    static func load(from url: URL = fileURL) -> KokleArchive {
        guard let data = try? Data(contentsOf: url) else {
            return KokleArchive(lastOpenedId: nil, kokles: [])
        }
        return (try? JSONDecoder().decode(KokleArchive.self, from: data))
            ?? KokleArchive(lastOpenedId: nil, kokles: [])
    }

    static func save(_ archive: KokleArchive, to url: URL = fileURL) throws {
        let folder = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(archive)
        try data.write(to: url, options: .atomic)
    }
}

enum StringTension {
    /// Plain-steel unit weight from diameter, calibrated to the published .008 chart value.
    static func plainUnitWeight(diameterMm: Double) -> Double {
        let inches = diameterMm / 25.4
        let area = Double.pi * (inches / 2) * (inches / 2)
        return StringPhysics.plainSteelDensity * area
    }

    static func catalog(wound: Bool) -> [GuitarString] {
        wound ? StringCatalog.woundSteel : StringCatalog.plainSteel
    }

    static func nearest(gaugeMm: Double, wound: Bool) -> GuitarString? {
        catalog(wound: wound).min { left, right in
            abs(left.gaugeMillimetres - gaugeMm) < abs(right.gaugeMillimetres - gaugeMm)
        }
    }

    /// Nearest D'Addario gauge in either family, by outer diameter.
    static func nearestAny(gaugeMm: Double) -> GuitarString? {
        (StringCatalog.plainSteel + StringCatalog.woundSteel).min { left, right in
            abs(left.gaugeMillimetres - gaugeMm) < abs(right.gaugeMillimetres - gaugeMm)
        }
    }

    static func match(code raw: String) -> GuitarString? {
        let code = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return (StringCatalog.plainSteel + StringCatalog.woundSteel).first { $0.itemCode == code }
    }

    static func kilograms(lengthCm: Double, frequency: Double, gaugeMm: Double, wound: Bool) -> Double? {
        guard lengthCm > 0, frequency > 0, gaugeMm > 0 else { return nil }
        guard let match = nearest(gaugeMm: gaugeMm, wound: wound) else { return nil }
        return kilograms(lengthCm: lengthCm, frequency: frequency, string: match)
    }

    static func kilograms(lengthCm: Double, frequency: Double, string: GuitarString) -> Double? {
        guard lengthCm > 0, frequency > 0 else { return nil }
        let pounds = StringPhysics.tensionPounds(
            unitWeight: string.unitWeightPoundsPerInch,
            lengthInches: lengthCm / 2.54,
            frequency: frequency
        )
        return pounds * StringPhysics.poundsToKilograms
    }

    /// Breaking tension of a plain PL string. Wound NW cores are not published, so those return nil.
    static func breakKilograms(for string: GuitarString) -> Double? {
        guard string.kind == .plainSteel else { return nil }
        let pounds = StringPhysics.breakingLoadPounds(diameterInches: string.gaugeInches)
        return pounds * StringPhysics.poundsToKilograms
    }

    static func breakFraction(lengthCm: Double, frequency: Double, gaugeMm: Double) -> Double? {
        guard let kilograms = kilograms(lengthCm: lengthCm, frequency: frequency, gaugeMm: gaugeMm, wound: false) else {
            return nil
        }
        let pounds = kilograms / StringPhysics.poundsToKilograms
        let breaking = StringPhysics.breakingLoadPounds(diameterInches: gaugeMm / 25.4)
        guard breaking > 0 else { return nil }
        return pounds / breaking
    }

    /// Plain diameter, in mm, that lands on the target tension.
    static func plainDiameterMm(targetKg: Double, lengthCm: Double, frequency: Double) -> Double? {
        guard targetKg > 0, lengthCm > 0, frequency > 0 else { return nil }
        let targetPounds = targetKg / StringPhysics.poundsToKilograms
        let inches = StringPhysics.idealPlainDiameterInches(
            targetPounds: targetPounds,
            lengthInches: lengthCm / 2.54,
            frequency: frequency
        )
        let millimetres = (inches * 25.4 * 100).rounded() / 100
        return max(0.15, millimetres)
    }

    static func woundDiameterMm(targetKg: Double, lengthCm: Double, frequency: Double) -> Double? {
        let ranked = StringCatalog.woundSteel.compactMap { string -> (Double, Double)? in
            guard let kg = kilograms(
                lengthCm: lengthCm,
                frequency: frequency,
                gaugeMm: string.gaugeMillimetres,
                wound: true
            ) else { return nil }
            return (abs(kg - targetKg), string.gaugeMillimetres)
        }
        return ranked.min { $0.0 < $1.0 }?.1
    }
}

enum KokleEstimator {
    static func makeConfig(
        name: String,
        details: String,
        stringCount: Int,
        lowestNote: String,
        key: KokleKey,
        woundThrough: String,
        longestCm: Double,
        shortestCm: Double,
        gaugeUnit: GaugeUnit,
        firstGaugeMm: Double?,
        lastGaugeMm: Double?,
        library: [KokleConfig]
    ) -> KokleConfig? {
        guard let lowest = Pitch.parse(lowestNote),
              (1...48).contains(stringCount),
              longestCm > shortestCm,
              shortestCm > 0,
              key.pitchClasses.contains(lowest.midi % 12),
              let notes = scaleNotes(lowest: lowest, count: stringCount, key: key)
        else { return nil }

        var strings: [KokleString] = notes.enumerated().map { index, pitch in
            KokleString(
                id: UUID(),
                noteName: pitch.name,
                lengthCm: 0,
                lengthText: "",
                lengthEdited: false,
                gaugeMm: 0,
                gaugeText: "",
                gaugeEdited: false,
                wound: false
            )
        }

        if let firstGaugeMm, stringCount > 0, let match = StringTension.nearestAny(gaugeMm: firstGaugeMm) {
            apply(match, to: &strings[0], edited: true)
        }
        if let lastGaugeMm, stringCount > 1, let match = StringTension.nearestAny(gaugeMm: lastGaugeMm) {
            apply(match, to: &strings[stringCount - 1], edited: true)
        } else if let lastGaugeMm, stringCount == 1, firstGaugeMm == nil, let match = StringTension.nearestAny(gaugeMm: lastGaugeMm) {
            apply(match, to: &strings[0], edited: true)
        }

        var config = KokleConfig(
            id: UUID(),
            name: name,
            details: details,
            stringCount: stringCount,
            lowestNote: lowest.name,
            key: key,
            woundThrough: woundThrough,
            longestCm: longestCm,
            shortestCm: shortestCm,
            gaugeUnit: gaugeUnit,
            strings: strings,
            updatedAt: Date()
        )
        refresh(&config, library: library)
        return config
    }

    static func apply(_ string: GuitarString, to row: inout KokleString, edited: Bool) {
        row.gaugeMm = string.gaugeMillimetres
        row.gaugeText = string.itemCode
        row.wound = string.kind == .woundSteel
        if edited {
            row.gaugeEdited = true
            row.kindEdited = true
        }
    }

    static func refresh(_ config: inout KokleConfig, library: [KokleConfig]) {
        syncNotes(&config)
        interpolateLengths(&config)
        estimateGauges(&config, library: library)
        refreshEditableText(&config)
        config.updatedAt = Date()
    }

    static func scaleNotes(lowest: Pitch, count: Int, key: KokleKey) -> [Pitch]? {
        guard key.pitchClasses.contains(lowest.midi % 12) else { return nil }
        var notes: [Pitch] = []
        var midi = lowest.midi
        while notes.count < count {
            if key.pitchClasses.contains(midi % 12) {
                let name = key.noteName(midi: midi)
                guard let pitch = Pitch.parse(name) else { return nil }
                notes.append(pitch)
            }
            midi += 1
        }
        return notes
    }

    /// Marks plain or wound from the bass through `woundThrough`. A later row toggle still wins until the key or that note changes.
    static func applyDefaultWinding(_ config: inout KokleConfig) {
        guard let cutoff = pitchClass(of: config.woundThrough) else { return }
        var stillWound = true
        for index in config.strings.indices {
            config.strings[index].wound = stillWound
            if let pitch = config.strings[index].pitch, pitch.midi % 12 == cutoff {
                stillWound = false
            }
        }
    }

    static func pitchClass(of raw: String) -> Int? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let withOctave = trimmed.last?.isNumber == true ? trimmed : trimmed + "4"
        return Pitch.parse(withOctave).map { $0.midi % 12 }
    }

    static func tensionKg(for string: KokleString) -> Double? {
        guard let pitch = string.pitch else { return nil }
        return StringTension.kilograms(
            lengthCm: string.lengthCm,
            frequency: pitch.frequencyHertz,
            gaugeMm: string.gaugeMm,
            wound: string.wound
        )
    }

    private static func syncNotes(_ config: inout KokleConfig) {
        guard let lowest = Pitch.parse(config.lowestNote) else { return }
        guard let notes = scaleNotes(lowest: lowest, count: config.stringCount, key: config.key) else { return }
        if config.strings.count != notes.count {
            config.strings = notes.map { pitch in
                KokleString(
                    id: UUID(),
                    noteName: pitch.name,
                    lengthCm: 0,
                    lengthText: "",
                    lengthEdited: false,
                    gaugeMm: 0,
                    gaugeText: "",
                    gaugeEdited: false,
                    wound: false
                )
            }
        }
        for index in notes.indices {
            config.strings[index].noteName = notes[index].name
        }
        config.stringCount = notes.count
    }

    private static func interpolateLengths(_ config: inout KokleConfig) {
        let count = config.strings.count
        guard count > 0 else { return }
        var anchors: [(Int, Double)] = []
        for index in config.strings.indices where config.strings[index].lengthEdited {
            anchors.append((index, config.strings[index].lengthCm))
        }
        if !config.strings[0].lengthEdited {
            anchors.append((0, config.longestCm))
        }
        if count > 1, !config.strings[count - 1].lengthEdited {
            anchors.append((count - 1, config.shortestCm))
        }
        anchors.sort { $0.0 < $1.0 }

        for index in config.strings.indices where !config.strings[index].lengthEdited {
            config.strings[index].lengthCm = interpolated(index: index, anchors: anchors, fallbackLast: count - 1)
        }
    }

    private static func interpolated(index: Int, anchors: [(Int, Double)], fallbackLast: Int) -> Double {
        guard let first = anchors.first else { return 0 }
        if index <= first.0 { return first.1 }
        if let last = anchors.last, index >= last.0 { return last.1 }
        for pair in zip(anchors, anchors.dropFirst()) {
            let left = pair.0
            let right = pair.1
            if index >= left.0 && index <= right.0 {
                let span = Double(right.0 - left.0)
                guard span > 0 else { return left.1 }
                let t = Double(index - left.0) / span
                return left.1 + (right.1 - left.1) * t
            }
        }
        return anchors.last?.1 ?? Double(fallbackLast)
    }

    private static func estimateGauges(_ config: inout KokleConfig, library: [KokleConfig]) {
        let targets = targetTensions(for: config, library: library)
        for index in config.strings.indices where !config.strings[index].gaugeEdited {
            guard let pitch = config.strings[index].pitch else { continue }
            let target = targets[index]
            let length = config.strings[index].lengthCm
            let frequency = pitch.frequencyHertz
            let choice: GuitarString?
            if config.strings[index].kindEdited {
                choice = closest(to: target, lengthCm: length, frequency: frequency, wound: config.strings[index].wound)
            } else {
                choice = leastTensionChoice(targetKg: target, lengthCm: length, frequency: frequency)
            }
            if let choice {
                apply(choice, to: &config.strings[index], edited: false)
            }
        }
    }

    /// Best PL gauge and best NW gauge for the target.
    /// If one family lands clearly closer to the target, use that family.
    /// If both are similarly close, use the lower tension.
    static func leastTensionChoice(targetKg: Double, lengthCm: Double, frequency: Double) -> GuitarString? {
        let plain = closest(to: targetKg, lengthCm: lengthCm, frequency: frequency, wound: false)
        let wound = closest(to: targetKg, lengthCm: lengthCm, frequency: frequency, wound: true)
        switch (plain, wound) {
        case let (plain?, wound?):
            let plainKg = StringTension.kilograms(lengthCm: lengthCm, frequency: frequency, string: plain) ?? .greatestFiniteMagnitude
            let woundKg = StringTension.kilograms(lengthCm: lengthCm, frequency: frequency, string: wound) ?? .greatestFiniteMagnitude
            let plainDistance = abs(plainKg - targetKg)
            let woundDistance = abs(woundKg - targetKg)
            if abs(plainDistance - woundDistance) > 0.5 {
                return plainDistance < woundDistance ? plain : wound
            }
            if abs(plainKg - woundKg) < 0.01 {
                return plainDistance <= woundDistance ? plain : wound
            }
            return plainKg < woundKg ? plain : wound
        case let (plain?, nil):
            return plain
        case let (nil, wound?):
            return wound
        default:
            return nil
        }
    }

    static func closest(to targetKg: Double, lengthCm: Double, frequency: Double, wound: Bool) -> GuitarString? {
        StringTension.catalog(wound: wound).min { left, right in
            let leftKg = StringTension.kilograms(lengthCm: lengthCm, frequency: frequency, string: left) ?? .greatestFiniteMagnitude
            let rightKg = StringTension.kilograms(lengthCm: lengthCm, frequency: frequency, string: right) ?? .greatestFiniteMagnitude
            return abs(leftKg - targetKg) < abs(rightKg - targetKg)
        }
    }

    private static func targetTensions(for config: KokleConfig, library: [KokleConfig]) -> [Double] {
        let count = config.strings.count
        guard count > 0 else { return [] }

        var anchors: [(Int, Double)] = []
        for index in config.strings.indices where config.strings[index].gaugeEdited {
            if let kg = tensionKg(for: config.strings[index]) {
                anchors.append((index, kg))
            }
        }
        if !anchors.isEmpty {
            return (0..<count).map { interpolated(index: $0, anchors: anchors, fallbackLast: count - 1) }
        }

        if let similar = similarConfig(to: config, in: library) {
            let curve = similar.strings.compactMap { tensionKg(for: $0) }
            if curve.count == similar.strings.count, !curve.isEmpty {
                return (0..<count).map { index in
                    sampled(curve, at: count == 1 ? 0 : Double(index) / Double(count - 1))
                }
            }
        }

        // Starting estimate only. A measured end gauge, or a saved kokle of similar length, replaces it.
        return (0..<count).map { index in
            let t = count == 1 ? 0 : Double(index) / Double(count - 1)
            return 16 + (7 - 16) * t
        }
    }

    private static func similarConfig(to config: KokleConfig, in library: [KokleConfig]) -> KokleConfig? {
        let candidates = library.filter { other in
            other.id != config.id
                && other.longestCm > 0
                && other.shortestCm > 0
                && abs(other.longestCm - config.longestCm) / config.longestCm <= 0.25
                && abs(other.shortestCm - config.shortestCm) / config.shortestCm <= 0.25
        }
        return candidates.min { left, right in
            lengthDistance(left, config) < lengthDistance(right, config)
        }
    }

    private static func lengthDistance(_ left: KokleConfig, _ right: KokleConfig) -> Double {
        abs(left.longestCm - right.longestCm) / right.longestCm
            + abs(left.shortestCm - right.shortestCm) / right.shortestCm
    }

    private static func sampled(_ curve: [Double], at position: Double) -> Double {
        guard curve.count > 1 else { return curve[0] }
        let scaled = position * Double(curve.count - 1)
        let left = Int(scaled.rounded(.down))
        let right = min(curve.count - 1, left + 1)
        let t = scaled - Double(left)
        return curve[left] + (curve[right] - curve[left]) * t
    }

    private static func refreshEditableText(_ config: inout KokleConfig) {
        for index in config.strings.indices {
            if !config.strings[index].lengthEdited {
                config.strings[index].lengthText = String(format: "%.1f", config.strings[index].lengthCm)
            }
            guard let match = StringTension.nearest(
                gaugeMm: config.strings[index].gaugeMm,
                wound: config.strings[index].wound
            ) else { continue }
            if config.strings[index].gaugeEdited {
                config.strings[index].gaugeMm = match.gaugeMillimetres
                config.strings[index].wound = match.kind == .woundSteel
            }
            config.strings[index].gaugeText = match.itemCode
        }
    }
}

enum KoklePrintout {
    static func text(for config: KokleConfig) -> String {
        var lines: [String] = []
        lines.append(config.name.isEmpty ? "Kokle strings" : config.name)
        if !config.details.isEmpty { lines.append(config.details) }
        lines.append("Key of \(config.key.title), from \(config.lowestNote), \(config.stringCount) strings")
        lines.append("")
        lines.append(pad("No.", 5) + pad("Note", 7) + pad("Length", 12) + pad("String", 10) + pad("Size", 18) + pad("Tension", 12) + "Break")
        for (index, string) in config.strings.enumerated() {
            let length = String(format: "%.1f cm", string.lengthCm)
            let match = StringTension.nearest(gaugeMm: string.gaugeMm, wound: string.wound)
            let code = match?.itemCode ?? "—"
            let size = String(format: "%.2f mm / %.3f in", string.gaugeMm, string.gaugeMm / 25.4)
            let tension = tensionKg(for: string).map { String(format: "%.2f kg", $0) } ?? "—"
            let breaking = match.flatMap { StringTension.breakKilograms(for: $0) }.map { String(format: "%.2f kg", $0) } ?? "—"
            lines.append(
                pad("\(index + 1)", 5)
                    + pad(string.noteName, 7)
                    + pad(length, 12)
                    + pad(code, 10)
                    + pad(size, 18)
                    + pad(tension, 12)
                    + breaking
            )
        }
        lines.append("")
        lines.append("Take this list to the shop. PL is plain steel. NW is nickel wound steel. Break tension is shown for plain strings; D'Addario does not publish the core size of wound strings.")
        return lines.joined(separator: "\n")
    }

    private static func tensionKg(for string: KokleString) -> Double? {
        KokleEstimator.tensionKg(for: string)
    }

    private static func pad(_ text: String, _ width: Int) -> String {
        if text.count >= width { return text + " " }
        return text + String(repeating: " ", count: width - text.count)
    }
}
