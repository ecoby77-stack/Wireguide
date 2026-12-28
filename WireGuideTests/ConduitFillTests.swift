import XCTest
@testable import WireGuide

final class ConduitFillTests: XCTestCase {
    func testTableOneLimitsFollowConductorCount() {
        XCTAssertEqual(ConduitFillData.fillLimit(forConductorCount: 1), 0.53)
        XCTAssertEqual(ConduitFillData.fillLimit(forConductorCount: 2), 0.31)
        XCTAssertEqual(ConduitFillData.fillLimit(forConductorCount: 3), 0.40)
        XCTAssertEqual(ConduitFillData.fillLimit(forConductorCount: 12), 0.40)
    }

    func testNoteSevenRoundsAtEightTenths() {
        XCTAssertEqual(ConduitFillData.roundedConductorCount(21.79), 21)
        XCTAssertEqual(ConduitFillData.roundedConductorCount(21.80), 22)
        XCTAssertEqual(ConduitFillData.roundedConductorCount(9.14), 9)
    }

    func testSameSizeMaximumMatchesChapterNineRounding() {
        let half = ConduitFillData.conduit(id: "1/2")!
        let threeQuarter = ConduitFillData.conduit(id: "3/4")!
        let twelve = ConduitFillData.conductor(id: "12")!
        let fourteen = ConduitFillData.conductor(id: "14")!

        // 1/2 EMT, 12 AWG: 0.304 × 0.40 / 0.0133 = 9.14, which stays 9.
        XCTAssertEqual(ConduitFillData.maximumSameSizeCount(conduit: half, conductor: twelve), 9)
        // 3/4 EMT, 14 AWG: 0.533 × 0.40 / 0.0097 = 21.98, Note 7 rounds up to 22.
        XCTAssertEqual(ConduitFillData.maximumSameSizeCount(conduit: threeQuarter, conductor: fourteen), 22)
    }

    func testMixedFillPicksSmallestEMTAndRejectsTheNextSizeDown() {
        let rows = ConduitFillData.screenshotExample
        let totals = ConduitFillData.conductorArea(rows: rows)
        XCTAssertEqual(totals.count, 11)
        XCTAssertEqual(totals.area, 0.2163, accuracy: 0.00001)

        let smallest = ConduitFillData.smallestFittingConduit(rows: rows)
        XCTAssertEqual(smallest?.id, "1")

        let threeQuarter = ConduitFillData.evaluate(
            rows: rows,
            conduit: ConduitFillData.conduit(id: "3/4")!
        )
        XCTAssertEqual(threeQuarter?.passes, false)

        let oneInch = ConduitFillData.evaluate(
            rows: rows,
            conduit: ConduitFillData.conduit(id: "1")!
        )
        XCTAssertEqual(oneInch?.passes, true)
        XCTAssertEqual(oneInch?.fillLimit, 0.40)
    }

    func testTwoConductorsUseTheThirtyOnePercentLimit() {
        let rows = [
            ConduitFillData.FillRow(id: UUID(), sizeID: "4/0", quantity: 2)
        ]
        // Two 4/0 conductors: 0.6474 in². 31% of 1-1/2 EMT is 0.631, so 1-1/2 fails and 2 in passes.
        XCTAssertEqual(ConduitFillData.smallestFittingConduit(rows: rows)?.id, "2")
        let oneAndHalf = ConduitFillData.evaluate(
            rows: rows,
            conduit: ConduitFillData.conduit(id: "1-1/2")!
        )
        XCTAssertEqual(oneAndHalf?.fillLimit, 0.31)
        XCTAssertEqual(oneAndHalf?.passes, false)
    }
}
