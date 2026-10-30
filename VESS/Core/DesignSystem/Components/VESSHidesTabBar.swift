import SwiftUI
import UIKit

extension View {
    /// Pushed screens: no tab bar. The bar leaves with the push and comes
    /// back with the pop back to the tab's root (back button or swipe),
    /// starting with the transition, not after it; a swipe back that's
    /// cancelled halfway leaves it hidden.
    func vessHidesTabBar() -> some View {
        modifier(VESSHidesTabBar())
    }

    /// Tab roots' scroll views: the room under the content stays the
    /// height of the tab bar while a pushed screen hides it. Otherwise the
    /// bottom inset shrinks during the push, a list scrolled to its end is
    /// clamped up by the bar's height, and comes back 49 pt off after Back.
    func vessStableBottomInset() -> some View {
        modifier(VESSStableBottomInset())
    }
}

private struct VESSStableBottomInset: ViewModifier {
    /// The largest bottom safe area seen: the one with the tab bar.
    @State private var inset: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .contentMargins(.bottom, inset, for: .scrollContent)
            .contentMargins(.bottom, inset, for: .scrollIndicators)
            .ignoresSafeArea(.container, edges: .bottom)
            .background {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { inset = max(inset, proxy.safeAreaInsets.bottom) }
                        .onChange(of: proxy.safeAreaInsets.bottom) { _, new in inset = max(inset, new) }
                }
                .accessibilityHidden(true)
            }
    }
}

private struct VESSHidesTabBar: ViewModifier {
    func body(content: Content) -> some View {
        content
            // SwiftUI's own visibility, for the push. On its own it shows
            // the bar again only once the pop has finished (late, no
            // animation), so the follower shows it as the pop starts.
            .toolbar(.hidden, for: .tabBar)
            .background {
                TabBarFollower()
                    .frame(width: 0, height: 0)
                    .accessibilityHidden(true)
            }
    }
}

/// Hides the tab bar along with the push and shows it along with the pop,
/// following an interactive swipe and undoing a cancelled one.
private struct TabBarFollower: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController {
        /// The controller the navigation controller pushed for this screen.
        private var screen: UIViewController? {
            var candidate = parent
            while let controller = candidate {
                if controller.parent is UINavigationController { return controller }
                candidate = controller.parent
            }
            return nil
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            setTabBar(hidden: true)
        }

        /// Also after a swipe back that was cancelled: the screen stays,
        /// so the bar goes again.
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            #if DEBUG
            TabBarTrace.note("follower didAppear")
            #endif
            setTabBar(hidden: true)
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            // Only when this screen is popped back to the tab's root; not when
            // another screen is pushed over it.
            let navigation = screen?.navigationController ?? navigationController
            let destination = (screen ?? self).transitionCoordinator?.viewController(forKey: .to)
            #if DEBUG
            TabBarTrace.note("follower willDisappear screen=\(screen.map { String(describing: type(of: $0)) } ?? "nil") nav=\(navigation != nil) to=\(destination.map { String(describing: type(of: $0)) } ?? "nil") isRoot=\(destination != nil && destination === navigation?.viewControllers.first)")
            #endif
            guard let navigation, let destination, destination === navigation.viewControllers.first else { return }
            setTabBar(hidden: false)
        }

        private func setTabBar(hidden: Bool) {
            guard let tabs = (screen ?? self).tabBarController, tabs.isTabBarHidden != hidden else { return }
            guard let coordinator = (screen ?? self).transitionCoordinator else {
                tabs.setTabBarHidden(hidden, animated: true)
                return
            }
            coordinator.animate(alongsideTransition: { _ in
                tabs.setTabBarHidden(hidden, animated: false)
            }, completion: { context in
                #if DEBUG
                TabBarTrace.note("follower completion cancelled=\(context.isCancelled)")
                #endif
                if context.isCancelled { tabs.setTabBarHidden(!hidden, animated: true) }
            })
            coordinator.notifyWhenInteractionChanges { context in
                if context.isCancelled { tabs.setTabBarHidden(!hidden, animated: true) }
            }
        }
    }
}

#if DEBUG
import OSLog

/// `-tabBarTrace`: every frame, where the tab bar is on screen and how far
/// the navigation transition has got, logged when either changes.
@MainActor
final class TabBarTrace: NSObject {
    private static var shared: TabBarTrace?
    private var link: CADisplayLink?
    private var last = ""
    private let logger = Logger(subsystem: AppLog.subsystem, category: "TabBarTrace")
    private let start = CACurrentMediaTime()

    static func note(_ text: String) {
        shared?.logger.notice("\(String(format: "%.3f", CACurrentMediaTime() - (shared?.start ?? 0)), privacy: .public) \(text, privacy: .public)")
    }

    static func startIfAsked() {
        guard shared == nil, ProcessInfo.processInfo.arguments.contains("-tabBarTrace") else { return }
        let trace = TabBarTrace()
        shared = trace
        let link = CADisplayLink(target: trace, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        trace.link = link
    }

    private var dumped = false

    private static func tree(_ controller: UIViewController?, depth: Int = 0) -> String {
        guard let controller else { return "" }
        var text = String(repeating: "  ", count: depth) + String(describing: type(of: controller)) + "\n"
        for child in controller.children.prefix(6) { text += tree(child, depth: depth + 1) }
        return text
    }

    @objc private func tick() {
        guard let window = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first else { return }
        if !dumped {
            dumped = true
            logger.notice("tree:\n\(Self.tree(window.rootViewController), privacy: .public)")
        }
        guard let tabs = Self.find(UITabBarController.self, in: window.rootViewController) else { return }
        let bar = tabs.tabBar
        let layer = bar.layer.presentation() ?? bar.layer
        let frame = bar.superview?.convert(layer.frame, to: window) ?? layer.frame
        let navigation = (tabs.selectedViewController).flatMap { Self.find(UINavigationController.self, in: $0) }
        let coordinator = navigation?.transitionCoordinator
        let transition = coordinator.map { String(format: "T%@ %.2f%@", $0.isInteractive ? "i" : "", $0.percentComplete, $0.isCancelled ? " cancelled" : "") } ?? "-"
        let state = String(format: "bar y=%.0f a=%.2f hidden=%@ tabHidden=%@ stack=%d %@", frame.minY, layer.opacity, bar.isHidden ? "1" : "0",
                           tabs.isTabBarHidden ? "1" : "0", navigation?.viewControllers.count ?? -1, transition)
        guard state != last else { return }
        last = state
        logger.notice("\(String(format: "%.3f", CACurrentMediaTime() - self.start), privacy: .public) \(state, privacy: .public)")
    }

    private static func find<T: UIViewController>(_ type: T.Type, in root: UIViewController?) -> T? {
        guard let root else { return nil }
        if let match = root as? T { return match }
        for child in root.children {
            if let match = find(type, in: child) { return match }
        }
        return root.presentedViewController.flatMap { find(type, in: $0) }
    }
}
#endif
