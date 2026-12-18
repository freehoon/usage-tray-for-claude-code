import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers
import UsageCore

/// --snapshot (ADR-006): renders the card, flyout or main window to PNG without showing a window,
/// from fixture data and a fixed clock, so the verifier can compare against the reference image.
@MainActor
enum SnapshotRenderer {
    static func run(_ options: AppOptions) -> Int32 {
        guard let outPath = options.snapshotPath else {
            Log.warn("--snapshot requires an output path")
            return 2
        }

        let timeZone = options.timeZone ?? .current
        let now = options.now ?? Date()

        var limits: [UsageLimit] = []
        if let fixture = options.fixturePath {
            guard let data = FileManager.default.contents(atPath: fixture), let parsed = try? UsageParser.parse(data) else {
                Log.warn("Snapshot fixture unreadable: \((fixture as NSString).lastPathComponent)")
                return 3
            }
            limits = parsed
        }

        let status = options.simulate ?? .ok
        let state = UsageState(status: status, limits: limits, account: status == .notLoggedIn ? nil : SampleData.account,
                               dataFetchedAt: now.addingTimeInterval(-60), checkedAt: now,
                               retryAfter: status == .rateLimited ? 120 : nil)

        let viewModel = MainViewModel(autoStart: FakeAutoStart(true), settings: AppSettings(), saveSettings: { _ in },
                                      now: { now }, timeZone: timeZone)
        viewModel.apply(state)

        let view: AnyView
        switch options.snapshotTarget {
        case "flyout":
            view = AnyView(FlyoutView(viewModel: viewModel))
        case "main":
            view = AnyView(MainView(viewModel: viewModel))
        case "card":
            view = AnyView(UsageCardView(model: viewModel.card).frame(width: Theme.cardWidth).background(Theme.panel))
        default:
            Log.warn("Unknown --target: \(options.snapshotTarget)")
            return 2
        }

        guard let image = render(view.environment(\.colorScheme, .dark), scale: options.scale), write(image, to: outPath) else {
            Log.warn("Snapshot failed: \(options.snapshotTarget)")
            return 10
        }
        Log.info("Snapshot written: \(options.snapshotTarget) \(image.width)x\(image.height)")
        return 0
    }

    /// Draws into our own sRGB bitmap so the colours come out exactly as specified (#181818 …).
    private static func render(_ view: some View, scale: Double) -> CGImage? {
        let renderer = ImageRenderer(content: view)
        renderer.scale = scale
        var image: CGImage?
        renderer.render(rasterizationScale: scale) { size, draw in
            let width = Int((size.width * scale).rounded(.up))
            let height = Int((size.height * scale).rounded(.up))
            guard width > 0, height > 0,
                  let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                          space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return }
            context.scaleBy(x: scale, y: scale)
            draw(context)
            image = context.makeImage()
        }
        return image
    }

    private static func write(_ image: CGImage, to path: String) -> Bool {
        try? FileManager.default.createDirectory(atPath: (path as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
        let url = URL(fileURLWithPath: path) as CFURL
        guard let destination = CGImageDestinationCreateWithURL(url, UTType.png.identifier as CFString, 1, nil) else { return false }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination)
    }
}
