import Foundation
import Testing
@testable import VESS

/// The paywall and its comparison show `UMEVAPlusLimits`; they must equal
/// what the server's `entitlement` function grants.
@Suite("Plan limits")
struct PlanLimitsTests {
    @Test("The paywall's limits are the server's: UMEVA+ photo 30, Coach 30, AI Chef 10; Free 1 / 3 / 1")
    func matchServer() throws {
        #expect(UMEVAPlusLimits.plus == .init(coachQuestions: 30, photoEstimates: 30, chefRecipes: 10))
        #expect(UMEVAPlusLimits.free == .init(coachQuestions: 3, photoEstimates: 1, chefRecipes: 1))

        // Read from supabase/functions/entitlement/index.ts itself.
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let file = root.appending(path: "supabase/functions/entitlement/index.ts")
        // The repo is only reachable from the simulator; on the iPhone the constants above are checked.
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        let source = try String(contentsOf: file, encoding: .utf8)
        func tier(_ name: String) throws -> UMEVAPlusLimits.Tier {
            let line = try #require(source.split(separator: "\n").first { $0.trimmingCharacters(in: .whitespaces).hasPrefix("\(name): {") })
            func value(_ key: String) throws -> Int {
                let match = try #require(line.firstMatch(of: try Regex("\(key): (\\d+)")))
                return try #require(Int(match.output[1].substring ?? ""))
            }
            return .init(coachQuestions: try value("coach"), photoEstimates: try value("photo"), chefRecipes: try value("chef"))
        }
        #expect(try tier("plus") == UMEVAPlusLimits.plus)
        #expect(try tier("free") == UMEVAPlusLimits.free)
    }
}
