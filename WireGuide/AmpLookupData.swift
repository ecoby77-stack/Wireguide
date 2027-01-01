import Foundation

/// Single-lookup amp sizing for copper THHN/THWN-2.
/// Wire size uses the 75 °C column of NEC Table 310.16, with NEC 240.4(D)
/// small-conductor limits. The equipment grounding conductor follows
/// Table 250.122. EMT fill reuses the Chapter 9 engine.
enum AmpLookupData {
    static let standardBreakers: [Int] = [15, 20, 30, 40, 50, 60, 100, 125, 150, 200]
    static let standardWattages: [Int] = [1500, 4500, 4800, 7200, 9600, 12000]
    static let voltages: [Int] = [120, 208, 240, 277, 480]
    static let defaultAmps: Double = 50
    static let defaultWatts: Double = 4500
    static let defaultVolts: Int = 240
    static let maximumTableAmps: Double = 230
    static let continuousMultiplier: Double = 1.25

    static let continuousNote =
        "Result uses load current. Continuous loads of 3 hours or more, such as EV chargers and water heaters, are sized at 125% per NEC 210.19(A) and 210.20(A)."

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

        var isThreePhase: Bool {
            switch self {
            case .twoWireGround, .threeWireGround: return false
            case .threePhaseThreeWireGround, .threePhaseFourWireGround: return true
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

    /// Three-phase 120 V is not a normal system. 480 V is treated as three-phase.
    static func voltageHint(volts: Int, config: WiringConfig) -> String? {
        if config.isThreePhase && volts == 120 {
            return "120 V is not a normal three-phase system. Pick 208, 240, 277, or 480 V."
        }
        if !config.isThreePhase && volts == 480 {
            return "480 V is normally a three-phase system. Switch to a 3Ø wiring config, or pick 120, 208, 240, or 277 V."
        }
        return nil
    }

    /// Single-phase I = W / V. Three-phase I = W / (V × √3).
    static func loadAmps(watts: Double, volts: Int, config: WiringConfig) -> Double? {
        guard watts > 0, volts > 0, voltageHint(volts: volts, config: config) == nil else { return nil }
        if config.isThreePhase {
            return watts / (Double(volts) * 3.0.squareRoot())
        }
        return watts / Double(volts)
    }

    static func sizingAmps(loadAmps: Double, continuousLoad: Bool) -> Double {
        continuousLoad ? loadAmps * continuousMultiplier : loadAmps
    }

    static func conversionSummary(watts: Double, volts: Int, config: WiringConfig, loadAmps: Double) -> String {
        let wattsText = formatNumber(watts, fractionDigits: watts.rounded() == watts ? 0 : 1)
        let ampsText = String(format: "%.1f", loadAmps)
        if config.isThreePhase {
            return "\(wattsText) W ÷ (\(volts) V × √3) = \(ampsText) A"
        }
        return "\(wattsText) W ÷ \(volts) V = \(ampsText) A"
    }

    static func lookup(
        amps: Double,
        config: WiringConfig,
        dwellingService: Bool,
        continuousLoad: Bool = false
    ) -> Outcome {
        let sizing = sizingAmps(loadAmps: amps, continuousLoad: continuousLoad)
        guard sizing > 0 else { return .needsPositiveAmps }
        if sizing > maximumTableAmps {
            return .exceedsTable
        }

        let applyDwelling = dwellingService && showsDwellingToggle(forAmps: sizing)
        let wire = applyDwelling ? dwellingWire(forAmps: sizing) : standardWire(forAmps: sizing)
        guard let wire, let ground = equipmentGround(forAmps: sizing) else {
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
                    amps: sizing,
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
                amps: sizing,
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

    private static func formatNumber(_ value: Double, fractionDigits: Int) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = fractionDigits
        formatter.minimumFractionDigits = 0
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }
}
