import XCTest
@testable import OdinApp

final class ImpactFormatterTests: XCTestCase {
    func testNothingSaved() {
        XCTAssertEqual(ImpactFormatter.water(liters: 0), "0 mL")
    }

    func testTinyAmountsDoNotReadAsZero() {
        XCTAssertEqual(ImpactFormatter.water(liters: 0.0004), "<1 mL")
    }

    func testMillilitresAreMarkedApproximate() {
        XCTAssertEqual(ImpactFormatter.water(liters: 0.005), "\u{2248}5 mL")
        XCTAssertEqual(ImpactFormatter.water(liters: 0.45), "\u{2248}450 mL")
    }

    func testLitresAppearOnceThereIsAtLeastOne() {
        XCTAssertEqual(ImpactFormatter.water(liters: 1.2), "\u{2248}1.2 L")
    }

    func testTheFootnoteSaysItIsAnEstimate() {
        XCTAssertTrue(ImpactFormatter.waterFootnote.contains("estimate"))
    }
}
