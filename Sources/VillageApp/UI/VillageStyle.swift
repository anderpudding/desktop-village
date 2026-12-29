import AppKit
import CoreText
import ImageIO
import SwiftUI
import VillageCore
import VillageResources

// What the app's windows are made of: paper, wood and the village's colours. See docs/art-format.md.

// MARK: - Pictures

/// The pictures of the windows. Any of them may be missing: the windows work without.
@MainActor
final class UIArt {
    static let shared = UIArt(directory: ArtResources.rootURL)
    /// One picture pixel is this many points, so that it is whole on every display.
    nonisolated static let scale: CGFloat = 2
    /// Of the frames: 12 px corners that stay as they are, around 8 px that repeat.
    static let corner = 12, middle = 8

    private struct Key: Hashable { var name: String, width: Int, height: Int }

    private let directory: URL
    private var images: [String: CGImage?] = [:]
    private var composed: [Key: CGImage] = [:]

    init(directory: URL) { self.directory = directory }

    func image(_ name: String) -> CGImage? {
        if let known = images[name] { return known }
        let url = directory.appendingPathComponent(name).appendingPathExtension("png")
        let image = CGImageSourceCreateWithURL(url as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) }
        images[name] = .some(image)
        return image
    }

    /// A frame of `width` by `height` picture pixels. Nothing is stretched.
    func frame(_ name: String, width: Int, height: Int) -> CGImage? {
        let corner = Self.corner, middle = Self.middle, side = corner * 2 + middle
        guard width >= corner * 2, height >= corner * 2,
              let source = image(name), source.width == side, source.height == side else { return nil }
        func spans(_ length: Int) -> [(from: Int, to: Int, count: Int)] {
            [(0, 0, corner)]
                + stride(from: corner, to: length - corner, by: middle).map { (corner, $0, min(middle, length - corner - $0)) }
                + [(side - corner, length - corner, corner)]
        }
        return compose(Key(name: name, width: width, height: height)) { draw in
            for y in spans(height) {
                for x in spans(width) {
                    draw(source, CGRect(x: x.from, y: y.from, width: x.count, height: y.count), x.to, y.to)
                }
            }
        }
    }

    /// The picture over and over, from the top left.
    func tiled(_ name: String, width: Int, height: Int) -> CGImage? {
        guard width > 0, height > 0, let source = image(name) else { return nil }
        return compose(Key(name: name, width: width, height: height)) { draw in
            for y in stride(from: 0, to: height, by: source.height) {
                for x in stride(from: 0, to: width, by: source.width) {
                    draw(source, CGRect(x: 0, y: 0, width: min(source.width, width - x), height: min(source.height, height - y)), x, y)
                }
            }
        }
    }

    /// `paint` gets a function that copies a part of a picture to a place, both from the top left.
    private func compose(_ key: Key, _ paint: ((CGImage, CGRect, Int, Int) -> Void) -> Void) -> CGImage? {
        if let known = composed[key] { return known }
        guard let context = CGContext(data: nil, width: key.width, height: key.height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.interpolationQuality = .none
        paint { source, part, x, y in
            guard let piece = source.cropping(to: part) else { return }
            context.draw(piece, in: CGRect(x: CGFloat(x), y: CGFloat(key.height - y) - part.height, width: part.width, height: part.height))
        }
        guard let image = context.makeImage() else { return nil }
        if composed.count >= 24 { composed.removeAll() }   // a window that is being resized asks for many
        composed[key] = image
        return image
    }
}

extension CGImage {
    /// Every pixel as a block of `factor` by `factor`.
    func magnified(by factor: Int) -> CGImage? {
        guard let context = CGContext(data: nil, width: width * factor, height: height * factor, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.interpolationQuality = .none
        context.draw(self, in: CGRect(x: 0, y: 0, width: width * factor, height: height * factor))
        return context.makeImage()
    }
}

/// Pixel art at a whole number of points per pixel. Decoration: it says nothing to VoiceOver.
/// Magnified here, since `interpolation(.none)` leaves pictures that come straight from a PNG blurred.
struct PixelImage: View {
    /// For Retina displays. On others four equal pixels become one.
    private static let density: CGFloat = 2
    let image: CGImage
    let scale: CGFloat

    init(_ image: CGImage, scale: CGFloat = UIArt.scale) {
        self.image = image
        self.scale = scale
    }

    var body: some View {
        if let large = image.magnified(by: Int(scale * Self.density)) {
            Image(decorative: large, scale: Self.density).interpolation(.none)
        }
    }
}

/// A picture of the windows by its name, or nothing.
struct UIPicture: View {
    let name: String

    var body: some View {
        if let image = UIArt.shared.image(name) { PixelImage(image) }
    }
}

// MARK: - Colours and letters

struct VillagePalette: Equatable {
    let dark: Bool
    /// The user has asked macOS for more contrast.
    var contrast = false

    var paper: Color { dark ? Self.color(0x302c28) : Self.color(0xece5d6) }
    var ink: Color { dark ? Self.color(0xf0e5cc) : Self.color(0x322d28) }
    /// For what matters less. Still easy to read.
    var muted: Color { contrast ? ink : dark ? Self.color(0xcbbb9c) : Self.color(0x665747) }
    var accent: Color { dark ? Self.color(0xf2c14e) : Self.color(0x744124) }
    var line: Color { contrast ? muted : dark ? Self.color(0x6e5945) : Self.color(0xb8a17c) }
    var cover: Color { dark ? Self.color(0x563a35) : Self.color(0x8f4e3d) }

    /// The name of a picture that exists for light and dark.
    func art(_ name: String) -> String { "ui/\(name)-\(dark ? "dark" : "light")" }

    private static func color(_ rgb: UInt32) -> Color {
        Color(.sRGB, red: Double(rgb >> 16 & 0xff) / 255, green: Double(rgb >> 8 & 0xff) / 255, blue: Double(rgb & 0xff) / 255)
    }
}

extension EnvironmentValues {
    var village: VillagePalette { VillagePalette(dark: colorScheme == .dark, contrast: colorSchemeContrast == .increased) }
}

/// Neo둥근모, for titles only. Its letters are drawn on 16 pixels, so other sizes would blur them.
enum VillageFont {
    static let title = font(pixel: 2) ?? .system(size: 22, weight: .semibold)
    static let heading = font(pixel: 1) ?? .system(size: 14, weight: .semibold)

    static func font(pixel: CGFloat, in fonts: URL = ArtResources.fontsURL) -> Font? {
        let url = fonts.appendingPathComponent("NeoDunggeunmo/neodgm.ttf")
        guard let descriptor = (CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor])?.first else { return nil }
        return Font(CTFontCreateWithFontDescriptor(descriptor, 16 * pixel, nil))
    }
}

extension View {
    func villageTitle() -> some View {
        font(VillageFont.title).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
    }

    func villageHeading() -> some View {
        font(VillageFont.heading).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
    }

    /// Puts the view on paper, wood or a book cover. The view keeps clear of the edges itself.
    func villageFrame(_ name: String) -> some View { background { VillageFrame(name: name) } }

    /// The same for a whole window, whose own colour must not show at the frame's cut corners.
    func villageWindow(_ name: String) -> some View { background { VillageFrame(name: name, fillsCorners: true) } }
}

// MARK: - Materials

struct VillageFrame: View {
    @Environment(\.village) private var village
    let name: String
    var fillsCorners = false

    var body: some View {
        GeometryReader { area in
            let width = Int((area.size.width / UIArt.scale).rounded(.up)), height = Int((area.size.height / UIArt.scale).rounded(.up))
            if let image = UIArt.shared.frame(village.art(name), width: width, height: height) {
                PixelImage(image)
            } else {
                Rectangle().fill(name == "page" ? village.paper : village.cover).border(village.line, width: 2)
            }
        }
        .background(fillsCorners ? village.line : .clear)
        .clipped()
        .accessibilityHidden(true)
    }
}

struct VillageTile: View {
    @Environment(\.village) private var village
    let name: String

    var body: some View {
        GeometryReader { area in
            if let image = UIArt.shared.tiled(village.art(name), width: Int((area.size.width / UIArt.scale).rounded(.up)),
                                              height: Int((area.size.height / UIArt.scale).rounded(.up))) {
                PixelImage(image)
            } else {
                village.line
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

struct VillageRule: View {
    @Environment(\.village) private var village
    var height: CGFloat = 1

    var body: some View { village.line.frame(height: height).accessibilityHidden(true) }
}

/// As big as its content, rounded up to whole picture pixels, so that a frame around it is never cut.
struct WholePixels: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews.first?.sizeThatFits(proposal) ?? .zero
        func whole(_ length: CGFloat) -> CGFloat { (length / UIArt.scale).rounded(.up) * UIArt.scale }
        return CGSize(width: whole(size.width), height: whole(size.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
