import Foundation
import Testing
@testable import VESS

@Suite("Energy chart meal icons")
struct EnergyChartIconsTests {
    @Test("Icons far apart stay apart, in x order")
    func apart() {
        let groups = EnergyChartIcons.groups([200, 10, 120], minDistance: 24)
        #expect(groups.map(\.indices) == [[1], [2], [0]])
        #expect(groups.map(\.x) == [10, 120, 200])
    }

    @Test("Icons that would overlap become one, centred between them")
    func merged() {
        let groups = EnergyChartIcons.groups([100, 110, 300], minDistance: 24)
        #expect(groups.map(\.indices) == [[0, 1], [2]])
        #expect(groups.first?.x == 105)
    }

    @Test("Exactly one slot apart is not an overlap")
    func boundary() {
        #expect(EnergyChartIcons.groups([0, 24], minDistance: 24).count == 2)
    }
}
