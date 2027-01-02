import AppKit
import VillageCore

/// Everything that stands or walks in a scene, put together as one picture on any thread.
struct VillagePicture: @unchecked Sendable {   // a CGImage never changes
    /// In pixels.
    let width: Int
    let height: Int
    /// Pixels per logical pixel.
    fileprivate let scale: CGFloat
    /// Back to front, in logical pixels from the lower left corner.
    let sprites: [(image: CGImage, x: Int, y: Int)]

    func render() -> CGImage? {
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        else { return nil }
        ctx.interpolationQuality = .none
        ctx.setShouldAntialias(false)
        ctx.scaleBy(x: scale, y: scale)
        for s in sprites { ctx.draw(s.image, in: CGRect(x: s.x, y: s.y, width: s.image.width, height: s.image.height)) }
        return ctx.makeImage()
    }
}

/// Cached sky, cloud tiles, small tree poses and village layers, plus the residents.
final class VillageView: NSView, FrameDriven {
    /// Height of the visible strip of ground above the Dock (or the screen edge), in logical pixels.
    private static let groundStrip = 10
    private static let maxSparkles = 100   // six studies can end at once, with 14 each
    private static let starLife = 1.2
    /// Seconds between updates when nothing is falling.
    private static let calmStep = 0.06

    private let art: ArtProvider
    private var logicalSize: CGSize
    private var pixelScale: CGFloat

    private let scene = CALayer()
    private let backdrop = CALayer()
    private let actors = CALayer()

    private var shown: (village: Village?, inset: CGFloat, sky: SkyPhase)?
    private var baked: Backdrop.Content?
    private var ambience: AmbientScene?
    private var ambientActors: [Actor] = []
    private var ambientSprites: [SceneSprite] = []
    private var ambientClock = 0.0
    private var ambientPending = 0.0
    private var windowWarmth = ResidentWindowWarmth()
    /// Kept apart from the residents' light: the wallpaper must not show it.
    private var studyWarmth = ResidentWindowWarmth()
    private var studySigns = StudySigns()
    /// Ended studies whose burst is still to come: a hidden screen has no ticks.
    private var endedStudies: Set<Category> = []
    /// Seconds until the next sparkle.
    private var studyWaits: [Category: Double] = [:]
    private let reduceAmbientMotion: () -> Bool
    var hasAmbientMotion: Bool { ambience?.hasMotion ?? false }
    private var sim: TownSim?
    private var range: ClosedRange<Double> = 0...0
    private var doors: [Category: Double] = [:]
    /// Where `doors` are, as indices into the items on screen.
    private var doorItems: [Category: Int] = [:]
    private var entrancePlan: [VillageEntrances.Entry] = []
    private var openDoorImages: [Int:CGImage] = [:]
    /// Files come from the upper right of the screen; the town only knows its own stretch of ground, so a
    /// falling file leans out to the right the higher it is. Stays put while files are falling: the village
    /// often grows just then, and they must not jump.
    private var lean = 0.0
    private var clock = 0.0
    private var pending = 0.0
    private var rng = SystemRandomNumberGenerator()
    private let residentSeed: UInt64?

    init(logicalSize: CGSize, pixelScale: CGFloat, art: ArtProvider,
         reduceAmbientMotion: @escaping () -> Bool = { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion },
         residentSeed: UInt64? = nil) {
        self.art = art
        self.reduceAmbientMotion = reduceAmbientMotion
        self.residentSeed = residentSeed
        self.logicalSize = logicalSize
        self.pixelScale = pixelScale
        super.init(frame: NSRect(x: 0, y: 0, width: logicalSize.width * pixelScale, height: logicalSize.height * pixelScale))
        let host = CALayer()
        layer = host
        wantsLayer = true
        for l in [scene, backdrop, actors] {
            l.anchorPoint = .zero
            l.contentsScale = 1
            l.magnificationFilter = .nearest
        }
        backdrop.isOpaque = true
        scene.addSublayer(backdrop)
        scene.addSublayer(actors)
        host.addSublayer(scene)
        applySize()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        let size = FramePolicy.logicalSize(for: newSize)
        let scale = FramePolicy.pixelScale(for: newSize)
        guard newSize.width > 0, newSize.height > 0, size != logicalSize || scale != pixelScale else { return }
        logicalSize = size
        pixelScale = scale
        applySize()
        refresh()
    }

    private func applySize() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        scene.bounds = CGRect(origin: .zero, size: logicalSize)
        scene.position = .zero
        scene.transform = CATransform3DMakeScale(pixelScale, pixelScale, 1)
        for l in [backdrop, actors] {
            l.bounds = CGRect(origin: .zero, size: logicalSize)
            l.position = .zero
        }
        CATransaction.commit()
    }

    // MARK: What to show

    /// Recompute both layout metrics and pixels after a development art-study step.
    func reloadArt() {
        baked = nil
        refresh()
    }

    func show(_ look: SceneLook) {
        if let village = look.village {
            show(village: village, groundInset: look.groundInset, sky: look.sky)
        } else {
            showScenery(groundInset: look.groundInset, sky: look.sky)
        }
    }

    /// `groundInset` is in points.
    func show(village: Village, groundInset: CGFloat, sky: SkyPhase) {
        if shown?.village?.id != village.id { forgetBursts() }
        shown = (village, groundInset, sky)
        refresh()
        followStudies()
    }

    /// Scenery without a village.
    func showScenery(groundInset: CGFloat, sky: SkyPhase) {
        forgetBursts()
        shown = (nil, groundInset, sky)
        refresh()
        followStudies()
    }

    private func followStudies() {
        let village = shown?.village
        endedStudies.formUnion(studySigns.follow(village: village?.id, studies: village?.studies.mapValues(\.startedAt) ?? [:]))
    }

    /// Bursts belong to the village they happened in.
    private func forgetBursts() {
        endedStudies = []
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        sparkles.forEach { $0.layer.removeFromSuperlayer() }
        sparkles = []
        CATransaction.commit()
    }

    /// Rebuilds only what differs from what is on screen.
    private func refresh() {
        guard let shown else { return }
        let width = Int(logicalSize.width), height = Int(logicalSize.height)
        let inset = GroundInset.logicalPixels(points: shown.inset, pixelScale: pixelScale)
        let groundY = min(inset + Self.groundStrip, height - 1)

        var items: [PlacedItem] = []
        var framing: VillageFraming?
        var landmark = LandmarkAppearance(stage: 1, base: nil, accents: [])
        if let v = shown.village {
            landmark = Landmark.appearance(stage: v.level, history: v.landmarkHistory)
            var levels: [Category: Int] = [:]
            for c in Category.allCases { levels[c] = v.buildingLevel(c) }
            let frame = VillageFraming.compute(width:width,metrics:art)
            framing = frame
            items = frame.layout(
                level: v.level, buildingLevels: levels, leader: v.leader, landmark: landmark,
                metrics: art)
            // Before the check below: a new relic does not change the street.
            sim?.configureRelics(v.placedRelics, village: v.id)
        }
        let content = Backdrop.Content(width: width, height: height, groundY: groundY, sky: shown.sky,
                                       items: items, landmark: landmark, framing: framing)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        guard content != baked else {
            // Switching villages may end an outing even when their streets look the same.
            placeActors()
            return
        }
        let skyChanged = baked?.sky != content.sky
        if skyChanged || baked?.items != content.items || baked?.width != content.width || baked?.landmark != content.landmark {
            windowWarmth = ResidentWindowWarmth()
            studyWarmth = ResidentWindowWarmth()
        }
        baked = content

        ambience = AmbientScene(content,art:art)
        placeAmbience()
        if skyChanged { dropVillagerImages() }
        configureTown(items: items, village: shown.village)
        placeActors()
    }

    private func configureTown(items: [PlacedItem], village: Village?) {
        doors = [:]
        doorItems = [:]
        entrancePlan = baked.map { VillageEntrances($0,art:art).entries } ?? []
        openDoorImages = baked.map { content in Dictionary(uniqueKeysWithValues:[6,7].flatMap { height in
            [false,true].map { rounded in
                (height*2+(rounded ? 1 : 0),VillageEntrances.openDoor(sky:content.sky,height:height,rounded:rounded))
            }
        }) } ?? [:]
        guard let village else {
            sim = nil
            return
        }
        for c in Category.allCases {
            doors[c] = VillageLayout.deliveryX(for: c, leader: village.leader, items: items)
            doorItems[c] = VillageLayout.deliveryIndex(for: c, leader: village.leader, items: items)
        }
        let width = Double(logicalSize.width)
        let left = Double(items.map(\.x).min() ?? 0), right = Double(items.map { $0.x + $0.width }.max() ?? 0)
        let minX = max(6, left - 14), maxX = min(width - 6, right + 14)
        range = minX...max(minX, maxX)
        let count = VillageLayout.villagerCount(level: village.level)
        if sim == nil {
            sim = TownSim(villagerCount: count, minX: minX, maxX: maxX, seed: residentSeed ?? rng.next())
        } else {
            sim?.configure(villagerCount: count, minX: minX, maxX: maxX)
        }
        sim?.configureEntrances(entrancePlan.map(\.address))
        sim?.configureRelics(village.placedRelics, village: village.id)
        if let sky=baked?.sky { sim?.configureRoutine(sky:sky) }
    }

    // MARK: Deletions

    /// Drops one file per deletion from the upper right; once 20 are about, the rest come as one bundle
    /// per category, or join one that is still waiting. So however many calls a big cleanup arrives in,
    /// the scene never fills up.
    func spawnDeletion(_ categories: [Category]) {
        guard sim != nil, let ground = baked?.groundY else { return }
        let top = Double(logicalSize.height) - Double(ground)
        if !sim!.files.contains(where: { $0.height > 0 }) {
            lean = max(0, Double(logicalSize.width) * 0.86 - range.upperBound) / max(1, top * 0.75)
        }
        var extra: [Category: Int] = [:]
        var delay = 0.0   // each starts higher than the one before, so they arrive one by one
        func start() -> (x: Double, height: Double) {
            (range.upperBound - .random(in: 0...30), top * 0.75 + .random(in: 0...20) + delay)
        }
        for c in categories {
            let from = start()
            if sim!.dropFile(category: c, fromX: from.x, fromHeight: from.height, landingX: .random(in: range)) {
                delay += .random(in: 6...22)
            } else {
                extra[c, default: 0] += 1
            }
        }
        for c in Category.allCases {
            guard let n = extra[c], !sim!.addToWaitingBundle(category: c, count: n) else { continue }
            let from = start()
            sim!.dropBundle(category: c, count: n, fromX: from.x, fromHeight: from.height, landingX: .random(in: range))
            delay += .random(in: 16...30)
        }
    }

    // MARK: Frames

    func tick(dt elapsed: Double) {
        let elapsed = FramePolicy.clampedDT(elapsed)
        ambientPending += elapsed
        if ambientPending >= 0.25 {
            let reduced=reduceAmbientMotion()
            if !reduced { ambientClock += ambientPending }
            if baked?.sky == .night {
                windowWarmth.advance(dt:ambientPending,residents:sim?.villagers ?? [],reducedMotion:reduced)
                studyWarmth.advance(dt:ambientPending,occupied:Set(studySigns.showing.compactMap { doorItems[$0] }),
                                    reducedMotion:reduced)
            }
            ambientPending = 0
            placeAmbience()
        }
        guard sim != nil else { return }
        // People stroll a few pixels a second, so half the frames would show nothing new. Only falling files
        // and bursts need them all.
        pending += elapsed
        let lively = sim!.files.contains { $0.height > 0 } || sparkles.contains { $0.vx != 0 }
        guard lively || pending >= Self.calmStep else { return }
        let dt = min(pending, FramePolicy.maxDT)
        pending = 0
        clock += dt
        for c in endedStudies {
            if let x = doors[c] { burst(at: x, color: Pal.category(c), count: 14) }
        }
        endedStudies = []
        for case .delivered(let category, let count, let x) in sim!.step(dt: dt, buildingX: { doors[$0] }) {
            burst(at: x, color: Pal.category(category), count: count > 1 ? 14 : 8)
        }
        studySigns.light(inTransit: Set(sim!.files.map(\.category)))
        if !reduceAmbientMotion() { sparkleStudies(dt) }
        moveSparkles(dt)
        placeActors()
        glint(dt)
    }

    private func glint(_ dt: Double) {
        guard let (id, actor) = relics.first, let image = actor.image,
              let relic = sim?.villagers.first(where: { $0.id == id })?.relic,
              let every = RelicGrade.ofRelic(id: relic).glintInterval else {
            glintWait = Self.firstGlint
            return
        }
        glintWait -= dt
        guard glintWait <= 0 else { return }
        glintWait = every * .random(in: 0.7...1.3)
        let grade = RelicGrade.ofRelic(id: relic), height = Double(relicImage(relic).height)
        let colors: [RelicGrade: RGB] = [.rare: 0xbfe0ff, .epic: 0xe3bfff, .legendary: 0xffe9a8]
        // The relic is the upper part of its picture, above any cart.
        let bottom = Double(actor.y - (baked?.groundY ?? 0) + image.height) - height
        for _ in 0..<grade.rawValue {
            addSparkle(x: Double(actor.x) + Double(image.width) / 2 + .random(in: -4...4),
                       y: bottom + height * .random(in: 0.5...1.05),
                       vx: 0, vy: 2, life: 0.7, color: colors[grade] ?? 0xffffff)
        }
    }

    private func sparkleStudies(_ dt: Double) {
        func pause() -> Double { 1.6 * .random(in: 0.7...1.3) }
        for c in studySigns.showing {
            guard let x = doors[c] else { continue }
            var wait = (studyWaits[c] ?? pause()) - dt
            if wait <= 0 {
                wait = pause()
                // Straight up: sideways motion would ask for the full frame rate.
                addSparkle(x: x + .random(in: -7...7), y: .random(in: 10...24), vx: 0, vy: 6, life: Self.starLife,
                           color: Pal.category(c), star: true)
            }
            studyWaits[c] = wait
        }
    }

    private func placeAmbience() {
        guard let ambience else { return }
        let warmth = windowWarmth.values.merging(studyWarmth.values,uniquingKeysWith:max)
        ambientSprites = ambience.sprites(at:ambientClock,windowWarmth:warmth)
        while ambientActors.count>ambientSprites.count { ambientActors.removeLast().layer.removeFromSuperlayer() }
        while ambientActors.count<ambientSprites.count {
            ambientActors.append(Actor(parent:backdrop,z:CGFloat(ambientActors.count)))
        }
        for (i,sprite) in ambientSprites.enumerated() {
            ambientActors[i].set(sprite.image,x:sprite.x,y:sprite.y)
        }
    }

    private func placeActors() {
        guard let sim, let baked else {
            for (_, a) in villagers { a.layer.removeFromSuperlayer() }
            for (_, a) in files { a.layer.removeFromSuperlayer() }
            sparkles.forEach { $0.layer.removeFromSuperlayer() }
            for actor in doorActors.values { actor.layer.removeFromSuperlayer() }
            doorActors = [:]
            for actor in relics.values { actor.layer.removeFromSuperlayer() }
            for actor in surprises.values { actor.layer.removeFromSuperlayer() }
            villagers = [:]; files = [:]; sparkles = []; relics = [:]; surprises = [:]
            residentMotion = ResidentMotion()
            return
        }
        let ground = baked.groundY

        let people = sim.villagers
        let reduced = reduceAmbientMotion()
        var visibleIDs: [Int] = []
        for v in people {
            let pulls = v.relic.map { RelicCargo.isPulled(relicImage($0)) } ?? false
            let pose = residentMotion.pose(for:v,time:clock,reducedMotion:reduced,pullsRelic:pulls)
            guard v.visit?.isVisible != false else { continue }
            visibleIDs.append(v.id)
            let aperture = [.doorBack,.doorHalf,.doorSliver].contains(pose)
                ? entrancePlan.first(where:{ $0.address.id == v.visit?.entranceID })?.height : nil
            let image = villagerImage(shirt:v.id,pose:pose,facing:v.facing,doorHeight:aperture)
            villagers[v.id, default: Actor(parent: actors, z: 1)].set(
                image, x: Int(v.x.rounded()) - image.width / 2, y: ground)
        }
        prune(&villagers, keeping: visibleIDs)
        placeRelics(people, ground: ground, sceneWidth: baked.width)
        residentMotion.keep(people.map(\.id))
        let open = Set(people.compactMap { $0.visit?.opensDoor == true ? $0.visit?.entranceID : nil })
        for entry in entrancePlan where open.contains(entry.address.id) {
            if let image = openDoorImages[entry.height*2+(entry.rounded ? 1 : 0)] {
                doorActors[entry.address.id,default:Actor(parent:actors,z:0.25)].set(
                    image,x:Int(entry.address.x)-2,y:ground)
            }
        }
        prune(&doorActors,keeping:entrancePlan.filter { open.contains($0.address.id) }.map { $0.address.id })

        let items = sim.files
        for f in items {
            var image = art.fileImage(f.category, bundle: f.isBundle)
            let centre = Int((f.x + (f.isCarried ? 0 : f.height * lean)).rounded())
            var x = centre - image.width / 2
            let floor = ground
            var y = floor + Int(f.height.rounded())
            if let facing = f.carrierFacing {
                if f.isBundle {   // a cart, pulled along behind
                    let half = art.residentImage(style:0,pose:.idle).width / 2
                    if facing < 0 { image = mirroredBundle(f.category) }
                    x = facing > 0 ? centre - half - image.width : centre + half + 1
                    x = min(max(x, 0), baked.width - image.width)
                    y = ground
                } else {          // held overhead
                    y = floor + art.carriedFileHeight
                }
            }
            // Carts stay behind people, files in front.
            files[f.id, default: Actor(parent: actors, z: f.isBundle ? 0.5 : 2)].set(image, x: x, y: y)
        }
        prune(&files, keeping: items.map(\.id))
    }

    private func placeRelics(_ people: [VillagerState], ground: Int, sceneWidth: Int) {
        let residentWidth = art.residentImage(style: 0, pose: .idle).width
        for v in people {
            if let relic = v.relic {
                let pulled = RelicCargo.isPulled(relicImage(relic))
                let image = cargoImage(relic, pulled: pulled, facing: v.facing)
                let at = RelicCargo.origin(image: image, pulled: pulled, residentX: v.x, facing: v.facing,
                                           residentWidth: residentWidth, heldHeight: art.carriedFileHeight,
                                           sceneWidth: sceneWidth)
                // As with files: carts stay behind people.
                relics[v.id, default: Actor(parent: actors, z: pulled ? 0.5 : 2)].set(image, x: at.x, y: ground + at.y)
            }
            if v.encounter?.isSurprised == true {
                let mark = RelicCargo.surprise
                surprises[v.id, default: Actor(parent: actors, z: 4)].set(
                    mark, x: Int(v.x.rounded()) - mark.width / 2, y: ground + art.carriedFileHeight + 2)
            }
        }
        prune(&relics, keeping: people.filter { $0.relic != nil }.map(\.id))
        prune(&surprises, keeping: people.filter { $0.encounter?.isSurprised == true }.map(\.id))
    }

    private func relicImage(_ id: String) -> CGImage {
        art.image(for: .relic(id: id), landmark: LandmarkAppearance(stage: 1, base: nil, accents: []))
    }

    private func cargoImage(_ id: String, pulled: Bool, facing: Int) -> CGImage {
        let key = pulled && facing < 0 ? id + "<" : id
        if let cached = cargoImages[key] { return cached }
        let relic = relicImage(id)
        let image = HourLight.of(baked?.sky ?? .day).lit(
            pulled ? RelicCargo.cart(relic, on: art.relicCart, facing: facing) : relic)
        cargoImages[key] = image
        return image
    }

    /// Every id in `ids` already has an actor, so equal counts mean nothing is left over.
    private func prune(_ actors: inout [Int: Actor], keeping ids: [Int]) {
        guard actors.count != ids.count else { return }
        let alive = Set(ids)
        for id in actors.keys where !alive.contains(id) { actors.removeValue(forKey: id)?.layer.removeFromSuperlayer() }
    }

    // MARK: Layers

    /// One moving sprite; touches its layer only when something really changed.
    private struct Actor {
        let layer = CALayer()
        private(set) var image: CGImage?
        private(set) var x = Int.min
        private(set) var y = Int.min

        init(parent: CALayer, z: CGFloat) {
            layer.anchorPoint = .zero
            layer.contentsScale = 1
            layer.magnificationFilter = .nearest
            layer.zPosition = z
            // Keep the 2D sublayer order consistent with zPosition too: offscreen
            // CALayer rendering does not reproduce every aspect of depth sorting.
            let index = parent.sublayers?.firstIndex(where:{ $0.zPosition>z }) ?? (parent.sublayers?.count ?? 0)
            parent.insertSublayer(layer,at:UInt32(index))
        }

        mutating func set(_ new: CGImage, x newX: Int, y newY: Int) {
            if image !== new {
                image = new
                layer.contents = new
                let size = CGSize(width: new.width, height: new.height)
                if layer.bounds.size != size { layer.bounds = CGRect(origin: .zero, size: size) }
            }
            if newX != x || newY != y {
                x = newX; y = newY
                layer.position = CGPoint(x: newX, y: newY)
            }
        }
    }

    private var villagers: [Int: Actor] = [:]
    private var doorActors: [Int: Actor] = [:]
    private var files: [Int: Actor] = [:]
    /// By resident.
    private var relics: [Int: Actor] = [:]
    private var surprises: [Int: Actor] = [:]
    private var cargoImages: [String: CGImage] = [:]
    private var villagerImages: [Int: CGImage] = [:]
    private var residentMotion = ResidentMotion()

    private func villagerImage(shirt: Int, pose: ResidentPose, facing: Int, doorHeight: Int? = nil) -> CGImage {
        let n = shirt % art.residentStyleCount
        let key = ((n * ResidentPose.allCases.count + pose.rawValue) * 2 + (facing < 0 ? 1 : 0))*3
            + (doorHeight == 6 ? 1 : doorHeight == 7 ? 2 : 0)
        if let cached = villagerImages[key] { return cached }
        var image = HourLight.of(baked?.sky ?? .day).lit(art.residentImage(style:n,pose:pose),mirrored:facing<0)
        if let doorHeight {
            let source=PixelCanvas(width:7,height:11),clipped=PixelCanvas(width:7,height:11)
            source.draw(image,x:0,y:0)
            for y in 0..<(doorHeight-1) { for x in 2...4 {
                if let color=source.color(x,y) { clipped.set(x,y,color) }
            } }
            image=clipped.image()
        }
        villagerImages[key] = image
        return image
    }

    private var mirroredBundles: [Category: CGImage] = [:]

    private func mirroredBundle(_ c: Category) -> CGImage {
        if let cached = mirroredBundles[c] { return cached }
        let image = art.fileImage(c, bundle: true)
        let g = PixelCanvas(width: image.width, height: image.height)
        g.draw(image, x: 0, y: 0, mirrored: true)
        let flipped = g.image()
        mirroredBundles[c] = flipped
        return flipped
    }

    private func dropVillagerImages() { villagerImages = [:]; cargoImages = [:] }

    // MARK: Sparkles

    private struct Sparkle {
        let layer: CALayer
        /// The four points of a star, in the sparkle's colour around a pale middle.
        let points: CALayer?
        var x: Double, y: Double, vx: Double, vy: Double, life: Double
        var px = Int.min, py = Int.min
    }

    private static let firstGlint = 1.0
    private var glintWait = VillageView.firstGlint
    private var sparkles: [Sparkle] = []

    private func burst(at x: Double, color: RGB, count: Int) {
        for i in 0..<count {
            addSparkle(x: x, y: 8, vx: .random(in: -18...18), vy: .random(in: 14...40), life: .random(in: 0.6...1.1),
                       color: i % 3 == 0 ? 0xfff2b0 : color)
        }
    }

    private func addSparkle(x: Double, y: Double, vx: Double, vy: Double, life: Double, color: RGB,
                            star: Bool = false) {
        guard sparkles.count < Self.maxSparkles else { return }
        let l = CALayer()
        l.anchorPoint = .zero
        l.zPosition = 3
        l.bounds = CGRect(x: 0, y: 0, width: 1, height: 1)
        func fill(_ c: RGB) -> CGColor {
            CGColor(srgbRed: CGFloat((c >> 16) & 0xff) / 255, green: CGFloat((c >> 8) & 0xff) / 255,
                    blue: CGFloat(c & 0xff) / 255, alpha: 1)
        }
        l.backgroundColor = fill(star ? 0xfff2b0 : color)
        var points: CALayer?
        if star {
            let four = CALayer()
            for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1)] {
                let point = CALayer()
                point.frame = CGRect(x: dx, y: dy, width: 1, height: 1)
                point.backgroundColor = fill(color)
                four.addSublayer(point)
            }
            four.isHidden = true
            l.addSublayer(four)
            points = four
        }
        actors.addSublayer(l)
        sparkles.append(Sparkle(layer: l, points: points, x: x, y: y + Double(baked?.groundY ?? 0), vx: vx, vy: vy, life: life))
    }

    private func moveSparkles(_ dt: Double) {
        guard !sparkles.isEmpty else { return }
        for i in sparkles.indices {
            sparkles[i].life -= dt
            if let points = sparkles[i].points {   // opens and closes again
                let closed = !(0.2...(Self.starLife - 0.2)).contains(sparkles[i].life)
                if points.isHidden != closed { points.isHidden = closed }
            }
            if sparkles[i].vx != 0 { sparkles[i].vy -= 45 * dt }   // bursts fall back; glints drift up
            sparkles[i].x += sparkles[i].vx * dt
            sparkles[i].y += sparkles[i].vy * dt
            let px = Int(sparkles[i].x.rounded()), py = Int(sparkles[i].y.rounded())
            if px != sparkles[i].px || py != sparkles[i].py {
                sparkles[i].px = px; sparkles[i].py = py
                sparkles[i].layer.position = CGPoint(x: px, y: py)
            }
        }
        for s in sparkles where s.life <= 0 { s.layer.removeFromSuperlayer() }
        sparkles.removeAll { $0.life <= 0 }
    }

    // MARK: Snapshot

    /// The village without anything on its way (files, carts, relics and who has them, sparkles, studies), for a screen with `scale` pixels per
    /// point. Nil before anything is shown.
    func picture(scale: CGFloat, includeResidentWarmth: Bool = true) -> VillagePicture? {
        guard let ambience else { return nil }
        // Returning residents acquire a new layer. Preserve the visible layer order when
        // two residents overlap, rather than restoring their original id order.
        let visible = Dictionary(uniqueKeysWithValues:villagers.filter { relics[$0.key] == nil }.values
            .map { (ObjectIdentifier($0.layer),$0) })
        let people = (actors.sublayers ?? []).compactMap { layer -> SceneSprite? in
            guard let actor = visible[ObjectIdentifier(layer)] else { return nil }
            return actor.image.map { (image:$0,x:actor.x,y:actor.y) }
        }
        // Not `ambientSprites`: they also have the light of studies, which may be over while the picture stays.
        let background = ambience.sprites(at:ambientClock,windowWarmth:includeResidentWarmth ? windowWarmth.values : [:])
        return VillagePicture(width: max(1, Int(bounds.width * scale)), height: max(1, Int(bounds.height * scale)),
                              scale: pixelScale * scale, sprites: background + doorSprites + people)
    }

    private var doorSprites: [SceneSprite] {
        doorActors.sorted { $0.key<$1.key }.compactMap { _,actor in
            actor.image.map { (image:$0,x:actor.x,y:actor.y) }
        }
    }

    // For snapshots and tests. They only look, and stay in release builds so the tests can run against them.

    /// The files about just now, for choosing the moment of a snapshot.
    var filesInTown: [FileState] { sim?.files ?? [] }
    var residentsInTown: [VillagerState] { sim?.villagers ?? [] }
    var entrancesInTown: [TownEntrance] { entrancePlan.map(\.address) }
    var residentRoutinePhase: SkyPhase? { sim?.routinePhase }
    var residentWindowWarmth: [Int:Double] { windowWarmth.values }
    var studySignsInTown: Set<Category> { studySigns.showing }
    var studyWindowWarmth: [Int: Double] { studyWarmth.values }
    var relicSpritesInTown: Int { relics.count }
    var surpriseMarksInTown: Int { surprises.count }
    var sparklesInTown: Int { sparkles.count }
    var starsInTown: Int { sparkles.count { $0.points?.isHidden == false } }
    var sparkleXsInTown: [Double] { sparkles.map(\.x) }

    /// The scene as it looks now, at the screen's own pixel size.
    func snapshot() -> CGImage {
        let scale = window?.backingScaleFactor ?? 1
        let w = Int(bounds.width * scale), h = Int(bounds.height * scale)
        let ctx = CGContext(data: nil, width: max(1, w), height: max(1, h), bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        ctx.interpolationQuality = .none
        ctx.setShouldAntialias(false)
        ctx.scaleBy(x: scale, y: scale)
        layer?.render(in: ctx)
        return ctx.makeImage()!
    }
}
