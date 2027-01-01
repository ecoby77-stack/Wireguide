import XCTest
@testable import WireGuide

final class AmpLookupTests: XCTestCase {
    func testSmallConductorLimitsOverrideTheSeventyFiveDegreeColumn() {
        XCTAssertEqual(sizedWire(15), "14")
        XCTAssertEqual(sizedWire(16), "12")
        XCTAssertEqual(sizedWire(20), "12")
        XCTAssertEqual(sizedWire(21), "10")
        XCTAssertEqual(sizedWire(30), "10")
        XCTAssertEqual(sizedWire(31), "8")
        XCTAssertEqual(AmpLookupData.usableAmpacity75C(WireData.copperTHHN[0]), 15)
        XCTAssertEqual(AmpLookupData.usableAmpacity75C(WireData.copperTHHN[1]), 20)
        XCTAssertEqual(AmpLookupData.usableAmpacity75C(WireData.copperTHHN[2]), 30)
    }

    func testSeventyFiveDegreeColumnSizesLargerLoads() {
        XCTAssertEqual(sizedWire(40), "8")
        XCTAssertEqual(sizedWire(50), "8")
        XCTAssertEqual(sizedWire(60), "6")
        XCTAssertEqual(sizedWire(100), "3")
        XCTAssertEqual(sizedWire(125), "1")
        XCTAssertEqual(sizedWire(150), "1/0")
        XCTAssertEqual(sizedWire(200), "3/0")
        XCTAssertEqual(sizedWire(230), "4/0")
    }

    func testDwellingServiceUsesThe310_12CopperSizes() {
        XCTAssertEqual(sizedWire(100, dwelling: true), "4")
        XCTAssertEqual(sizedWire(125, dwelling: true), "2")
        XCTAssertEqual(sizedWire(150, dwelling: true), "1")
        XCTAssertEqual(sizedWire(200, dwelling: true), "2/0")
        XCTAssertEqual(sizedWire(110, dwelling: true), "4")
        XCTAssertEqual(sizedWire(175, dwelling: true), "1/0")
        // 120 A is not a Table 310.12 row. 83% is 99.6 A, so 3 AWG at 100 A is enough.
        XCTAssertEqual(sizedWire(120, dwelling: true), "3")
        // The toggle does not change a 50 A branch circuit.
        XCTAssertEqual(sizedWire(50, dwelling: true), "8")
        XCTAssertFalse(AmpLookupData.showsDwellingToggle(forAmps: 50))
        XCTAssertTrue(AmpLookupData.showsDwellingToggle(forAmps: 100))
        XCTAssertTrue(AmpLookupData.showsDwellingToggle(forAmps: 200))
    }

    func testEquipmentGroundFollowsTable250_122() {
        XCTAssertEqual(AmpLookupData.equipmentGround(forAmps: 15)?.id, "14")
        XCTAssertEqual(AmpLookupData.equipmentGround(forAmps: 20)?.id, "12")
        XCTAssertEqual(AmpLookupData.equipmentGround(forAmps: 30)?.id, "10")
        XCTAssertEqual(AmpLookupData.equipmentGround(forAmps: 60)?.id, "10")
        XCTAssertEqual(AmpLookupData.equipmentGround(forAmps: 70)?.id, "8")
        XCTAssertEqual(AmpLookupData.equipmentGround(forAmps: 100)?.id, "8")
        XCTAssertEqual(AmpLookupData.equipmentGround(forAmps: 125)?.id, "6")
        XCTAssertEqual(AmpLookupData.equipmentGround(forAmps: 200)?.id, "6")
        XCTAssertEqual(AmpLookupData.equipmentGround(forAmps: 230)?.id, "4")
        // Dwelling service still sizes the EGC from the overcurrent rating.
        XCTAssertEqual(lookup(200, dwelling: true)?.ground.id, "6")
    }

    func testFiftyAmpThreeWireFillPicksThreeQuarterEMT() {
        let result = lookup(50, config: .threeWireGround)
        XCTAssertEqual(result?.wire.id, "8")
        XCTAssertEqual(result?.ground.id, "10")
        XCTAssertEqual(result?.fill?.conductorSummary, "3 × 8 AWG + 1 × 10 AWG EGC")
        XCTAssertEqual(result?.fill?.smallest.conduit.id, "3/4")
        XCTAssertEqual(result?.fill?.smallest.conductorCount, 4)
        XCTAssertEqual(result?.fill?.smallest.fillLimit, 0.40)
        XCTAssertEqual(result?.fill?.smallest.conductorArea ?? 0, 0.1309, accuracy: 0.00001)
        XCTAssertEqual(result?.fill?.nextSize?.conduit.id, "1")
        XCTAssertEqual(result?.fill?.smallest.passes, true)
    }

    func testWiringConfigChangesTheConductorCount() {
        XCTAssertEqual(lookup(50, config: .twoWireGround)?.fill?.smallest.conductorCount, 3)
        XCTAssertEqual(lookup(50, config: .threePhaseThreeWireGround)?.fill?.conductorSummary, "3 × 8 AWG + 1 × 10 AWG EGC")
        XCTAssertEqual(lookup(50, config: .threePhaseFourWireGround)?.fill?.conductorSummary, "4 × 8 AWG + 1 × 10 AWG EGC")
        XCTAssertEqual(lookup(50, config: .threePhaseFourWireGround)?.fill?.smallest.conductorCount, 5)
    }

    func testSinglePhaseWattsConvertByDividingByVoltage() {
        let amps = AmpLookupData.loadAmps(watts: 4800, volts: 240, config: .threeWireGround)
        XCTAssertEqual(amps ?? 0, 20, accuracy: 0.0001)
        XCTAssertEqual(
            AmpLookupData.conversionSummary(watts: 4800, volts: 240, config: .twoWireGround, loadAmps: 20),
            "4,800 W ÷ 240 V = 20.0 A"
        )

        let waterHeater = AmpLookupData.loadAmps(watts: 4500, volts: 240, config: .twoWireGround)
        XCTAssertEqual(waterHeater ?? 0, 18.75, accuracy: 0.0001)
    }

    func testThreePhaseWattsDivideByVoltageTimesRootThree() {
        let amps = AmpLookupData.loadAmps(watts: 4800, volts: 208, config: .threePhaseFourWireGround)
        let expected = 4800 / (208 * 3.0.squareRoot())
        XCTAssertEqual(amps ?? 0, expected, accuracy: 0.0001)
        XCTAssertEqual(
            AmpLookupData.conversionSummary(watts: 4800, volts: 208, config: .threePhaseThreeWireGround, loadAmps: expected),
            "4,800 W ÷ (208 V × √3) = 13.3 A"
        )
    }

    func testContinuousLoadMultipliesSizingCurrentByOnePointTwoFive() {
        XCTAssertEqual(AmpLookupData.sizingAmps(loadAmps: 20, continuousLoad: false), 20)
        XCTAssertEqual(AmpLookupData.sizingAmps(loadAmps: 20, continuousLoad: true), 25, accuracy: 0.0001)

        // 20 A sizes to 12 AWG. At 125% the 25 A load needs 10 AWG.
        XCTAssertEqual(sizedWire(20), "12")
        if case .sized(let result) = AmpLookupData.lookup(
            amps: 20,
            config: .threeWireGround,
            dwellingService: false,
            continuousLoad: true
        ) {
            XCTAssertEqual(result.wire.id, "10")
            XCTAssertEqual(result.amps, 25, accuracy: 0.0001)
            XCTAssertEqual(result.ground.id, "10")
        } else {
            XCTFail("Continuous 20 A load should size")
        }
    }

    func testInvalidVoltageAndPhaseShowsAHint() {
        XCTAssertEqual(
            AmpLookupData.voltageHint(volts: 120, config: .threePhaseThreeWireGround),
            "120 V is not a normal three-phase system. Pick 208, 240, 277, or 480 V."
        )
        XCTAssertNil(AmpLookupData.loadAmps(watts: 4800, volts: 120, config: .threePhaseFourWireGround))
        XCTAssertNotNil(AmpLookupData.voltageHint(volts: 480, config: .twoWireGround))
        XCTAssertNil(AmpLookupData.voltageHint(volts: 240, config: .threeWireGround))
        XCTAssertNil(AmpLookupData.voltageHint(volts: 208, config: .threePhaseThreeWireGround))
        XCTAssertNotNil(AmpLookupData.loadAmps(watts: 4500, volts: 240, config: .twoWireGround))
    }

    func testOutOfRangeInputs() {
        XCTAssertEqual(AmpLookupData.lookup(amps: 0, config: .threeWireGround, dwellingService: false), .needsPositiveAmps)
        XCTAssertEqual(AmpLookupData.lookup(amps: -10, config: .threeWireGround, dwellingService: false), .needsPositiveAmps)
        XCTAssertEqual(AmpLookupData.lookup(amps: 230.1, config: .threeWireGround, dwellingService: false), .exceedsTable)
        XCTAssertEqual(AmpLookupData.lookup(amps: 400, config: .twoWireGround, dwellingService: true), .exceedsTable)
    }

    private func sizedWire(_ amps: Double, dwelling: Bool = false) -> String? {
        lookup(amps, dwelling: dwelling)?.wire.id
    }

    private func lookup(
        _ amps: Double,
        config: AmpLookupData.WiringConfig = .threeWireGround,
        dwelling: Bool = false
    ) -> AmpLookupData.LookupResult? {
        if case .sized(let result) = AmpLookupData.lookup(amps: amps, config: config, dwellingService: dwelling) {
            return result
        }
        return nil
    }
}
