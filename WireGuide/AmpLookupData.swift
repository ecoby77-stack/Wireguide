import Foundation

/// Single-lookup amp sizing for copper THHN/THWN-2.
/// Wire size uses the 75 °C column of NEC Table 310.16, with NEC 240.4(D)
/// small-conductor limits. The equipment grounding conductor follows
/// Table 250.122. EMT fill reuses the Chapter 9 engine.
enum AmpLookupData {
    static let standardBreakers: [Int] = [15, 20, 30, 40, 50, 60, 100, 125, 150, 200]
    static let defaultAmps: Double = 50
    static let maximumTableAmps: Double = 230

    static let dwellingNote =
        "Dwelling service or main feeder only — NEC 310.12 (83% rule). Not for subpanel feeders."

    static let exceedsTableMessage =
        "This load is above 230 A, the 75 °C ampacity of 4/0 AWG copper. Use parallel conductors or a kcmil size, which this lookup does not cover."

    enum WiringConfig: String, CaseIterable, Identifiable, Hashable {
        case twoWireGround = "2W + G"
        case threeWireGround = "3W + G"
        case threePhaseThreeWireGround = "3Ø 3W + G"
        case threePhaseFourWireGround = "3Ø 4W + G"

        var id: String { rawValue }

        /// Ungrounded and neutral conductors. The EGC is added separately.
        var circuitConductorCount: Int {
            switch self {
            case .twoWireGround: return 2
            case .threeWireGround, .threePhaseThreeWireGround: return 3
            case .threePhaseFourWireGround: return 4
            }
        }
    }

    struct GroundSize: Equatable {
        let id: String
        let label: String
    }

    struct FillBreakdown: Equatable {
        let conductorSummary: String
        let smallest: ConduitFillData.FillResult
        let nextSize: ConduitFillData.FillResult?
    }

    struct LookupResult: Equatable {
        let amps: Double
        let config: WiringConfig
        let dwellingService: Bool
        let wire: WireAmpacity
        let ground: GroundSize
        let fill: FillBreakdown?
        let fillMessage: String?
    }

    enum Outcome: Equatable {
        case needsPositiveAmps
        case exceedsTable
        case sized(LookupResult)
    }

    /// NEC Table 250.122 copper equipment grounding conductor.
    static func equipmentGround(forAmps amps: Double) -> GroundSize? {
        guard amps > 0 else { return nil }
        let id: String
        switch amps {
        case ...15: id = "14"
        case ...20: id = "12"
        case ...60: id = "10"
        case ...100: id = "8"
        case ...200: id = "6"
        case ...300: id = "4"
        default: return nil
        }
        guard let conductor = ConduitFillData.conductor(id: id) else { return nil }
        return GroundSize(id: conductor.id, label: conductor.label)
    }

    /// Usable 75 °C ampacity after the NEC 240.4(D) small-conductor cap.
    static func usableAmpacity75C(_ wire: WireAmpacity) -> Int {
        if let limit = WireData.smallConductorLimits.first(where: { $0.id == wire.id }) {
            return min(wire.ampacity75C, limit.maxOvercurrent)
        }
        return wire.ampacity75C
    }

    static func showsDwellingToggle(forAmps amps: Double) -> Bool {
        amps >= 100 && amps <= 200
    }

    /// NEC Table 310.12 copper dwelling service and main feeder sizes, 100 A through 200 A.
    /// Ratings that are not listed use 83 percent of the ampere rating.
    static func dwellingWire(forAmps amps: Double) -> WireAmpacity? {
        let sizeID: String?
        switch amps {
        case 100: sizeID = "4"
        case 110: sizeID = "4"
        case 125: sizeID = "2"
        case 150: sizeID = "1"
        case 175: sizeID = "1/0"
        case 200: sizeID = "2/0"
        default: sizeID = nil
        }
        if let sizeID {
            return WireData.copperTHHN.first { $0.id == sizeID }
        }
        let required = amps * 0.83
        return WireData.copperTHHN.first { Double($0.ampacity75C) + 1e-9 >= required }
    }

    static func standardWire(forAmps amps: Double) -> WireAmpacity? {
        WireData.copperTHHN.first { Double(usableAmpacity75C($0)) + 1e-9 >= amps }
    }

    static func lookup(amps: Double, config: WiringConfig, dwellingService: Bool) -> Outcome {
        guard amps > 0 else { return .needsPositiveAmps }
        if amps > maximumTableAmps {
            return .exceedsTable
        }

        let applyDwelling = dwellingService && showsDwellingToggle(forAmps: amps)
        let wire = applyDwelling ? dwellingWire(forAmps: amps) : standardWire(forAmps: amps)
        guard let wire, let ground = equipmentGround(forAmps: amps) else {
            return .exceedsTable
        }

        let rows = fillRows(circuitSizeID: wire.id, circuitCount: config.circuitConductorCount, groundID: ground.id)
        let summary = conductorSummary(
            circuitSizeID: wire.id,
            circuitCount: config.circuitConductorCount,
            ground: ground
        )

        if let smallest = ConduitFillData.smallestFittingConduit(rows: rows),
           let smallestResult = ConduitFillData.evaluate(rows: rows, conduit: smallest) {
            let next = nextConduit(after: smallest.id).flatMap { ConduitFillData.evaluate(rows: rows, conduit: $0) }
            return .sized(
                LookupResult(
                    amps: amps,
                    config: config,
                    dwellingService: applyDwelling,
                    wire: wire,
                    ground: ground,
                    fill: FillBreakdown(conductorSummary: summary, smallest: smallestResult, nextSize: next),
                    fillMessage: nil
                )
            )
        }

        return .sized(
            LookupResult(
                amps: amps,
                config: config,
                dwellingService: applyDwelling,
                wire: wire,
                ground: ground,
                fill: nil,
                fillMessage: "These conductors do not fit in 4 in EMT. Use a larger raceway or parallel runs."
            )
        )
    }

    static func fillRows(circuitSizeID: String, circuitCount: Int, groundID: String) -> [ConduitFillData.FillRow] {
        var rows = [
            ConduitFillData.FillRow(id: UUID(), sizeID: circuitSizeID, quantity: circuitCount)
        ]
        rows.append(ConduitFillData.FillRow(id: UUID(), sizeID: groundID, quantity: 1))
        return rows
    }

    static func conductorSummary(circuitSizeID: String, circuitCount: Int, ground: GroundSize) -> String {
        let circuitLabel = ConduitFillData.conductor(id: circuitSizeID)?.label ?? circuitSizeID
        return "\(circuitCount) × \(circuitLabel) + 1 × \(ground.label) EGC"
    }

    static func nextConduit(after id: String) -> ConduitFillData.ConduitSize? {
        guard let index = ConduitFillData.emtSizes.firstIndex(where: { $0.id == id }) else { return nil }
        let next = index + 1
        guard next < ConduitFillData.emtSizes.count else { return nil }
        return ConduitFillData.emtSizes[next]
    }
}
