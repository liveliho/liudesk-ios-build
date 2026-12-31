// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Liudesk",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "Liudesk", targets: ["Liudesk"]),
    ],
    targets: [
        .target(
            name: "Liudesk",
            path: "Sources/Liudesk"
        ),
    ]
)
