import SwiftUI

struct ConduitFillView: View {
    @State private var rows: [FillRowState]
    @State private var checkedConduitID: String
    @State private var showReference = false

    init() {
        let demo = ProcessInfo.processInfo.arguments.contains("--show-conduit-fill")
        let initial = demo ? ConduitFillData.screenshotExample : [
            ConduitFillData.FillRow(id: UUID(), sizeID: "12", quantity: 1)
        ]
        _rows = State(initialValue: initial.map { FillRowState(id: $0.id, sizeID: $0.sizeID, quantity: $0.quantity) })
        let fillRows = initial
        let smallest = ConduitFillData.smallestFittingConduit(rows: fillRows)?.id ?? "1/2"
        _checkedConduitID = State(initialValue: smallest)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                conductorEditor
                resultCard
                conduitCheck
                referenceSection
                citation
                disclaimer
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 20)
        }
        .scrollIndicators(.hidden)
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.large)
        .onChange(of: fillRows) { _, newRows in
            if let smallest = ConduitFillData.smallestFittingConduit(rows: newRows) {
                checkedConduitID = smallest.id
            }
        }
    }

    private var fillRows: [ConduitFillData.FillRow] {
        rows.map { ConduitFillData.FillRow(id: $0.id, sizeID: $0.sizeID, quantity: $0.quantity) }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Conduit Fill")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(.primary)
                .accessibilityAddTraits(.isHeader)
            Text("EMT · THHN/THWN-2 · 2023 NEC Chapter 9")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }

    private var conductorEditor: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Conductors")
                .font(.headline)

            VStack(spacing: 0) {
                ForEach($rows) { $row in
                    HStack(spacing: 10) {
                        Picker("Size", selection: $row.sizeID) {
                            ForEach(ConduitFillData.conductorSizes) { size in
                                Text(size.label).tag(size.id)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(.primary)

                        Spacer(minLength: 8)

                        Stepper(value: $row.quantity, in: 1...99) {
                            Text("\(row.quantity)")
                                .font(.body.monospacedDigit().weight(.semibold))
                                .frame(minWidth: 28, alignment: .trailing)
                        }
                        .fixedSize()

                        if rows.count > 1 {
                            Button {
                                rows.removeAll { $0.id == row.id }
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Remove row")
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    if row.id != rows.last?.id {
                        Divider().overlay(Color.white.opacity(0.08))
                    }
                }
            }
            .background(Color(white: 0.08))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
            )

            Button {
                rows.append(FillRowState(id: UUID(), sizeID: "12", quantity: 1))
            } label: {
                Label("Add wire size", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(Color(red: 0.204, green: 0.702, blue: 0.980))
        }
    }

    private var resultCard: some View {
        let smallest = ConduitFillData.smallestFittingConduit(rows: fillRows)
        let result = smallest.flatMap { ConduitFillData.evaluate(rows: fillRows, conduit: $0) }
        return VStack(alignment: .leading, spacing: 6) {
            Text("Smallest EMT that fits")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            if let result {
                Text("\(result.conduit.tradeSize) in EMT")
                    .font(.title2.weight(.bold))
                Text(fillSummary(result))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Does not fit in 4 in EMT")
                    .font(.title3.weight(.bold))
                Text("Reduce the conductor count or use a raceway larger than the sizes in this calculator.")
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

    private var conduitCheck: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Check a conduit size")
                .font(.headline)
            Picker("EMT size", selection: $checkedConduitID) {
                ForEach(ConduitFillData.emtSizes) { size in
                    Text("\(size.tradeSize) in").tag(size.id)
                }
            }
            .pickerStyle(.menu)
            .tint(.primary)

            if let conduit = ConduitFillData.conduit(id: checkedConduitID),
               let result = ConduitFillData.evaluate(rows: fillRows, conduit: conduit) {
                HStack {
                    Text(result.passes ? "PASS" : "FAIL")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(result.passes ? Color.green : Color.orange)
                    Spacer()
                    Text(fillSummary(result))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.trailing)
                }
                .padding(12)
                .background(Color(white: 0.08))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
    }

    private var referenceSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                showReference.toggle()
            } label: {
                HStack {
                    Text("Same-size maximums")
                        .font(.headline)
                    Spacer()
                    Image(systemName: showReference ? "chevron.up" : "chevron.down")
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(.primary)

            if showReference {
                Text("Maximum THHN/THWN-2 conductors of one size in EMT. Counts use the same Table 1, Table 4, and Table 5 values, with Chapter 9 Note 7 rounding.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                ScrollView(.horizontal, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        referenceHeader
                        ForEach(ConduitFillData.conductorSizes) { conductor in
                            referenceRow(conductor)
                        }
                    }
                }
            }
        }
    }

    private var referenceHeader: some View {
        HStack(spacing: 0) {
            Text("Size")
                .frame(width: 64, alignment: .leading)
            ForEach(ConduitFillData.emtSizes) { conduit in
                Text(conduit.tradeSize)
                    .frame(width: 44, alignment: .trailing)
            }
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(.secondary)
        .padding(.vertical, 6)
    }

    private func referenceRow(_ conductor: ConduitFillData.ConductorSize) -> some View {
        HStack(spacing: 0) {
            Text(conductor.label.replacingOccurrences(of: " AWG", with: ""))
                .frame(width: 64, alignment: .leading)
            ForEach(ConduitFillData.emtSizes) { conduit in
                Text("\(ConduitFillData.maximumSameSizeCount(conduit: conduit, conductor: conductor))")
                    .monospacedDigit()
                    .frame(width: 44, alignment: .trailing)
            }
        }
        .font(.caption)
        .padding(.vertical, 4)
    }

    private var citation: some View {
        Text("Fill limits: Chapter 9 Table 1 — 53% for one conductor, 31% for two, 40% for more than two. EMT areas: Table 4. THHN/THWN-2 areas: Table 5. Same-size maximums apply Note 7.")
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

    private func fillSummary(_ result: ConduitFillData.FillResult) -> String {
        let used = String(format: "%.1f", result.fillPercent)
        let allowed = String(format: "%.0f", result.fillLimit * 100)
        return "\(used)% fill · \(allowed)% allowed · \(result.conductorCount) conductors"
    }
}

private struct FillRowState: Identifiable, Equatable {
    let id: UUID
    var sizeID: String
    var quantity: Int
}
