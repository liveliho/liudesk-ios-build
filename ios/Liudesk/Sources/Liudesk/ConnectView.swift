import Combine
import SwiftUI

struct ConnectView: View {
    @ObservedObject var signaling: SignalingClient
    @ObservedObject var devices: DeviceStore
    @State private var targetId = ""
    @State private var password = ""
    @State private var showSession = false
    @State private var connecting = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("远程控制设备")
                .font(.system(size: 28, weight: .semibold))
            TextField("000 000 000", text: $targetId)
                .keyboardType(.numberPad)
                .padding()
                .dawnGlass(cornerRadius: 18)
                .onChange(of: targetId) { _, value in
                    let formatted = formatDeviceIdInput(value)
                    if formatted != value { targetId = formatted }
                }
            SecureField("6 位临时密码或自定义密码", text: $password)
                .padding()
                .dawnGlass(cornerRadius: 18)
            Button("立即连接") {
                let clean = targetId.filter(\.isNumber)
                devices.remember(clean)
                signaling.connect(role: "controller")
                signaling.connectTo(targetId: clean, password: password)
                connecting.toggle()
                showSession = true
            }
            .disabled(targetId.filter(\.isNumber).count != 9 || password.isEmpty)
            .buttonStyle(DawnPressStyle())
            .sensoryFeedback(.impact(flexibility: .soft), trigger: connecting)

            if !signaling.lastError.isEmpty {
                Text(signaling.lastError).foregroundStyle(.red)
            }

            if !devices.recent.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(devices.recent.prefix(3)) { device in
                            Button(device.label) { targetId = formatDeviceId(device.id) }
                                .buttonStyle(DawnPressStyle())
                        }
                    }
                }
            }
            Spacer()
        }
        .padding(20)
        .padding(.bottom, 110)
        .onReceive(NotificationCenter.default.publisher(for: .liudeskPrefill)) { note in
            if let id = note.object as? String { targetId = formatDeviceId(id) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .liudeskQuickConnect)) { note in
            guard let payload = note.object as? [String: String] else { return }
            if let id = payload["connect"] { targetId = formatDeviceId(id) }
            if let pwd = payload["pwd"] { password = pwd }
        }
        .fullScreenCover(isPresented: $showSession) {
            RemoteSessionView(title: targetId, onClose: {
                showSession = false
                signaling.connect(role: "host")
            })
        }
    }
}
