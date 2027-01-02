#if !DV_RELEASE
import AppKit
import ImageIO
import UniformTypeIdentifiers
import VillageCore

/// Close-ups from the actual VillageView; the outings are waited for, not staged.
@MainActor enum RelicStudy {
    private static let plain = LandmarkAppearance(stage: 1, base: nil, accents: [])

    static func write(to path: String, size: CGSize, demo: DemoOptions) {
        let folder = URL(fileURLWithPath: path, isDirectory: true)
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        save(everyRelic(demo), folder.appendingPathComponent("all.png"))
        for (name, relic) in [("held", "monday_mug"), ("cart", "new_year_bell")] {
            let view = VillageView(logicalSize: FramePolicy.logicalSize(for: size), pixelScale: FramePolicy.pixelScale(for: size),
                                   art: demo.makeArt(), reduceAmbientMotion: { false }, residentSeed: 17)
            var village = demo.village ?? .demo(level: 8)
            village.placedRelics = [relic]
            view.show(village: village, groundInset: 4, sky: demo.sky ?? .day)
            var outings = 0, shows = 0, wasOut = false, wasShowing = false
            for _ in 0..<36_000 {
                let carrier = view.residentsInTown.first { $0.relic != nil }
                let isShowing = view.residentsInTown.contains { $0.encounter?.isSurprised == true }
                if carrier != nil, !wasOut { outings += 1 }
                if let carrier, carrier.isWalking, carrier.visit == nil, outings == 1 {
                    save(closeUp(view, at: carrier.x), folder.appendingPathComponent("\(name).png"))
                }
                if let carrier, isShowing, !wasShowing {
                    shows += 1
                    if shows == 1 {
                        save(closeUp(view, at: carrier.x), folder.appendingPathComponent("\(name)-showing.png"))
                        save(view.snapshot(), folder.appendingPathComponent("\(name)-village.png"))
                    }
                }
                wasOut = carrier != nil
                wasShowing = isShowing
                view.tick(dt: 0.1)
            }
            print("\(name): \(outings) outings and \(shows) showings in an hour")
        }
    }

    private static func everyRelic(_ demo: DemoOptions) -> CGImage {
        let art = demo.makeArt(), columns = 10, cell = (width: 34, height: 34)
        let g = PixelCanvas(width: columns * cell.width, height: 3 * cell.height)
        g.rect(0, 0, g.width, g.height, 0x9cc8e6)
        for (i, relic) in RelicCatalog.all.enumerated() {
            let picture = art.image(for: .relic(id: relic.id), landmark: plain)
            let pulled = RelicCargo.isPulled(picture), facing = i % 2 == 0 ? 1 : -1
            let image = pulled ? RelicCargo.cart(picture, on: art.relicCart, facing: facing) : picture
            let resident = art.residentImage(style: i, pose: pulled ? .pullPassing : .carryPassing)
            let left = i % columns * cell.width, bottom = (2 - i / columns) * cell.height + 2
            let centre = pulled ? cell.width / 2 + facing * 7 : cell.width / 2
            let at = RelicCargo.origin(image: image, pulled: pulled, residentX: Double(centre), facing: facing,
                                       residentWidth: resident.width, heldHeight: art.carriedFileHeight, sceneWidth: cell.width)
            g.draw(image, x: left + at.x, y: bottom + at.y)
            g.draw(resident, x: left + centre - resident.width / 2, y: bottom, mirrored: facing < 0)
        }
        return enlarge(g.image(), by: 4)
    }

    private static func closeUp(_ view: VillageView, at x: Double) -> CGImage {
        let image = view.snapshot(), scale = CGFloat(image.width) / FramePolicy.logicalSize(for: view.frame.size).width
        let width = min(image.width, Int(96 * scale)), height = min(image.height, Int(64 * scale))
        let left = max(0, min(Int(CGFloat(x - 48) * scale), image.width - width))
        let crop = image.cropping(to: CGRect(x: left, y: image.height - height, width: width, height: height))!
        return enlarge(crop, by: max(1, 768 / width))
    }

    private static func enlarge(_ image: CGImage, by factor: Int) -> CGImage {
        let ctx = CGContext(data: nil, width: image.width * factor, height: image.height * factor, bitsPerComponent: 8,
                            bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue)!
        ctx.interpolationQuality = .none
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: ctx.width, height: ctx.height))
        return ctx.makeImage()!
    }

    private static func save(_ image: CGImage, _ path: URL) {
        let file = CGImageDestinationCreateWithURL(path as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(file, image, nil)
        precondition(CGImageDestinationFinalize(file))
    }
}
#endif
