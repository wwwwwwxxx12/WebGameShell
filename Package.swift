// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "WebGameShell",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .executable(name: "WebGameShell", targets: ["WebGameShell"])
    ],
    targets: [
        .executableTarget(
            name: "WebGameShell",
            path: ".",
            exclude: [
                "xtool.yml",
                "Info.plist",
                "README.md",
                "AppIcon.png",
                ".gitignore",
                ".github"
            ],
            resources: [
                .copy("index.html")
            ]
        )
    ]
)
