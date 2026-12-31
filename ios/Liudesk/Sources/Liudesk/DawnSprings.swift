import SwiftUI

/// Apple 官方弹簧参数：`Spring(duration:bounce:)` 自 iOS 17 起可用。
/// 交互拖动使用 `interactiveSpring`，在手势中断后保留速度。
enum DawnSprings {
    static let glass = Spring(duration: 0.46, bounce: 0.22)
    static let press = Spring(duration: 0.28, bounce: 0.18)
    static let toolbar = Spring(duration: 0.52, bounce: 0.16)
    static let sheet = Spring(duration: 0.42, bounce: 0.12)

    static var glassAnimation: Animation { .spring(duration: 0.46, bounce: 0.22) }
    static var pressAnimation: Animation { .spring(duration: 0.28, bounce: 0.18) }
    static var toolbarAnimation: Animation { .spring(duration: 0.52, bounce: 0.16) }
    static var dragAnimation: Animation { .interactiveSpring(duration: 0.18, extraBounce: 0.04, blendDuration: 0.22) }
}
