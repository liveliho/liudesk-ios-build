import SwiftUI
import UIKit

struct NetworkSettingsView: View {
    @ObservedObject var signaling: SignalingClient
    @State private var server = LiudeskServer.savedURL().absoluteString
    @State private var preferRelay = UserDefaults.standard.bool(forKey: "liudesk.relay")
    @State private var exportHost = "106.55.59.124"
    @State private var exportKey = ""
    @State private var exportText = ""
    @State private var copied = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("网络")
                    .font(.system(size: 28, weight: .semibold))
                VStack(alignment: .leading, spacing: 12) {
                    Text("广州主节点").font(.headline)
                    TextField("信令服务器", text: $server)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                        .padding()
                        .background(Color.white.opacity(0.55), in: RoundedRectangle(cornerRadius: 14))
                    Button("使用广州节点 106.55.59.124/liudesk") {
                        server = LiudeskServer.guangzhou.absoluteString
                    }
                    .buttonStyle(DawnPressStyle())
                    Toggle("优先 TURN 中继，不可用时尝试直连", isOn: $preferRelay)
                        .tint(DawnPalette.accent)
                        .sensoryFeedback(.impact(flexibility: .soft), trigger: preferRelay)
                    Button("保存并重连") {
                        guard let raw = URL(string: server), let scheme = raw.scheme, ["http", "https"].contains(scheme), raw.host != nil else { return }
                        let url = LiudeskServer.normalized(raw)
                        signaling.serverURL = url
                        LiudeskServer.persist(url)
                        server = url.absoluteString
                        UserDefaults.standard.set(preferRelay, forKey: "liudesk.relay")
                        signaling.connect(role: "host")
                    }
                    .buttonStyle(DawnPressStyle())
                }
                .padding(22)
                .dawnGlass()

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("广州节点").font(.headline)
                        Text("推荐 · 最低延迟")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(DawnPalette.accent.opacity(0.14), in: Capsule())
                            .foregroundStyle(DawnPalette.accent)
                    }
                    Text("信令节点探测 · 国内主节点")
                        .foregroundStyle(.secondary)
                    Text("优先 P2P 打洞，失败后回落到广州 TURN。未配置独立探测的海外节点不参与延迟排名。")
                        .foregroundStyle(.secondary)
                }
                .padding(22)
                .dawnGlass()

                VStack(alignment: .leading, spacing: 12) {
                    Text("广州服务器与 RustDesk 配置导出").font(.headline)
                    TextField("广州服务器域名或 IP", text: $exportHost)
                        .textInputAutocapitalization(.never)
                        .padding()
                        .background(Color.white.opacity(0.55), in: RoundedRectangle(cornerRadius: 14))
                    TextField("RustDesk 公钥（可选）", text: $exportKey)
                        .textInputAutocapitalization(.never)
                        .padding()
                        .background(Color.white.opacity(0.55), in: RoundedRectangle(cornerRadius: 14))
                    HStack {
                        Button("生成配置") { exportText = clientConfig() }
                        Button("复制配置") {
                            UIPasteboard.general.string = exportText
                            copied.toggle()
                        }
                        .disabled(exportText.isEmpty)
                    }
                    .buttonStyle(DawnPressStyle())
                    if !exportText.isEmpty {
                        Text(exportText)
                            .font(.system(.footnote, design: .monospaced))
                            .textSelection(.enabled)
                    }
                }
                .padding(22)
                .dawnGlass()
                .sensoryFeedback(.impact(flexibility: .soft), trigger: copied)
            }
            .padding(20)
            .padding(.bottom, 110)
        }
        .onAppear {
            server = signaling.serverURL.absoluteString
        }
    }

    private func clientConfig() -> String {
        let host = exportHost.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "https://", with: "")
            .replacingOccurrences(of: "http://", with: "")
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let parts = host.split(separator: "/", maxSplits: 1).map(String.init)
        let bare = parts.first ?? host
        let path = parts.count > 1 ? "/\(parts[1])" : ""
        let rustdesk = bare.split(separator: ":").first.map(String.init) ?? bare
        let ipv4 = rustdesk.split(separator: ".").count == 4 && rustdesk.split(separator: ".").allSatisfy { UInt8($0) != nil }
        let guangzhou = rustdesk == "106.55.59.124"
        let signalHost = guangzhou ? "106.55.59.124" : (bare.contains(":") || !path.isEmpty ? bare : "\(bare):8787")
        let signalPath = guangzhou ? (path.isEmpty ? "/liudesk" : path) : path
        let scheme = ipv4 || guangzhou ? "http" : "https"
        let key = exportKey.trimmingCharacters(in: .whitespacesAndNewlines)
        return """
        Liudesk
        信令服务器: \(scheme)://\(signalHost)\(signalPath)
        健康检查: \(scheme)://\(signalHost)\(signalPath)/api/health

        RustDesk
        ID 服务器: \(rustdesk)
        中继服务器: \(rustdesk)
        Key: \(key.isEmpty ? "（未填写）" : key)
        """
    }
}
