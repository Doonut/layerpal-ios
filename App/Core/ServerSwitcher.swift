import SwiftUI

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

private struct ServerSwitcherBar: ViewModifier {
    let visible: Bool
    @EnvironmentObject private var servers: ServerList

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            if visible, servers.isMultiServer {
                ServerSwitcher()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(.bar)
            }
        }
    }
}

extension MoreItem {
    /// Screens that show the selected server only. The camera wall shows every server, and LayerPal's own
    /// settings list them all.
    var followsSelectedServer: Bool { self != .camWall && self != .settings }
}
