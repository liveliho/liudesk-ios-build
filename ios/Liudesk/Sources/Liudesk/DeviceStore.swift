import Combine
import Foundation

struct SavedDevice: Codable, Identifiable, Equatable {
    var id: String
    var alias: String
    var favorite: Bool
    var lastSeen: Date

    var label: String {
        alias.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? formatDeviceId(id) : alias
    }
}

func formatDeviceId(_ id: String) -> String {
    let digits = id.filter(\.isNumber)
    guard digits.count == 9 else { return id }
    return "\(digits.prefix(3)) \(digits.dropFirst(3).prefix(3)) \(digits.suffix(3))"
}

func formatDeviceIdInput(_ value: String) -> String {
    let digits = String(value.filter(\.isNumber).prefix(9))
    return stride(from: 0, to: digits.count, by: 3).map { start in
        let from = digits.index(digits.startIndex, offsetBy: start)
        let to = digits.index(from, offsetBy: min(3, digits.count - start))
        return String(digits[from..<to])
    }.joined(separator: " ")
}

@MainActor
final class DeviceStore: ObservableObject {
    @Published var devices: [SavedDevice] = []
    private let key = "liudesk.devices"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([SavedDevice].self, from: data) {
            devices = saved
        }
    }

    var recent: [SavedDevice] {
        devices.sorted { lhs, rhs in
            if lhs.favorite != rhs.favorite { return lhs.favorite && !rhs.favorite }
            return lhs.lastSeen > rhs.lastSeen
        }
    }

    func remember(_ id: String) {
        let clean = id.filter(\.isNumber)
        guard clean.count == 9 else { return }
        var next = devices.filter { $0.id != clean }
        let existing = devices.first { $0.id == clean }
        next.insert(
            SavedDevice(id: clean, alias: existing?.alias ?? "", favorite: existing?.favorite ?? false, lastSeen: Date()),
            at: 0
        )
        persist(Array(next.prefix(12)))
    }

    func update(_ id: String, alias: String? = nil, favorite: Bool? = nil) {
        persist(devices.map { device in
            guard device.id == id else { return device }
            var copy = device
            if let alias { copy.alias = alias }
            if let favorite { copy.favorite = favorite }
            return copy
        })
    }

    private func persist(_ next: [SavedDevice]) {
        devices = next
        if let data = try? JSONEncoder().encode(next) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
