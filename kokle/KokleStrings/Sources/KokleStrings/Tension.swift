import Foundation

enum LengthUnit: String, CaseIterable, Identifiable {
    case centimetres
    case inches

    var id: String { rawValue }

    var title: String {
        switch self {
        case .centimetres: return "cm"
        case .inches: return "in"
        }
    }

    func toInches(_ value: Double) -> Double {
        switch self {
        case .inches: return value
        case .centimetres: return value / 2.54
        }
    }
}

/// How hard a wooden kokle should be pulled, per string.
struct TensionWindow: Equatable {
    let minimumKilograms: Double
    let targetKilograms: Double
    let maximumKilograms: Double
}

enum WoodPreset: String, CaseIterable, Identifiable {
    case light
    case traditional
    case sturdy

    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: return "Light top or wooden pegs"
        case .traditional: return "Traditional wood"
        case .sturdy: return "Sturdier body, metal tuners"
        }
    }

    var window: TensionWindow {
        switch self {
        case .light:
            return TensionWindow(minimumKilograms: 2.5, targetKilograms: 4, maximumKilograms: 6)
        case .traditional:
            return TensionWindow(minimumKilograms: 3, targetKilograms: 5.5, maximumKilograms: 8)
        case .sturdy:
            return TensionWindow(minimumKilograms: 5, targetKilograms: 8, maximumKilograms: 11)
        }
    }

    var summary: String {
        let window = window
        return "\(formatKilograms(window.minimumKilograms))–\(formatKilograms(window.maximumKilograms)) kg, aim for \(formatKilograms(window.targetKilograms)) kg"
    }
}

enum Fit: Equatable {
    case good
    case nearestInWindow
    case slack
    case heavyForWood
    case tooCloseToBreaking

    var title: String {
        switch self {
        case .good: return "Good"
        case .nearestInWindow: return "Nearest in-window match"
        case .slack: return "Slack"
        case .heavyForWood: return "Heavy for this wood"
        case .tooCloseToBreaking: return "Too close to breaking"
        }
    }
}

enum Unavailability: Equatable {
    case overAtLightest
    case slackAtHeaviest
    case pastBreakingLoad
    case noneInWindow

    var explanation: String {
        switch self {
        case .overAtLightest:
            return "Already over the window at the lightest gauge."
        case .slackAtHeaviest:
            return "Still slack at the heaviest gauge."
        case .pastBreakingLoad:
            return "The gauges inside the tension window are past 65% of breaking load."
        case .noneInWindow:
            return "No gauge lands inside the tension window."
        }
    }
}

struct StringEvaluation: Equatable, Identifiable {
    let string: GuitarString
    let tensionPounds: Double
    let tensionKilograms: Double
    /// Fraction of ASTM A228 minimum breaking load. Plain steel only.
    let breakFraction: Double?

    var id: String { string.id }

    func formula(lengthInches: Double, frequencyHertz: Double) -> String {
        let unitWeight = String(format: "%.8f", string.unitWeightPoundsPerInch)
        let length = String(format: "%.3f", lengthInches)
        let frequency = String(format: "%.2f", frequencyHertz)
        let pounds = String(format: "%.2f", tensionPounds)
        let kilograms = String(format: "%.2f", tensionKilograms)
        return "T = \(unitWeight) × (2 × \(length) in × \(frequency) Hz)² / 386.4 = \(pounds) lbf (\(kilograms) kg)"
    }
}

struct FamilyCalculation: Equatable {
    let best: StringEvaluation
    let lighter: StringEvaluation?
    let heavier: StringEvaluation?
    /// Diameter of plain steel that would sit on the target tension. Plain steel only.
    let idealPlainDiameterInches: Double?
    let fit: Fit
}

enum FamilyOutcome: Equatable {
    case match(FamilyCalculation)
    case unavailable(StringKind, Unavailability)
}

struct PickerResult: Equatable {
    let pitch: Pitch
    let lengthInches: Double
    let lengthCentimetres: Double
    let window: TensionWindow
    let plain: FamilyOutcome
    let wound: FamilyOutcome
}

enum StringPhysics {
    static let referenceFrequencyHertz = 440.0
    /// Inches per second squared, the constant in the published tension formula.
    static let gravityInchesPerSecondSquared = 386.4
    static let poundsToKilograms = 0.45359237
    static let maxPlainBreakFraction = 0.65
    /// A pick this close to the aim is called good. Farther, but still inside the window, is the nearest match.
    static let goodTargetDistanceKilograms = 0.5

    /// T (lbf) = UW × (2 × L × F)² / 386.4
    static func tensionPounds(unitWeight: Double, lengthInches: Double, frequency: Double) -> Double {
        let span = 2 * lengthInches * frequency
        return unitWeight * span * span / gravityInchesPerSecondSquared
    }

    /// Minimum tensile strength from ASTM A228/A228M Table 1, in ksi.
    /// The table says intermediate diameters may be interpolated.
    static let tensileMinimumKsi: [(inches: Double, ksi: Double)] = [
        (0.008, 399),
        (0.009, 393),
        (0.010, 387),
        (0.011, 382),
        (0.012, 377),
        (0.013, 373),
        (0.014, 369),
        (0.015, 365),
        (0.016, 362),
        (0.018, 356),
        (0.020, 350),
        (0.022, 345),
        (0.024, 341),
        (0.026, 337),
        (0.028, 333),
        (0.030, 330),
        (0.032, 327),
        (0.034, 324),
        (0.036, 321),
        (0.038, 318),
        (0.040, 315),
        (0.042, 313),
        (0.045, 309),
        (0.048, 306),
        (0.051, 303),
    ]

    static func minimumTensileKsi(diameterInches: Double) -> Double {
        let table = tensileMinimumKsi
        if diameterInches <= table[0].inches { return table[0].ksi }
        if diameterInches >= table[table.count - 1].inches { return table[table.count - 1].ksi }
        for index in 1..<table.count {
            let upper = table[index]
            let lower = table[index - 1]
            if diameterInches <= upper.inches {
                let span = upper.inches - lower.inches
                let t = (diameterInches - lower.inches) / span
                return lower.ksi + t * (upper.ksi - lower.ksi)
            }
        }
        return table[table.count - 1].ksi
    }

    static func breakingLoadPounds(diameterInches: Double) -> Double {
        let psi = minimumTensileKsi(diameterInches: diameterInches) * 1000
        let area = Double.pi * (diameterInches / 2) * (diameterInches / 2)
        return psi * area
    }

    /// Density implied by the published .008 plain-steel unit weight, in lb/in³.
    static var plainSteelDensity: Double {
        let area = Double.pi * (0.008 / 2) * (0.008 / 2)
        return 0.00001418 / area
    }

    static func idealPlainDiameterInches(targetPounds: Double, lengthInches: Double, frequency: Double) -> Double {
        let span = 2 * lengthInches * frequency
        let unitWeight = targetPounds * gravityInchesPerSecondSquared / (span * span)
        let area = unitWeight / plainSteelDensity
        return 2 * sqrt(area / Double.pi)
    }

    static func fit(of evaluation: StringEvaluation, in window: TensionWindow) -> Fit {
        if let fraction = evaluation.breakFraction, fraction > maxPlainBreakFraction {
            return .tooCloseToBreaking
        }
        if evaluation.tensionKilograms < window.minimumKilograms {
            return .slack
        }
        if evaluation.tensionKilograms > window.maximumKilograms {
            return .heavyForWood
        }
        let distance = abs(evaluation.tensionKilograms - window.targetKilograms)
        return distance <= goodTargetDistanceKilograms ? .good : .nearestInWindow
    }
}

enum StringPicker {
    static func calculate(
        note rawNote: String,
        length: Double,
        unit: LengthUnit,
        preset: WoodPreset
    ) -> PickerResult? {
        guard let pitch = Pitch.parse(rawNote), length > 0, length.isFinite else { return nil }
        let inches = unit.toInches(length)
        guard inches > 0, inches.isFinite else { return nil }
        let window = preset.window
        return PickerResult(
            pitch: pitch,
            lengthInches: inches,
            lengthCentimetres: inches * 2.54,
            window: window,
            plain: evaluate(
                StringCatalog.plainSteel,
                kind: .plainSteel,
                frequency: pitch.frequencyHertz,
                lengthInches: inches,
                window: window
            ),
            wound: evaluate(
                StringCatalog.woundSteel,
                kind: .woundSteel,
                frequency: pitch.frequencyHertz,
                lengthInches: inches,
                window: window
            )
        )
    }

    static func evaluate(
        _ strings: [GuitarString],
        kind: StringKind,
        frequency: Double,
        lengthInches: Double,
        window: TensionWindow
    ) -> FamilyOutcome {
        let evaluations = strings.map { string in
            evaluateString(string, frequency: frequency, lengthInches: lengthInches)
        }
        let eligible = evaluations.indices.filter { index in
            isEligible(evaluations[index], window: window)
        }
        guard !eligible.isEmpty else {
            return .unavailable(kind, reason(for: evaluations, window: window))
        }

        guard let bestIndex = eligible.min(by: { left, right in
            let leftDistance = abs(evaluations[left].tensionKilograms - window.targetKilograms)
            let rightDistance = abs(evaluations[right].tensionKilograms - window.targetKilograms)
            if abs(leftDistance - rightDistance) > 0.000001 {
                return leftDistance < rightDistance
            }
            return evaluations[left].string.gaugeInches < evaluations[right].string.gaugeInches
        }) else {
            return .unavailable(kind, .noneInWindow)
        }

        let ideal: Double?
        if kind == .plainSteel {
            let targetPounds = window.targetKilograms / StringPhysics.poundsToKilograms
            ideal = StringPhysics.idealPlainDiameterInches(
                targetPounds: targetPounds,
                lengthInches: lengthInches,
                frequency: frequency
            )
        } else {
            ideal = nil
        }

        return .match(
            FamilyCalculation(
                best: evaluations[bestIndex],
                lighter: bestIndex > 0 ? evaluations[bestIndex - 1] : nil,
                heavier: bestIndex + 1 < evaluations.count ? evaluations[bestIndex + 1] : nil,
                idealPlainDiameterInches: ideal,
                fit: StringPhysics.fit(of: evaluations[bestIndex], in: window)
            )
        )
    }

    private static func evaluateString(
        _ string: GuitarString,
        frequency: Double,
        lengthInches: Double
    ) -> StringEvaluation {
        let pounds = StringPhysics.tensionPounds(
            unitWeight: string.unitWeightPoundsPerInch,
            lengthInches: lengthInches,
            frequency: frequency
        )
        let fraction: Double?
        if string.kind == .plainSteel {
            fraction = pounds / StringPhysics.breakingLoadPounds(diameterInches: string.gaugeInches)
        } else {
            fraction = nil
        }
        return StringEvaluation(
            string: string,
            tensionPounds: pounds,
            tensionKilograms: pounds * StringPhysics.poundsToKilograms,
            breakFraction: fraction
        )
    }

    private static func isEligible(_ evaluation: StringEvaluation, window: TensionWindow) -> Bool {
        let inWindow = evaluation.tensionKilograms >= window.minimumKilograms
            && evaluation.tensionKilograms <= window.maximumKilograms
        guard inWindow else { return false }
        if let fraction = evaluation.breakFraction, fraction > StringPhysics.maxPlainBreakFraction {
            return false
        }
        return true
    }

    private static func reason(for evaluations: [StringEvaluation], window: TensionWindow) -> Unavailability {
        guard let lightest = evaluations.first, let heaviest = evaluations.last else {
            return .noneInWindow
        }
        if lightest.tensionKilograms > window.maximumKilograms {
            return .overAtLightest
        }
        let insideWindow = evaluations.contains { evaluation in
            evaluation.tensionKilograms >= window.minimumKilograms
                && evaluation.tensionKilograms <= window.maximumKilograms
        }
        if insideWindow {
            return .pastBreakingLoad
        }
        if heaviest.tensionKilograms < window.minimumKilograms {
            return .slackAtHeaviest
        }
        return .noneInWindow
    }
}

func formatKilograms(_ value: Double) -> String {
    if abs(value - value.rounded()) < 0.05 {
        return String(format: "%.0f", value)
    }
    return String(format: "%.1f", value)
}
