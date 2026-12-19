import Foundation

enum StringKind: String, Equatable {
    case plainSteel = "Plain steel"
    case woundSteel = "Wound steel"

    var shortName: String {
        switch self {
        case .plainSteel: return "plain steel"
        case .woundSteel: return "wound steel"
        }
    }
}

/// A guitar string you can buy, identified by its outer gauge.
struct GuitarString: Equatable, Identifiable {
    let gaugeInches: Double
    /// Pounds per inch. Published chart value, not a density estimate.
    let unitWeightPoundsPerInch: Double
    let kind: StringKind

    var id: String { "\(kind.rawValue)-\(gaugeInches)" }

    var gaugeMillimetres: Double { gaugeInches * 25.4 }

    /// D'Addario item number, such as PL020 or NW046.
    var itemCode: String {
        let prefix = kind == .plainSteel ? "PL" : "NW"
        return prefix + String(gaugeLabel.dropFirst())
    }

    /// Shop label such as ".016" or ".0085".
    var gaugeLabel: String {
        let thousandths = gaugeInches * 1000
        let tenths = (thousandths * 10).rounded() / 10
        if abs(tenths - tenths.rounded()) < 0.001 {
            return String(format: ".%03.0f", tenths)
        }
        return String(format: ".%04.0f", tenths * 10)
    }

    var displayName: String { "\(gaugeLabel) \(kind.shortName)" }
}

/// Unit weights are pounds per inch from the D'Addario string-tension
/// specification: plain steel (PL) and nickel-plated steel round wound (NW).
/// Wound entries are a steel core with a steel wrap. Bronze is not included.
/// Tension in pounds is UW × (2 × L × F)² / 386.4, with L in inches and F in hertz.
enum StringCatalog {
    static let plainSteel: [GuitarString] = plainWeights.map {
        GuitarString(gaugeInches: $0.0, unitWeightPoundsPerInch: $0.1, kind: .plainSteel)
    }

    static let woundSteel: [GuitarString] = woundWeights.map {
        GuitarString(gaugeInches: $0.0, unitWeightPoundsPerInch: $0.1, kind: .woundSteel)
    }

    private static let plainWeights: [(Double, Double)] = [
        (0.008, 0.00001418),
        (0.0085, 0.00001601),
        (0.009, 0.00001794),
        (0.0095, 0.00001999),
        (0.010, 0.00002215),
        (0.0105, 0.00002442),
        (0.011, 0.00002680),
        (0.0115, 0.00002930),
        (0.012, 0.00003190),
        (0.013, 0.00003744),
        (0.0135, 0.00004037),
        (0.014, 0.00004342),
        (0.015, 0.00004984),
        (0.016, 0.00005671),
        (0.017, 0.00006402),
        (0.018, 0.00007177),
        (0.019, 0.00007997),
        (0.020, 0.00008861),
        (0.022, 0.00010722),
        (0.024, 0.00012760),
        (0.026, 0.00014975),
    ]

    private static let woundWeights: [(Double, Double)] = [
        (0.017, 0.00005524),
        (0.018, 0.00006215),
        (0.019, 0.00006947),
        (0.020, 0.00007495),
        (0.021, 0.00008293),
        (0.022, 0.00009184),
        (0.024, 0.00010857),
        (0.026, 0.00012671),
        (0.028, 0.00014666),
        (0.030, 0.00017236),
        (0.032, 0.00019347),
        (0.034, 0.00021590),
        (0.036, 0.00023964),
        (0.038, 0.00026471),
        (0.039, 0.00027932),
        (0.042, 0.00032279),
        (0.044, 0.00035182),
        (0.046, 0.00038216),
        (0.048, 0.00041382),
        (0.049, 0.00043014),
        (0.052, 0.00048109),
        (0.054, 0.00053838),
        (0.056, 0.00057598),
        (0.059, 0.00064191),
        (0.060, 0.00066542),
        (0.062, 0.00070697),
        (0.064, 0.00074984),
        (0.066, 0.00079889),
        (0.068, 0.00084614),
        (0.070, 0.00089304),
    ]
}
