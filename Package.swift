// swift-tools-version:5.9
// 게임 엔진만 묶은 패키지 — Mac 없이(리눅스/CI) `swift test`로 규칙과 패턴을 검증한다.
// 앱 타깃은 BombDodge.xcodeproj가 같은 소스를 직접 컴파일한다.
import PackageDescription

let package = Package(
    name: "BombDodgeCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "BombDodgeCore", targets: ["BombDodgeCore"]),
    ],
    targets: [
        .target(
            name: "BombDodgeCore",
            path: "BombDodge",
            exclude: ["App", "Views", "Monetization", "Assets.xcassets", "Info.plist", "PrivacyInfo.xcprivacy",
                      "InfoPlist.xcstrings", "Localizable.xcstrings"],
            sources: ["Engine"]
        ),
        .testTarget(
            name: "BombDodgeCoreTests",
            dependencies: ["BombDodgeCore"],
            path: "Tests/BombDodgeCoreTests"
        ),
    ]
)
