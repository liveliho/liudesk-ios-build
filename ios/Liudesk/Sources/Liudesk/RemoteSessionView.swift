import SwiftUI

struct RemoteSessionView: View {
    var title: String
    var onClose: () -> Void
    @Namespace private var hudNS
    @State private var toolsOpen = false
    @State private var showTrackpad = false
    @State private var showKeyboard = false
    @State private var autoAdapt = true
    @State private var weakNetwork = false
    @State private var lastShortcut = ""
    @State private var pointer = CGPoint(x: 180, y: 280)
    @State private var quality = "高清"
    @State private var actionTick = false
    @State private var zoom: CGFloat = 1
    @State private var zoomBase: CGFloat = 1
    @State private var status = "28 ms · 1080p"

    var body: some View {
        ZStack(alignment: .top) {
            remoteCanvas
            hud
            if zoom > 1.02 {
                Button("还原缩放") {
                    withAnimation(DawnSprings.glassAnimation) {
                        zoom = 1
                        zoomBase = 1
                    }
                }
                .buttonStyle(DawnPressStyle())
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(20)
            }
            if showKeyboard {
                VStack(alignment: .leading, spacing: 8) {
                    shortcutRow
                    Text(lastShortcut.isEmpty ? "虚拟键盘" : lastShortcut)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(12)
                .dawnGlass(cornerRadius: 22)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .padding(16)
            }
            if showTrackpad {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(.clear)
                    .frame(width: 260, height: 170)
                    .dawnGlass()
                    .dawnGlassID("trackpad", in: hudNS)
                    .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                        withAnimation(DawnSprings.dragAnimation) { pointer = value.location }
                    })
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(20)
            }
        }
    }

    private var remoteCanvas: some View {
        LinearGradient(colors: [Color(red: 0.07, green: 0.12, blue: 0.2), Color.black], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
            .overlay {
                VStack(spacing: 12) {
                    Text("远程会话")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.white)
                    Text(title.isEmpty ? "本机回环" : title)
                        .foregroundStyle(.white.opacity(0.7))
                    Circle()
                        .fill(DawnPalette.accent)
                        .frame(width: 18, height: 18)
                        .position(pointer)
                }
                .scaleEffect(zoom)
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        withAnimation(DawnSprings.dragAnimation) { pointer = value.location }
                    }
                    .onEnded { value in
                        if hypot(value.translation.width, value.translation.height) < 8 {
                            actionTick.toggle()
                        }
                    }
            )
            .simultaneousGesture(
                MagnificationGesture()
                    .onChanged { value in zoom = min(3, max(1, zoomBase * value)) }
                    .onEnded { _ in zoomBase = zoom }
            )
            .simultaneousGesture(
                DragGesture(minimumDistance: 12)
                    .onEnded { value in
                        if abs(value.translation.height) > abs(value.translation.width) {
                            actionTick.toggle()
                        }
                    }
            )
    }

    private var hud: some View {
        DawnGlassContainer(spacing: 12) {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    chip(status)
                    if weakNetwork {
                        chip("弱网自适应")
                    }
                    Button("工具") {
                        withAnimation(DawnSprings.toolbarAnimation) { toolsOpen.toggle() }
                    }
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(toolsOpen ? DawnPalette.accent : Color.white.opacity(0.55), in: Capsule())
                    .foregroundStyle(toolsOpen ? .white : DawnPalette.ink)
                    Button("断开") {
                        actionTick.toggle()
                        onClose()
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(red: 0.89, green: 0.22, blue: 0.35), in: Capsule())
                }
                .padding(7)
                .dawnGlass(cornerRadius: 28)
                .dawnGlassID("hud-bar", in: hudNS)

                if toolsOpen {
                    VStack(spacing: 8) {
                        HStack {
                            ForEach(["流畅", "高清", "原画"], id: \.self) { item in
                                Button(item) { quality = item }
                                    .font(.caption.weight(.medium))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(quality == item ? DawnPalette.accent : Color.white.opacity(0.55), in: Capsule())
                                    .foregroundStyle(quality == item ? .white : DawnPalette.ink)
                            }
                            Button("自动适应") {
                                autoAdapt.toggle()
                                if !autoAdapt { weakNetwork = false }
                            }
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(autoAdapt ? DawnPalette.accent : Color.white.opacity(0.55), in: Capsule())
                            .foregroundStyle(autoAdapt ? .white : DawnPalette.ink)
                        }
                        HStack {
                            iconButton("触控板", "rectangle.and.hand.point.up.left") {
                                withAnimation(DawnSprings.glassAnimation) { showTrackpad.toggle() }
                            }
                            iconButton("键盘", "keyboard") {
                                withAnimation(DawnSprings.glassAnimation) { showKeyboard.toggle() }
                            }
                            iconButton("传文件", "doc") {}
                        }
                        HStack {
                            iconButton("剪贴板", "clipboard") {}
                            iconButton("全屏", "arrow.up.left.and.arrow.down.right") {}
                        }
                    }
                    .padding(10)
                    .dawnGlass(cornerRadius: 24)
                    .dawnGlassID("hud-drawer", in: hudNS)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
        }
        .padding(.top, 16)
        .sensoryFeedback(.impact(flexibility: .soft), trigger: toolsOpen)
        .sensoryFeedback(.impact(flexibility: .soft), trigger: actionTick)
    }

    private func chip(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.medium))
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color.white.opacity(0.55), in: Capsule())
    }

    private var shortcutRow: some View {
        let items = ["Esc", "Tab", "复制", "粘贴", "切窗口", "桌面", "Ctrl+Alt+Del"]
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(items, id: \.self) { item in
                    Button(item) {
                        lastShortcut = item
                        actionTick.toggle()
                    }
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color.white.opacity(0.55), in: Capsule())
                }
            }
        }
    }

    private func iconButton(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.caption.weight(.medium))
        }
    }
}
