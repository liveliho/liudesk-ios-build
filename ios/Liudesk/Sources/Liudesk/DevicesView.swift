import SwiftUI

struct DevicesView: View {
    @ObservedObject var devices: DeviceStore
    var onConnect: (String) -> Void
    @State private var editing: String?
    @State private var draft = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("最近设备")
                    .font(.system(size: 28, weight: .semibold))
                VStack(alignment: .leading, spacing: 12) {
                    if devices.devices.isEmpty {
                        Text("还没有保存的设备。连接成功后会出现在这里。")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(devices.recent) { device in
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                if editing == device.id {
                                    TextField("设备别名", text: $draft)
                                        .onSubmit {
                                            devices.update(device.id, alias: draft)
                                            editing = nil
                                        }
                                } else {
                                    Button(device.label) {
                                        draft = device.alias
                                        editing = device.id
                                    }
                                }
                                Text(formatDeviceId(device.id))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(device.favorite ? "已收藏" : "收藏") {
                                devices.update(device.id, favorite: !device.favorite)
                            }
                            .buttonStyle(DawnPressStyle())
                            Button("连接") { onConnect(device.id) }
                                .buttonStyle(DawnPressStyle())
                        }
                    }
                }
                .padding(22)
                .dawnGlass()
            }
            .padding(20)
            .padding(.bottom, 110)
        }
        .sensoryFeedback(.impact(flexibility: .soft), trigger: devices.devices.count)
    }
}
