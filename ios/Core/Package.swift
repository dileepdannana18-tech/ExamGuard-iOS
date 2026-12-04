// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "ExamCore", platforms: [.iOS(.v16), .macOS(.v13)], products: [.library(name: "ExamCore", targets: ["ExamCore"])], targets: [.target(name: "ExamCore"), .testTarget(name: "ExamCoreTests", dependencies: ["ExamCore"])])
