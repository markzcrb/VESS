import SwiftUI

#if DEBUG
/// `-pushDemo`: opens Add and pushes and pops Create a food, a recent food,
/// Drinks › all drinks and Custom amount on a timer, the same pushes a tap
/// makes, so the simulator can be recorded frame by frame without UI test
/// automation in the picture.
enum PushDemo {
    static var isOn: Bool { ProcessInfo.processInfo.arguments.contains("-pushDemo") }

    /// Each sequence runs once per launch, in a task of its own: a `.task`
    /// on a view that disappears during a push would be cancelled (and its
    /// sleeps would return at once).
    static var startedFood = false
    static var startedDrink = false

    static func wait(_ seconds: Double = 1.5) async {
        try? await Task.sleep(for: .seconds(seconds))
    }

    /// `-openDrinksDay`: opens Add on Drink and pushes Today's drinks, so
    /// the page can be sampled with no UI test attached.
    static var opensDrinksDay: Bool { ProcessInfo.processInfo.arguments.contains("-openDrinksDay") }
    static var openedDrinksDay = false
}

/// `-headerTrace`: every sheet header appends its title and its top edge
/// (global, in points) to `path` on every layout pass, from its first
/// frame through the push to its last, so a UI test can check the header
/// never moves.
struct VESSHeaderTrace: ViewModifier {
    static let path = "/tmp/vess-header-trace.txt"
    static var isOn: Bool { ProcessInfo.processInfo.arguments.contains("-headerTrace") }

    let title: LocalizedStringResource

    func body(content: Content) -> some View {
        if Self.isOn {
            content.onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { y in
                Self.append("\(String(localized: title))\t\(y)\n")
            }
        } else {
            content
        }
    }

    private static func append(_ line: String) {
        let url = URL(fileURLWithPath: path)
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            handle.write(Data(line.utf8))
            try? handle.close()
        } else {
            try? Data(line.utf8).write(to: url)
        }
    }
}
#endif
