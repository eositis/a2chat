import AppKit
import Combine
import SwiftUI

enum AppScreen: Equatable {
    case library
    case newKokle
    case editor
}

final class AppModel: ObservableObject {
    @Published var archive: KokleArchive
    @Published var screen: AppScreen
    @Published var draft: KokleConfig?
    @Published var confirmDelete = false

    @Published var name = ""
    @Published var details = ""
    @Published var stringCountText = "11"
    @Published var lowestNote = "A3"
    @Published var key: KokleKey = .e
    @Published var woundThrough = "G#"
    @Published var longestText = "54"
    @Published var shortestText = "22"
    @Published var gaugeUnit: GaugeUnit = .millimetres
    @Published var firstGaugeText = ""
    @Published var lastGaugeText = ""
    @Published var formError: String?

    init(archive: KokleArchive = KokleStore.load()) {
        var loaded = archive
        let saved = loaded.kokles
        for index in loaded.kokles.indices {
            KokleEstimator.refresh(&loaded.kokles[index], library: saved)
        }
        self.archive = loaded
        if let id = loaded.lastOpenedId, loaded.kokles.contains(where: { $0.id == id }) {
            draft = loaded.kokles.first { $0.id == id }
            screen = .editor
        } else if loaded.kokles.isEmpty {
            screen = .newKokle
        } else {
            screen = .library
        }
        persist()
    }

    func open(_ config: KokleConfig) {
        var refreshed = config
        KokleEstimator.refresh(&refreshed, library: archive.kokles)
        draft = refreshed
        if let index = archive.kokles.firstIndex(where: { $0.id == refreshed.id }) {
            archive.kokles[index] = refreshed
        }
        archive.lastOpenedId = refreshed.id
        screen = .editor
        persist()
    }

    func showLibrary() {
        screen = archive.kokles.isEmpty ? .newKokle : .library
    }

    func beginNew() {
        formError = nil
        screen = .newKokle
    }

    func createKokle() {
        formError = nil
        guard let count = Int(stringCountText.trimmingCharacters(in: .whitespaces)),
              let longest = parseNumber(longestText),
              let shortest = parseNumber(shortestText)
        else {
            formError = "Enter the string count and both lengths."
            return
        }
        let first = optionalGauge(firstGaugeText)
        let last = optionalGauge(lastGaugeText)
        if !firstGaugeText.trimmingCharacters(in: .whitespaces).isEmpty, first == nil {
            formError = "The first gauge is not a size or a PL/NW code."
            return
        }
        if !lastGaugeText.trimmingCharacters(in: .whitespaces).isEmpty, last == nil {
            formError = "The last gauge is not a size or a PL/NW code."
            return
        }
        guard var config = KokleEstimator.makeConfig(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            details: details.trimmingCharacters(in: .whitespacesAndNewlines),
            stringCount: count,
            lowestNote: lowestNote,
            key: key,
            woundThrough: woundThrough,
            longestCm: longest,
            shortestCm: shortest,
            gaugeUnit: gaugeUnit,
            firstGaugeMm: first,
            lastGaugeMm: last,
            library: archive.kokles
        ) else {
            formError = "Check the key, lowest note, string count, and lengths. The lowest note must belong to the key, and the longest string must be longer than the shortest."
            return
        }
        if config.name.isEmpty { config.name = "Kokle" }
        archive.kokles.append(config)
        open(config)
    }

    func updateLength(index: Int, text: String) {
        guard var config = draft, config.strings.indices.contains(index) else { return }
        guard text != config.strings[index].lengthText else { return }
        config.strings[index].lengthText = text
        config.strings[index].lengthEdited = true
        if let value = parseNumber(text), value > 0 {
            config.strings[index].lengthCm = value
            KokleEstimator.refresh(&config, library: archive.kokles)
            config.strings[index].lengthText = text
        }
        draft = config
        replaceDraftInArchive()
    }

    func updateGauge(index: Int, text: String) {
        guard var config = draft, config.strings.indices.contains(index) else { return }
        guard text != config.strings[index].gaugeText else { return }
        config.strings[index].gaugeText = text
        config.strings[index].gaugeEdited = true
        let match: GuitarString?
        if let coded = StringTension.match(code: text) {
            match = coded
        } else if let value = parseNumber(text), value > 0 {
            let millimetres = config.gaugeUnit.millimetres(from: value)
            if config.strings[index].kindEdited {
                match = StringTension.nearest(gaugeMm: millimetres, wound: config.strings[index].wound)
            } else {
                match = StringTension.nearestAny(gaugeMm: millimetres)
            }
        } else {
            match = nil
        }
        if let match {
            KokleEstimator.apply(match, to: &config.strings[index], edited: true)
            KokleEstimator.refresh(&config, library: archive.kokles)
            config.strings[index].gaugeText = match.itemCode
        }
        draft = config
        replaceDraftInArchive()
    }

    func updateWound(index: Int, wound: Bool) {
        guard var config = draft, config.strings.indices.contains(index) else { return }
        guard wound != config.strings[index].wound else { return }
        config.strings[index].wound = wound
        config.strings[index].kindEdited = true
        if config.strings[index].gaugeEdited,
           let match = StringTension.nearest(gaugeMm: config.strings[index].gaugeMm, wound: wound) {
            KokleEstimator.apply(match, to: &config.strings[index], edited: true)
            config.strings[index].kindEdited = true
        }
        KokleEstimator.refresh(&config, library: archive.kokles)
        draft = config
        replaceDraftInArchive()
    }

    func setKey(_ key: KokleKey) {
        guard var config = draft else { return }
        config.key = key
        KokleEstimator.refresh(&config, library: archive.kokles)
        draft = config
        replaceDraftInArchive()
    }

    func setWoundThrough(_ note: String) {
        guard var config = draft else { return }
        config.woundThrough = note
        KokleEstimator.refresh(&config, library: archive.kokles)
        draft = config
        replaceDraftInArchive()
    }

    func setGaugeUnit(_ unit: GaugeUnit) {
        guard var config = draft else { return }
        config.gaugeUnit = unit
        for index in config.strings.indices {
            if let match = StringTension.nearest(gaugeMm: config.strings[index].gaugeMm, wound: config.strings[index].wound) {
                config.strings[index].gaugeText = match.itemCode
            }
        }
        draft = config
        replaceDraftInArchive()
    }

    func deleteCurrent() {
        guard let id = draft?.id else { return }
        archive.kokles.removeAll { $0.id == id }
        archive.lastOpenedId = archive.kokles.last?.id
        draft = nil
        persist()
        showLibrary()
    }

    func printDraft() {
        guard let draft else { return }
        let view = NSTextView(frame: NSRect(x: 0, y: 0, width: 540, height: 720))
        view.string = KoklePrintout.text(for: draft)
        view.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
        let operation = NSPrintOperation(view: view)
        operation.jobTitle = draft.name
        operation.run()
    }

    private func replaceDraftInArchive() {
        guard let draft else { return }
        if let index = archive.kokles.firstIndex(where: { $0.id == draft.id }) {
            archive.kokles[index] = draft
        }
        archive.lastOpenedId = draft.id
        persist()
    }

    private func persist() {
        try? KokleStore.save(archive)
    }

    private func optionalGauge(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let match = StringTension.match(code: trimmed) {
            return match.gaugeMillimetres
        }
        guard let value = parseNumber(trimmed), value > 0 else { return nil }
        return gaugeUnit.millimetres(from: value)
    }

    private func parseNumber(_ text: String) -> Double? {
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(normalized), value.isFinite else { return nil }
        return value
    }
}

public struct ContentView: View {
    @StateObject private var model = AppModel()

    public init() {}

    public var body: some View {
        Group {
            switch model.screen {
            case .library:
                LibraryView(model: model)
            case .newKokle:
                NewKokleView(model: model)
            case .editor:
                EditorView(model: model)
            }
        }
        .frame(minWidth: 920, minHeight: 620)
    }
}

private struct LibraryView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Saved kokles")
                .font(.title2)
            Text("Open a saved instrument, or start a new one. Estimates for a new kokle use a saved instrument with similar string lengths when one exists.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            List(model.archive.kokles) { config in
                HStack {
                    VStack(alignment: .leading) {
                        Text(config.name).font(.headline)
                        Text("Key of \(config.key.title), \(config.stringCount) strings from \(config.lowestNote), \(formatCm(config.longestCm))–\(formatCm(config.shortestCm)) cm")
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Open") { model.open(config) }
                }
            }
            HStack {
                Button("New kokle") { model.beginNew() }
                Spacer()
            }
        }
        .padding(20)
    }
}

private struct NewKokleView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("New kokle")
                    .font(.title2)
                TextField("Name", text: $model.name)
                TextField("Description", text: $model.details)
                HStack {
                    TextField("Number of strings", text: $model.stringCountText)
                    TextField("Lowest note", text: $model.lowestNote)
                    Picker("Key", selection: $model.key) {
                        ForEach(KokleKey.allCases) { key in
                            Text(key.title).tag(key)
                        }
                    }
                }
                HStack {
                    TextField("Longest string, cm", text: $model.longestText)
                    TextField("Shortest string, cm", text: $model.shortestText)
                }
                Text("First and last gauge are optional. Use millimetres, inches, or a D'Addario code such as PL020 or NW046. They set the tension the other strings are estimated to match. Each estimated string stays near that tension and uses the PL or NW gauge with the lower tension.")
                    .foregroundStyle(.secondary)
                HStack {
                    Picker("Gauge unit", selection: $model.gaugeUnit) {
                        ForEach(GaugeUnit.allCases) { unit in
                            Text(unit.title).tag(unit)
                        }
                    }
                    .frame(width: 160)
                    TextField("First gauge or PL/NW", text: $model.firstGaugeText)
                    TextField("Last gauge or PL/NW", text: $model.lastGaugeText)
                }
                if let formError = model.formError {
                    Text(formError).foregroundStyle(.red)
                }
                HStack {
                    if !model.archive.kokles.isEmpty {
                        Button("Saved kokles") { model.showLibrary() }
                    }
                    Spacer()
                    Button("Build string table") { model.createKokle() }
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(20)
            .textFieldStyle(.roundedBorder)
        }
    }
}

private struct EditorView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let draft = model.draft {
                HStack {
                    VStack(alignment: .leading) {
                        Text(draft.name).font(.title2)
                        if !draft.details.isEmpty {
                            Text(draft.details).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Picker("Key", selection: keyBinding) {
                        ForEach(KokleKey.allCases) { key in
                            Text(key.title).tag(key)
                        }
                    }
                    .frame(width: 90)
                    Picker("Gauge", selection: gaugeUnitBinding) {
                        ForEach(GaugeUnit.allCases) { unit in
                            Text(unit.title).tag(unit)
                        }
                    }
                    .frame(width: 140)
                    Button("Print") { model.printDraft() }
                    Button("Saved kokles") { model.showLibrary() }
                    Button("Delete", role: .destructive) { model.confirmDelete = true }
                }
                Text("Edit a length, gauge, or type to match the instrument. Edited cells stay as you left them and are marked edited. Estimated strings stay near the target tension and use the PL or NW gauge with the lower tension. Break tension is shown for plain strings.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                header
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(Array(draft.strings.enumerated()), id: \.element.id) { index, string in
                            StringRow(model: model, index: index, string: string, unit: draft.gaugeUnit)
                        }
                    }
                }
            }
        }
        .padding(20)
        .confirmationDialog("Delete this kokle?", isPresented: $model.confirmDelete) {
            Button("Delete", role: .destructive) { model.deleteCurrent() }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var keyBinding: Binding<KokleKey> {
        Binding(
            get: { model.draft?.key ?? .e },
            set: { model.setKey($0) }
        )
    }

    private var gaugeUnitBinding: Binding<GaugeUnit> {
        Binding(
            get: { model.draft?.gaugeUnit ?? .millimetres },
            set: { model.setGaugeUnit($0) }
        )
    }

    private var header: some View {
        HStack {
            Text("#").frame(width: 28, alignment: .leading)
            Text("Note").frame(width: 52, alignment: .leading)
            Text("Length cm").frame(width: 90, alignment: .leading)
            Text("String").frame(width: 90, alignment: .leading)
            Text("Type").frame(width: 120, alignment: .leading)
            Text("Tension").frame(width: 90, alignment: .leading)
            Text("Break").frame(width: 90, alignment: .leading)
            Text("Size").frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}

private struct StringRow: View {
    @ObservedObject var model: AppModel
    let index: Int
    let string: KokleString
    let unit: GaugeUnit

    var body: some View {
        HStack {
            Text("\(index + 1)").frame(width: 28, alignment: .leading)
            Text(string.noteName).frame(width: 52, alignment: .leading)
            TextField("cm", text: lengthBinding)
                .frame(width: 90)
            TextField("PL020", text: gaugeBinding)
                .frame(width: 90)
            Picker("Type", selection: woundBinding) {
                Text("Plain").tag(false)
                Text("Wound").tag(true)
            }
            .labelsHidden()
            .frame(width: 120)
            Text(tensionLabel)
                .frame(width: 90, alignment: .leading)
                .monospacedDigit()
            Text(breakLabel)
                .frame(width: 90, alignment: .leading)
                .monospacedDigit()
            Text(wireLabel)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .textFieldStyle(.roundedBorder)
    }

    private var lengthBinding: Binding<String> {
        Binding(
            get: { model.draft?.strings[index].lengthText ?? string.lengthText },
            set: { model.updateLength(index: index, text: $0) }
        )
    }

    private var gaugeBinding: Binding<String> {
        Binding(
            get: { model.draft?.strings[index].gaugeText ?? string.gaugeText },
            set: { model.updateGauge(index: index, text: $0) }
        )
    }

    private var woundBinding: Binding<Bool> {
        Binding(
            get: { model.draft?.strings[index].wound ?? string.wound },
            set: { model.updateWound(index: index, wound: $0) }
        )
    }

    private var tensionLabel: String {
        guard let kg = KokleEstimator.tensionKg(for: model.draft?.strings[index] ?? string) else { return "—" }
        return String(format: "%.2f kg", kg)
    }

    private var breakLabel: String {
        let current = model.draft?.strings[index] ?? string
        guard let match = StringTension.nearest(gaugeMm: current.gaugeMm, wound: current.wound),
              let breaking = StringTension.breakKilograms(for: match)
        else { return "—" }
        return String(format: "%.2f kg", breaking)
    }

    private var wireLabel: String {
        let current = model.draft?.strings[index] ?? string
        var text = String(format: "%.2f mm · %.3f in", current.gaugeMm, current.gaugeMm / 25.4)
        if current.lengthEdited || current.gaugeEdited || current.kindEdited {
            text += " · edited"
        }
        return text
    }
}

private func formatCm(_ value: Double) -> String {
    String(format: "%.1f", value)
}
