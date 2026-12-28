import SwiftUI

struct AmpLookupView: View {
    @State private var ampsText: String
    @State private var config: AmpLookupData.WiringConfig
    @State private var dwellingService = false
    @FocusState private var ampsFocused: Bool

    init() {
        _ampsText = State(initialValue: Self.formattedAmps(AmpLookupData.defaultAmps))
        _config = State(initialValue: .threeWireGround)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                ampsEditor
                breakerChips
                configPicker
                if AmpLookupData.showsDwellingToggle(forAmps: parsedAmps ?? 0) {
                    dwellingToggle
                }
                results
                citation
                disclaimer
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 20)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.large)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { ampsFocused = false }
            }
        }
        .onChange(of: parsedAmps) { _, newValue in
            if let newValue, AmpLookupData.showsDwellingToggle(forAmps: newValue) {
                return
            }
            dwellingService = false
        }
    }

    private var parsedAmps: Double? {
        let trimmed = ampsText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return Double(trimmed)
    }

    private var outcome: AmpLookupData.Outcome {
        AmpLookupData.lookup(
            amps: parsedAmps ?? 0,
            config: config,
            dwellingService: dwellingService
        )
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Amp Lookup")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(.primary)
                .accessibilityAddTraits(.isHeader)
            Text("Wire size and EMT fill from one ampere value")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var ampsEditor: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Amperes")
                .font(.headline)
            HStack(spacing: 8) {
                TextField("Amps", text: $ampsText)
                    .keyboardType(.decimalPad)
                    .focused($ampsFocused)
                    .font(.title2.monospacedDigit().weight(.semibold))
                    .foregroundStyle(.primary)
                Text("A")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color(white: 0.08))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
            )
        }
    }

    private var breakerChips: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Standard breakers")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            chipGrid(AmpLookupData.standardBreakers.map { ChipItem(id: "\($0)", title: "\($0) A") }) { item in
                ampsText = item.id
                ampsFocused = false
            } isSelected: { item in
                parsedAmps == Double(item.id)
            }
        }
    }

    private var configPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Circuit wiring")
                .font(.headline)
            chipGrid(AmpLookupData.WiringConfig.allCases.map { ChipItem(id: $0.id, title: $0.rawValue) }) { item in
                if let match = AmpLookupData.WiringConfig(rawValue: item.id) {
                    config = match
                }
            } isSelected: { item in
                config.id == item.id
            }
        }
    }

    private var dwellingToggle: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: $dwellingService) {
                Text("Dwelling service / main feeder")
                    .font(.subheadline.weight(.semibold))
            }
            .tint(Color(red: 1.0, green: 0.76, blue: 0.28))

            if dwellingService {
                Text(AmpLookupData.dwellingNote)
                    .font(.caption)
                    .foregroundStyle(Color(red: 1.0, green: 0.76, blue: 0.28))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .background(Color(white: 0.08))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    @ViewBuilder
    private var results: some View {
        switch outcome {
        case .needsPositiveAmps:
            messageCard(
                title: "Enter amperes",
                detail: "Enter a load greater than 0 A to size the wire and EMT."
            )
        case .exceedsTable:
            messageCard(
                title: "Above 4/0 AWG copper",
                detail: AmpLookupData.exceedsTableMessage
            )
        case .sized(let result):
            wireCard(result)
            fillCard(result)
        }
    }

    private func wireCard(_ result: AmpLookupData.LookupResult) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Wire size")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(result.wire.size)
                .font(.title2.weight(.bold))
            Text(result.dwellingService
                 ? "Copper THHN/THWN-2 · NEC 310.12 dwelling size"
                 : "Copper THHN/THWN-2 · 75 °C column, NEC Table 310.16")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 0) {
                ampacityCell("60°C", value: result.wire.ampacity60C)
                ampacityCell("75°C", value: result.wire.ampacity75C)
                ampacityCell("90°C", value: result.wire.ampacity90C)
            }
            .padding(.vertical, 8)
            .background(Color(white: 0.08))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            Text("EGC \(result.ground.label) copper · NEC Table 250.122")
                .font(.subheadline.weight(.semibold))

            if let limit = WireData.smallConductorLimits.first(where: { $0.id == result.wire.id }) {
                Text("NEC 240.4(D) limits \(limit.size) copper to \(limit.maxOvercurrent) A.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(white: 0.10))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func fillCard(_ result: AmpLookupData.LookupResult) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("EMT conduit fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            if let fill = result.fill {
                Text("\(fill.smallest.conduit.tradeSize) in EMT")
                    .font(.title2.weight(.bold))
                Text(fill.conductorSummary)
                    .font(.subheadline.weight(.semibold))
                Text(fillDetail(fill.smallest))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if let next = fill.nextSize {
                    Text("Next size up: \(next.conduit.tradeSize) in EMT · \(percent(next.fillPercent))% fill")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("No larger EMT size is listed in this calculator.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } else if let message = result.fillMessage {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(white: 0.10))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func messageCard(title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.title3.weight(.bold))
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(white: 0.10))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func ampacityCell(_ title: String, value: Int) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Text("\(value) A")
                .font(.subheadline.monospacedDigit().weight(.semibold))
        }
        .frame(maxWidth: .infinity)
    }

    private var citation: some View {
        Text("Wire size: NEC Table 310.16, 75 °C, with NEC 240.4(D) limits. Dwelling sizes: NEC 310.12. Ground: NEC Table 250.122. Fill: Chapter 9 Tables 1, 4, and 5.")
            .font(.caption2)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var disclaimer: some View {
        Text(WireData.disclaimer)
            .font(.caption)
            .foregroundStyle(.tertiary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
    }

    private func fillDetail(_ result: ConduitFillData.FillResult) -> String {
        let used = percent(result.fillPercent)
        let allowed = String(format: "%.0f", result.fillLimit * 100)
        let area = String(format: "%.4f", result.conductorArea)
        let allowedArea = String(format: "%.4f", result.allowedArea)
        return "\(used)% fill · \(allowed)% allowed · \(area) in² of \(allowedArea) in² · \(result.conductorCount) conductors"
    }

    private func percent(_ value: Double) -> String {
        String(format: "%.1f", value)
    }

    private func chipGrid(
        _ items: [ChipItem],
        action: @escaping (ChipItem) -> Void,
        isSelected: @escaping (ChipItem) -> Bool
    ) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(items) { item in
                Button {
                    action(item)
                } label: {
                    Text(item.title)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(isSelected(item) ? Color(red: 0.204, green: 0.702, blue: 0.980).opacity(0.28) : Color(white: 0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.primary)
            }
        }
    }

    private static func formattedAmps(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(value)
    }
}

private struct ChipItem: Identifiable {
    let id: String
    let title: String
}
