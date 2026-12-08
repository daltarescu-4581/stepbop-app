// swift-tools-version: 5.9
import PackageDescription

// StepbopCore holds everything that isn't a view: copy, Today rules, name-song
// eligibility, the audio picker, config, and (from M5) the Supabase and song API
// clients and purchase state. The app target holds the views.
let package = Package(
    name: "StepbopCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "StepbopCore", targets: ["StepbopCore"]),
    ],
    dependencies: [
        .package(url: "https://github.com/supabase/supabase-swift.git", from: "2.55.0"),
    ],
    targets: [
        .target(
            name: "StepbopCore",
            dependencies: [
                .product(name: "Supabase", package: "supabase-swift"),
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "StepbopCoreTests",
            dependencies: ["StepbopCore"]
        ),
    ]
)
