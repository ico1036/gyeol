// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "MoruCode",
  platforms: [.macOS(.v15)],
  products: [.executable(name: "moru-code", targets: ["MoruCode"])],
  dependencies: [
    .package(url: "https://github.com/ml-explore/mlx-swift", exact: "0.33.1"),
    .package(url: "https://github.com/ml-explore/mlx-swift-lm", exact: "3.33.0"),
    .package(url: "https://github.com/huggingface/swift-transformers", exact: "1.4.1"),
  ],
  targets: [
    .executableTarget(
      name: "MoruCode",
      dependencies: [
        .product(name: "MLX", package: "mlx-swift"),
        .product(name: "MLXLLM", package: "mlx-swift-lm"),
        .product(name: "MLXLMCommon", package: "mlx-swift-lm"),
        .product(name: "Tokenizers", package: "swift-transformers"),
      ], linkerSettings: [.linkedLibrary("sqlite3")])
  ],
  swiftLanguageModes: [.v5])
