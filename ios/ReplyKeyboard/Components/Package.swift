// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ReplyKeyboardUI",
    platforms: [.iOS(.v15)],
    products: [.library(name: "ReplyKeyboardUI", targets: ["ReplyKeyboardUI"])],
    targets: [
        .target(name: "ReplyKeyboardUI", resources: [.process("Resources")]),
        .target(name: "KeyboardExamples", dependencies: ["ReplyKeyboardUI"], resources: [.process("Resources")]),
        .testTarget(name: "ReplyKeyboardUITests", dependencies: ["ReplyKeyboardUI", "KeyboardExamples"])
    ]
)
