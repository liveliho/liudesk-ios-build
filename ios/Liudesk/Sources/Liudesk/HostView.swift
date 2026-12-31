import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit

struct HostView: View {
    @ObservedObject var signaling: SignalingClient
    @State private var reveal = false
    @State private var copied = false
    @State private var customOpen = false
    @State private var customPassword = ""
    @State private var showLoopback = false
    @State private var showQR = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 12) {
                    Image(systemName: "rectangle.on.rectangle.angled")
                        .font(.title2)
                        .foregroundStyle(DawnPalette.accent)
                        .padding(10)
                        .dawnGlass(cornerRadius: 16)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Liudesk")
                            .font(.system(size: 32, weight: .semibold))
                            .foregroundStyle(DawnPalette.ink)
                        Text("破晓蓝远程 · 允许控制本机")
                            .foregroundStyle(.secondary)
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("本机识别码").font(.caption).foregroundStyle(.secondary)
                    Text(signaling.displayId)
                        .font(.system(size: 36, weight: .semibold, design: .rounded))
                        .tracking(3)
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("临时密码").font(.caption).foregroundStyle(.secondary)
                            Text(reveal ? signaling.password : "••••••")
                                .font(.system(size: 28, weight: .semibold, design: .rounded))
                                .tracking(6)
                        }
                        Spacer()
                        Button {
                            reveal.toggle()
                        } label: {
                            Image(systemName: reveal ? "eye.slash" : "eye")
                        }
                    }
                    HStack {
                        Button("复制识别码+密码") {
                            UIPasteboard.general.string = "识别码 \(signaling.displayId)\n密码 \(signaling.password)"
                            copied.toggle()
                        }
                        Button("刷新密码") { signaling.refreshPassword() }
                    }
                    .buttonStyle(DawnPressStyle())
                    HStack {
                        Button("扫码快连") { showQR = true }
                        Button("本机回环体验") { showLoopback = true }
                        Button(customOpen ? "收起自定义密码" : "设置自定义密码") {
                            withAnimation(DawnSprings.glassAnimation) { customOpen.toggle() }
                        }
                    }
                    .buttonStyle(DawnPressStyle())
                    if customOpen {
                        HStack {
                            SecureField("自定义密码（可选）", text: $customPassword)
                                .padding(12)
                                .background(Color.white.opacity(0.55), in: RoundedRectangle(cornerRadius: 14))
                            Button("保存") { signaling.setPassword(customPassword) }
                                .buttonStyle(DawnPressStyle())
                        }
                    }
                }
                .padding(22)
                .dawnGlass()
                .sensoryFeedback(.impact(flexibility: .soft), trigger: copied)
                .sensoryFeedback(.impact(flexibility: .soft), trigger: reveal)

                if !signaling.lastError.isEmpty {
                    Text(signaling.lastError)
                        .foregroundStyle(.red)
                        .padding(16)
                        .dawnGlass(cornerRadius: 18)
                }

                if !signaling.incomingFrom.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("远程连接请求").font(.headline)
                        Text("设备 \(signaling.incomingFrom) 请求控制本机")
                            .foregroundStyle(.secondary)
                        HStack {
                            Button("允许") { signaling.accept() }
                            Button("拒绝") { signaling.reject() }
                        }
                        .buttonStyle(DawnPressStyle())
                    }
                    .padding(22)
                    .dawnGlass()
                }
            }
            .padding(20)
            .padding(.bottom, 110)
        }
        .fullScreenCover(isPresented: $showLoopback) {
            RemoteSessionView(title: "本机回环", onClose: { showLoopback = false })
        }
        .fullScreenCover(isPresented: Binding(
            get: { signaling.role == "host" && !signaling.sessionId.isEmpty && signaling.incomingFrom.isEmpty },
            set: { presented in
                if !presented { signaling.hangup() }
            }
        )) {
            RemoteSessionView(title: "远程会话", onClose: { signaling.hangup() })
        }
        .sheet(isPresented: $showQR) {
            VStack(spacing: 16) {
                Text("扫码快连").font(.title2.weight(.semibold))
                Text("扫码后会自动填入连接页，对方确认后才会开始共享。")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                if let image = qrImage(connectLink()) {
                    Image(uiImage: image)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 220, height: 220)
                        .padding(12)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 20))
                }
                Button("复制链接") {
                    UIPasteboard.general.string = connectLink()
                    copied.toggle()
                }
                .buttonStyle(DawnPressStyle())
            }
            .padding(24)
            .presentationDetents([.medium])
        }
    }

    private func connectLink() -> String {
        var components = URLComponents(url: signaling.serverURL, resolvingAgainstBaseURL: false)
        let id = signaling.deviceId.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? signaling.deviceId
        let pwd = signaling.password.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? signaling.password
        components?.fragment = "connect=\(id)&pwd=\(pwd)"
        return components?.url?.absoluteString ?? signaling.serverURL.absoluteString
    }

    private func qrImage(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)) else { return nil }
        let context = CIContext()
        guard let cgImage = context.createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

struct DawnPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(DawnPalette.accent.opacity(configuration.isPressed ? 0.18 : 0.12), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(DawnSprings.pressAnimation, value: configuration.isPressed)
    }
}
