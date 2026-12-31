import Combine
import Foundation

enum LiudeskServer {
    static let guangzhou = URL(string: "http://106.55.59.124/liudesk")!
    static let storageKey = "liudesk.server"

    static func normalized(_ url: URL) -> URL {
        guard url.host == "106.55.59.124" else { return url }
        let path = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if url.port == 8787 || url.port == 18787 || path.isEmpty {
            return guangzhou
        }
        return url
    }

    static func savedURL() -> URL {
        if let raw = UserDefaults.standard.string(forKey: storageKey),
           let url = URL(string: raw),
           let scheme = url.scheme,
           ["http", "https"].contains(scheme),
           url.host != nil {
            return normalized(url)
        }
        return guangzhou
    }

    static func persist(_ url: URL) {
        UserDefaults.standard.set(normalized(url).absoluteString, forKey: storageKey)
    }

    static func endpoint(_ base: URL, suffix: String) -> URL? {
        guard var components = URLComponents(url: base, resolvingAgainstBaseURL: false) else { return nil }
        var path = components.path
        while path.hasSuffix("/") { path.removeLast() }
        let add = suffix.hasPrefix("/") ? suffix : "/\(suffix)"
        if path.hasSuffix(add) {
            components.path = path
        } else {
            components.path = path + add
        }
        if components.path.isEmpty { components.path = add }
        return components.url
    }
}

@MainActor
final class SignalingClient: ObservableObject {
    @Published var deviceId = ""
    @Published var displayId = "——— ——— ———"
    @Published var password = "——————"
    @Published var connected = false
    @Published var lastError = ""
    @Published var incomingFrom = ""
    @Published var sessionId = ""
    @Published private(set) var role = "host"

    private var task: URLSessionWebSocketTask?
    private var heartbeat: Timer?
    private var retry: Timer?
    private var attempts = 0
    private var resumeToken = ""
    private var pendingTarget = ""
    private var pendingPassword = ""
    private var generation = 0
    var serverURL: URL

    init(serverURL: URL = LiudeskServer.savedURL()) {
        self.serverURL = serverURL
        deviceId = UserDefaults.standard.string(forKey: "liudesk.deviceId") ?? ""
        resumeToken = UserDefaults.standard.string(forKey: "liudesk.resumeToken") ?? ""
        if deviceId.count == 9 { displayId = formatDeviceId(deviceId) }
    }

    func ensureHost() {
        if role == "controller", connected || !sessionId.isEmpty { return }
        if role == "host", connected { return }
        connect(role: "host")
    }

    func connect(role: String) {
        self.role = role
        if role == "controller" {
            resumeToken = ""
            deviceId = ""
        } else if deviceId.isEmpty {
            deviceId = UserDefaults.standard.string(forKey: "liudesk.deviceId") ?? ""
            resumeToken = UserDefaults.standard.string(forKey: "liudesk.resumeToken") ?? ""
        }
        openSocket()
    }

    func refreshPassword() { send(["type": "refresh-password"]) }
    func setPassword(_ password: String) { send(["type": "set-password", "password": password]) }
    func accept() {
        guard !sessionId.isEmpty else { return }
        send(["type": "accept", "sessionId": sessionId])
        incomingFrom = ""
    }
    func reject() {
        guard !sessionId.isEmpty else { return }
        send(["type": "reject", "sessionId": sessionId])
        sessionId = ""
        incomingFrom = ""
    }
    func hangup() {
        if !sessionId.isEmpty { send(["type": "hangup", "sessionId": sessionId]) }
        sessionId = ""
        incomingFrom = ""
    }

    func connectTo(targetId: String, password: String) {
        pendingTarget = targetId
        pendingPassword = password
        if connected { flushConnect() }
    }

    func disconnect() {
        generation += 1
        heartbeat?.invalidate()
        heartbeat = nil
        retry?.invalidate()
        retry = nil
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        connected = false
    }

    private func openSocket() {
        disconnect()
        let ticket = generation
        guard let socketURL = LiudeskServer.endpoint(serverURL, suffix: "/ws"),
              var components = URLComponents(url: socketURL, resolvingAgainstBaseURL: false) else { return }
        components.scheme = serverURL.scheme == "https" ? "wss" : "ws"
        guard let url = components.url else { return }
        let task = URLSession.shared.webSocketTask(with: url)
        self.task = task
        task.resume()
        listen(ticket: ticket)
        task.sendPing { [weak self] error in
            Task { @MainActor in
                guard let self, ticket == self.generation else { return }
                if let error {
                    self.connected = false
                    self.lastError = error.localizedDescription
                    self.scheduleReconnect()
                    return
                }
                var payload: [String: String] = ["type": "register", "role": self.role]
                if self.role == "host", !self.deviceId.isEmpty, !self.resumeToken.isEmpty {
                    payload["deviceId"] = self.deviceId
                    payload["resumeToken"] = self.resumeToken
                }
                self.send(payload)
            }
        }
    }

    private func listen(ticket: Int) {
        task?.receive { [weak self] result in
            Task { @MainActor in
                guard let self, ticket == self.generation else { return }
                switch result {
                case .failure(let error):
                    self.connected = false
                    self.lastError = error.localizedDescription
                    self.scheduleReconnect()
                case .success(let message):
                    if case .string(let text) = message { self.handle(text) }
                    self.listen(ticket: ticket)
                }
            }
        }
    }

    private func handle(_ text: String) {
        guard let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = json["type"] as? String else { return }
        switch type {
        case "registered":
            let id = json["deviceId"] as? String ?? ""
            guard id.count == 9, id.allSatisfy(\.isNumber),
                  let password = json["password"] as? String,
                  let resumeToken = json["resumeToken"] as? String,
                  json["iceServers"] is [Any] else {
                lastError = "信令注册响应无效"
                return
            }
            deviceId = id
            displayId = json["displayId"] as? String ?? formatDeviceId(id)
            self.password = password
            self.resumeToken = resumeToken
            if role == "host" {
                UserDefaults.standard.set(id, forKey: "liudesk.deviceId")
                UserDefaults.standard.set(resumeToken, forKey: "liudesk.resumeToken")
            }
            connected = true
            attempts = 0
            lastError = ""
            startHeartbeat()
            flushConnect()
        case "password":
            password = json["password"] as? String ?? password
        case "incoming":
            sessionId = json["sessionId"] as? String ?? ""
            incomingFrom = json["fromId"] as? String ?? ""
        case "outgoing":
            sessionId = json["sessionId"] as? String ?? sessionId
        case "session":
            sessionId = json["sessionId"] as? String ?? sessionId
            incomingFrom = ""
        case "rejected", "hangup":
            sessionId = ""
            incomingFrom = ""
            lastError = json["reason"] as? String ?? lastError
        case "error":
            lastError = json["message"] as? String ?? "连接失败"
        case "heartbeat", "presence", "lookup-result", "signal":
            break
        default:
            break
        }
    }

    private func flushConnect() {
        guard !pendingTarget.isEmpty, !pendingPassword.isEmpty else { return }
        send(["type": "connect", "targetId": pendingTarget, "password": pendingPassword])
        pendingPassword = ""
    }

    private func startHeartbeat() {
        heartbeat?.invalidate()
        heartbeat = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.send(["type": "heartbeat"]) }
        }
    }

    private func scheduleReconnect() {
        guard role == "host" else { return }
        let delay = min(30.0, 0.8 * pow(2.0, Double(attempts)))
        attempts += 1
        retry?.invalidate()
        retry = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.openSocket() }
        }
    }

    private func send(_ payload: [String: String]) {
        guard let data = try? JSONSerialization.data(withJSONObject: payload),
              let text = String(data: data, encoding: .utf8) else { return }
        task?.send(.string(text)) { [weak self] error in
            guard let error else { return }
            Task { @MainActor in self?.lastError = error.localizedDescription }
        }
    }
}
