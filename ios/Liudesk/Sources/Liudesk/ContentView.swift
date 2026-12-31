import SwiftUI

struct ContentView: View {
    @StateObject private var signaling = SignalingClient()
    @StateObject private var devices = DeviceStore()
    @State private var tab = 0
    @Namespace private var glassNS

    private let tabs = [
        (0, "本机", "display"),
        (1, "连接", "arrow.left.arrow.right"),
        (2, "设备", "iphone"),
        (3, "网络", "wifi"),
    ]

    var body: some View {
        ZStack(alignment: .bottom) {
            DawnBackdrop()
            TabView(selection: $tab) {
                HostView(signaling: signaling).tag(0)
                ConnectView(signaling: signaling, devices: devices).tag(1)
                DevicesView(devices: devices, onConnect: { id in
                    tab = 1
                    NotificationCenter.default.post(name: .liudeskPrefill, object: id)
                }).tag(2)
                NetworkSettingsView(signaling: signaling).tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            DawnGlassContainer(spacing: 16) {
                HStack(spacing: 6) {
                    ForEach(tabs, id: \.0) { item in
                        tabButton(item.1, item.0, symbol: item.2)
                    }
                }
                .padding(8)
                .dawnGlass(cornerRadius: 32)
                .dawnGlassID("tabbar", in: glassNS)
            }
            .padding(.bottom, 18)
        }
        .onAppear { signaling.ensureHost() }
        .onOpenURL { url in
            let items: [URLQueryItem]
            if let fragment = url.fragment, !fragment.isEmpty {
                items = URLComponents(string: "https://liudesk.local/?\(fragment)")?.queryItems ?? []
            } else {
                items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            }
            let connect = items.first(where: { $0.name == "connect" })?.value ?? ""
            let pwd = items.first(where: { $0.name == "pwd" })?.value ?? ""
            guard connect.filter(\.isNumber).count == 9, !pwd.isEmpty else { return }
            tab = 1
            NotificationCenter.default.post(name: .liudeskQuickConnect, object: ["connect": connect, "pwd": pwd])
        }
    }

    private func tabButton(_ title: String, _ index: Int, symbol: String) -> some View {
        Button {
            withAnimation(DawnSprings.glassAnimation) { tab = index }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: symbol)
                Text(title).font(.system(size: 11, weight: tab == index ? .semibold : .regular))
            }
            .foregroundStyle(tab == index ? DawnPalette.ink : DawnPalette.ink.opacity(0.55))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background {
                if tab == index {
                    Capsule()
                        .fill(Color.white.opacity(0.78))
                        .overlay(Capsule().stroke(Color.white.opacity(0.85), lineWidth: 1))
                        .matchedGeometryEffect(id: "tab-indicator", in: glassNS)
                }
            }
        }
        .dawnGlassID("tab-\(index)", in: glassNS)
        .sensoryFeedback(.impact(flexibility: .soft), trigger: tab)
    }
}

extension Notification.Name {
    static let liudeskPrefill = Notification.Name("liudesk.prefill")
    static let liudeskQuickConnect = Notification.Name("liudesk.quickConnect")
}
