import SwiftUI
import UIKit

/// The selected server's name, with a menu to pick another. The queue, inventory, library and the other
/// per-server screens show the selected server; the farm shows every server.
/// Nothing shows with a single server.
struct ServerSwitcher: View {
    @EnvironmentObject private var servers: ServerList
    @State private var adding = false

    var body: some View {
        if servers.isMultiServer, let active = servers.active {
            Menu {
                Picker("Server", selection: Binding(get: { active.id }, set: { servers.setActive($0) })) {
                    ForEach(servers.servers) { Text($0.name).tag($0.id) }
                }
                Divider()
                Button { adding = true } label: { Label("Add a server", systemImage: "plus") }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "server.rack").foregroundStyle(Color.accentTeal)
                    Text(active.name).lineLimit(1)
                    Image(systemName: "chevron.up.chevron.down").font(.caption2).foregroundStyle(Color.textMuted)
                }
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(Color.bgCard, in: Capsule())
                .overlay(Capsule().stroke(Color.hairline, lineWidth: 0.75))
            }
            .foregroundStyle(.primary)
            .accessibilityLabel("Server, \(active.name)")
            .accessibilityHint("Choose which server's queue, inventory and other screens to show")
            .sheet(isPresented: $adding) { AddServerSheet() }
        }
    }
}

extension View {
    /// Keeps the selected server in view under screens that show one server, with the menu to switch.
    func serverSwitcherBar(_ visible: Bool = true) -> some View {
        modifier(ServerSwitcherBar(visible: visible))
    }
}

/// The bar sits over the bottom of a navigation stack. A SwiftUI safe-area inset outside a NavigationStack
/// doesn't reach the scroll views inside it (iOS 26 and later), so their last rows stayed under the bar.
/// The stack's navigation controller gets the room as extra safe area instead, which every screen pushed
/// onto it inherits.
private struct ServerSwitcherBar: ViewModifier {
    let visible: Bool
    @EnvironmentObject private var servers: ServerList
    @State private var barHeight: CGFloat = 0

    /// Space between the end of a list scrolled all the way down and the bar. Lists draw about 10 points
    /// past the end they report, so about 10 points show.
    private static let gap: CGFloat = 20

    func body(content: Content) -> some View {
        let shown = visible && servers.isMultiServer
        content
            .overlay(alignment: .bottom) {
                if shown {
                    ServerSwitcher()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(.bar)
                        .background(GeometryReader { geometry in
                            Color.clear
                                .onAppear { barHeight = geometry.size.height }
                                .onChange(of: geometry.size.height) { _, height in barHeight = height }
                        })
                }
            }
            .background(StackBottomRoom(room: shown && barHeight > 0 ? barHeight + Self.gap : 0))
    }
}

/// Adds `room` to the bottom safe area of the navigation stack it sits behind.
private struct StackBottomRoom: UIViewControllerRepresentable {
    let room: CGFloat

    func makeUIViewController(context: Context) -> Probe { Probe() }

    func updateUIViewController(_ probe: Probe, context: Context) {
        probe.room = room
        probe.apply()
        // A stack rebuilt in this update (a server switch) is attached a moment later.
        Task { @MainActor in probe.apply() }
    }

    final class Probe: UIViewController {
        var room: CGFloat = 0
        private weak var stack: UINavigationController?
        private var applied: CGFloat = 0

        override func loadView() {
            view = UIView()
            view.isUserInteractionEnabled = false
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            apply()
        }

        override func viewDidLayoutSubviews() {
            super.viewDidLayoutSubviews()
            apply()
        }

        func apply() {
            let found = ownStack()
            if found !== stack {
                stack?.additionalSafeAreaInsets.bottom -= applied
                stack = found
                applied = 0
            }
            guard let stack, applied != room else { return }
            // Only this bar's share changes; anything else in the stack's extra safe area stays.
            stack.additionalSafeAreaInsets.bottom += room - applied
            applied = room
        }

        /// The on-screen navigation controller this probe sits behind: of those under the same host, the one
        /// covering the probe most (the iPad sidebar's stack doesn't), the innermost on a tie. In the iPad's
        /// detail column the stack is the column's own navigation controller, above the probe instead.
        private func ownStack() -> UINavigationController? {
            guard let host = parent, let window = view.window else { return stack }
            let mine = view.convert(view.bounds, to: window)
            var best: (nav: UINavigationController, overlap: CGFloat, depth: Int)?
            func visit(_ controller: UIViewController, depth: Int) {
                for child in controller.children where child !== self {
                    if let nav = child as? UINavigationController, nav.view.window === window {
                        let overlap = nav.view.convert(nav.view.bounds, to: window).intersection(mine)
                        let area = overlap.isNull ? 0 : overlap.width * overlap.height
                        let better = best.map { area > $0.overlap || (area == $0.overlap && depth > $0.depth) } ?? true
                        if area > 0, better { best = (nav, area, depth) }
                    }
                    visit(child, depth: depth + 1)
                }
            }
            visit(host, depth: 0)
            return best?.nav ?? navigationController
        }
    }
}

extension MoreItem {
    /// Screens that show the selected server only. The camera wall shows every server, and LayerPal's own
    /// settings list them all.
    var followsSelectedServer: Bool { self != .camWall && self != .settings }
}
