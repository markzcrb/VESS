import Testing
import UIKit
@testable import VESS

@Suite("Drink icons: real SF Symbols, never the same as a neighbour")
struct DrinkIconTests {
    /// Every list the drinks are shown in, in order.
    private var lists: [[DrinkPreset]] {
        DrinkCategory.allCases.map(\.presets) + DrinkFacts.moreSections.map(\.presets) + [DrinkFacts.sheetPresets]
    }

    @Test("Every drink's symbol exists")
    func symbolsExist() {
        for preset in DrinkPreset.allCases {
            #expect(UIImage(systemName: preset.symbol) != nil, "\(preset): \(preset.symbol)")
        }
    }

    @Test("No row has the icon of the row next to it")
    func neighboursDiffer() {
        for list in lists {
            for (above, below) in zip(list, list.dropFirst()) {
                #expect(above.symbol != below.symbol, "\(above) and \(below) both \(above.symbol)")
            }
        }
    }
}
