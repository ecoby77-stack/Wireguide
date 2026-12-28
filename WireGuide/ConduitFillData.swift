import Foundation

/// EMT conduit fill for THHN/THWN-2, using 2023 NEC Chapter 9.
/// Table 1 sets the fill limit from the conductor count.
/// Table 4 gives the EMT internal area. Table 5 gives the conductor area.
/// Chapter 9 Note 7 rounds a same-size maximum up when the decimal is 0.8 or larger.
enum ConduitFillData {
    struct ConductorSize: Identifiable, Hashable {
        let id: String
        let label: String
        /// Approximate area in square inches from Chapter 9 Table 5.
        let areaSquareInches: Double
    }

    struct ConduitSize: Identifiable, Hashable {
        let id: String
        let tradeSize: String
        /// Total internal area in square inches from Chapter 9 Table 4, 100% column.
        let totalAreaSquareInches: Double
    }

    struct FillRow: Identifiable, Hashable {
        let id: UUID
        var sizeID: String
        var quantity: Int
    }

    struct FillResult: Equatable {
        let conductorCount: Int
        let conductorArea: Double
        let fillLimit: Double
        let conduit: ConduitSize
        let fillPercent: Double
        let allowedArea: Double
        let passes: Bool
    }

    /// Chapter 9 Table 5, THHN/THWN/THWN-2 approximate area, 14 AWG through 4/0.
    static let conductorSizes: [ConductorSize] = [
        ConductorSize(id: "14", label: "14 AWG", areaSquareInches: 0.0097),
        ConductorSize(id: "12", label: "12 AWG", areaSquareInches: 0.0133),
        ConductorSize(id: "10", label: "10 AWG", areaSquareInches: 0.0211),
        ConductorSize(id: "8", label: "8 AWG", areaSquareInches: 0.0366),
        ConductorSize(id: "6", label: "6 AWG", areaSquareInches: 0.0507),
        ConductorSize(id: "4", label: "4 AWG", areaSquareInches: 0.0824),
        ConductorSize(id: "3", label: "3 AWG", areaSquareInches: 0.0973),
        ConductorSize(id: "2", label: "2 AWG", areaSquareInches: 0.1158),
        ConductorSize(id: "1", label: "1 AWG", areaSquareInches: 0.1562),
        ConductorSize(id: "1/0", label: "1/0 AWG", areaSquareInches: 0.1855),
        ConductorSize(id: "2/0", label: "2/0 AWG", areaSquareInches: 0.2223),
        ConductorSize(id: "3/0", label: "3/0 AWG", areaSquareInches: 0.2679),
        ConductorSize(id: "4/0", label: "4/0 AWG", areaSquareInches: 0.3237),
    ]

    /// Chapter 9 Table 4, EMT total internal area, trade sizes 1/2 through 4.
    static let emtSizes: [ConduitSize] = [
        ConduitSize(id: "1/2", tradeSize: "1/2", totalAreaSquareInches: 0.304),
        ConduitSize(id: "3/4", tradeSize: "3/4", totalAreaSquareInches: 0.533),
        ConduitSize(id: "1", tradeSize: "1", totalAreaSquareInches: 0.864),
        ConduitSize(id: "1-1/4", tradeSize: "1-1/4", totalAreaSquareInches: 1.496),
        ConduitSize(id: "1-1/2", tradeSize: "1-1/2", totalAreaSquareInches: 2.036),
        ConduitSize(id: "2", tradeSize: "2", totalAreaSquareInches: 3.356),
        ConduitSize(id: "2-1/2", tradeSize: "2-1/2", totalAreaSquareInches: 5.858),
        ConduitSize(id: "3", tradeSize: "3", totalAreaSquareInches: 8.846),
        ConduitSize(id: "3-1/2", tradeSize: "3-1/2", totalAreaSquareInches: 11.545),
        ConduitSize(id: "4", tradeSize: "4", totalAreaSquareInches: 14.753),
    ]

    /// Chapter 9 Table 1 fill limit for the number of conductors in the raceway.
    static func fillLimit(forConductorCount count: Int) -> Double {
        switch count {
        case 1: return 0.53
        case 2: return 0.31
        default: return count > 2 ? 0.40 : 0
        }
    }

    static func conductor(id: String) -> ConductorSize? {
        conductorSizes.first { $0.id == id }
    }

    static func conduit(id: String) -> ConduitSize? {
        emtSizes.first { $0.id == id }
    }

    static func conductorArea(rows: [FillRow]) -> (count: Int, area: Double) {
        var count = 0
        var area = 0.0
        for row in rows where row.quantity > 0 {
            guard let size = conductor(id: row.sizeID) else { continue }
            count += row.quantity
            area += Double(row.quantity) * size.areaSquareInches
        }
        return (count, area)
    }

    static func evaluate(rows: [FillRow], conduit: ConduitSize) -> FillResult? {
        let totals = conductorArea(rows: rows)
        guard totals.count > 0 else { return nil }
        let limit = fillLimit(forConductorCount: totals.count)
        let allowed = conduit.totalAreaSquareInches * limit
        let fillPercent = totals.area / conduit.totalAreaSquareInches * 100
        return FillResult(
            conductorCount: totals.count,
            conductorArea: totals.area,
            fillLimit: limit,
            conduit: conduit,
            fillPercent: fillPercent,
            allowedArea: allowed,
            passes: totals.area <= allowed + 1e-9
        )
    }

    /// Smallest EMT trade size whose Table 1 allowance covers the conductor area.
    static func smallestFittingConduit(rows: [FillRow]) -> ConduitSize? {
        emtSizes.first { conduit in
            evaluate(rows: rows, conduit: conduit)?.passes == true
        }
    }

    /// Chapter 9 Note 7: a decimal of 0.8 or larger rounds up to the next whole conductor.
    static func roundedConductorCount(_ raw: Double) -> Int {
        let whole = Int(raw)
        let fraction = raw - Double(whole)
        if fraction >= 0.8 - 1e-9 {
            return whole + 1
        }
        return max(whole, 0)
    }

    /// Maximum number of identical THHN conductors in one EMT size.
    /// The Table 1 percentage depends on the resulting count, and Note 7 rounding is applied.
    static func maximumSameSizeCount(conduit: ConduitSize, conductor: ConductorSize) -> Int {
        let rawOverTwo = conduit.totalAreaSquareInches * 0.40 / conductor.areaSquareInches
        let overTwo = roundedConductorCount(rawOverTwo)
        if overTwo > 2 {
            return overTwo
        }

        let rawTwo = conduit.totalAreaSquareInches * 0.31 / conductor.areaSquareInches
        if roundedConductorCount(rawTwo) >= 2 {
            return 2
        }

        let rawOne = conduit.totalAreaSquareInches * 0.53 / conductor.areaSquareInches
        return roundedConductorCount(rawOne) >= 1 ? 1 : 0
    }

    /// Mixed-wire example used by the simulator screenshot.
    static let screenshotExample: [FillRow] = [
        FillRow(id: UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAAA1")!, sizeID: "12", quantity: 6),
        FillRow(id: UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAAA2")!, sizeID: "10", quantity: 3),
        FillRow(id: UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAAA3")!, sizeID: "8", quantity: 2),
    ]
}
