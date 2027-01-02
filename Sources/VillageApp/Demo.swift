import AppKit
import ImageIO
import UniformTypeIdentifiers
import VillageCore

/// Development switches, read from the environment. Copies for other people are built with DV_RELEASE, which
/// leaves all of them out (see scripts/bundle.sh).
///
///     DV_DEMO=1               a random file falls every 3 seconds
///     DV_DEMO_LEVEL=<1-8>     show a made-up village of that level (nothing is saved)
///     DV_DEMO_LEADER=<name>   its main category (default art)
///     DV_DEMO_SKY=<phase>     dawn | day | sunset | night
///     DV_DEMO_RESEARCH_ART=<1-8>  in a demo village, show every research building's art at this level
///     DV_DEMO_RESEARCH_CYCLE=1    cycle research art through 1...8 every five seconds (demo only)
///     DV_DEMO_SNAPSHOT=<path> write a PNG of the scene and quit; with a path ending in "/", a whole set
///     DV_DEMO_TREE_STUDY=1   with DV_DEMO_SNAPSHOT, export the native tree comparison sheet
///     DV_DEMO_AMBIENT_STUDY=1 with DV_DEMO_SNAPSHOT=<folder>/, export a 12-second native GIF
///     DV_DEMO_RESIDENT_STUDY=1 with DV_DEMO_SNAPSHOT=<folder>/, export resident art and held poses
///     DV_DEMO_ENCOUNTER_STUDY=1 with DV_DEMO_SNAPSHOT=<folder>/, export a simulation-driven greeting
///     DV_DEMO_VISIT_STUDY=1 with DV_DEMO_SNAPSHOT=<folder>/, export actual home/research visits
///     DV_DEMO_RELIC_STUDY=1 with DV_DEMO_SNAPSHOT=<folder>/, close-ups of residents with relics
///     DV_DEMO_ROUTINE_STUDY=1 with DV_DEMO_SNAPSHOT=<folder>/, measure daily habits and record a settled scene
///     DV_DEMO_WINDOW_WARMTH_STUDY=1 with DV_DEMO_SNAPSHOT=<folder>/, record visit-driven warm windows
///     DV_DEMO_SITE_EXPORT=<folder>  write the art and street plans the website uses, and quit (see SiteExport)
///     DV_DEMO_SIZE=<w>x<h>    screen size in points for the snapshot (default: the main screen)
///     DV_UI_SNAPSHOT=<prefix> debug builds: write PNGs of the windows, in both languages, and quit (see UISnapshots)
///     DV_TRASH_DIR=<folder>   watch this folder instead of the trash; several with ":" (see TrashAccess)
///     DV_DATA_DIR=<folder>    keep the save here instead of in Application Support (see AppDelegate)
///     DV_DEMO_STUDY_SECONDS=<n>  every study takes n seconds; use it with DV_DATA_DIR
///
/// With DV_DATA_DIR or any DV_DEMO_... the Mac's own wallpaper is never changed (see WallpaperDecision).
struct DemoOptions {
    var dropsFiles = false
    var village: Village?
    var sky: SkyPhase?

    #if !DV_RELEASE
    var snapshotPath: String?
    var snapshotSize: CGSize?
    var researchArtLevel: Int?
    var cyclesResearchArt = false
    var treeStudy = false
    var ambientStudy = false
    var residentStudy = false
    var encounterStudy = false
    var visitStudy = false
    var relicStudy = false
    var routineStudy = false
    var windowWarmthStudy = false
    var studySeconds: TimeInterval?

    init(environment env: [String: String]) {
        dropsFiles = env["DV_DEMO"] == "1"
        let leader = env["DV_DEMO_LEADER"].flatMap(Category.init(rawValue:)) ?? .art
        village = env["DV_DEMO_LEVEL"].flatMap { Int($0) }.map { Village.demo(level: $0, leader: leader) }
        if village != nil, let level = env["DV_DEMO_RESEARCH_ART"].flatMap(Int.init), (1...8).contains(level) {
            researchArtLevel = level
        }
        cyclesResearchArt = researchArtLevel != nil && env["DV_DEMO_RESEARCH_CYCLE"] == "1"
        sky = env["DV_DEMO_SKY"].flatMap(SkyPhase.init(rawValue:))
        // A longer study could not be read back from the save.
        studySeconds = env["DV_DEMO_STUDY_SECONDS"].flatMap(Double.init)
            .flatMap { $0 > 0 && $0 <= Study.maxFixedDuration ? $0 : nil }
        snapshotPath = env["DV_DEMO_SNAPSHOT"].flatMap { $0.isEmpty ? nil : $0 }
        treeStudy = snapshotPath != nil && env["DV_DEMO_TREE_STUDY"] == "1"
        ambientStudy = snapshotPath != nil && env["DV_DEMO_AMBIENT_STUDY"] == "1"
        residentStudy = snapshotPath != nil && env["DV_DEMO_RESIDENT_STUDY"] == "1"
        encounterStudy = snapshotPath != nil && env["DV_DEMO_ENCOUNTER_STUDY"] == "1"
        visitStudy = snapshotPath != nil && env["DV_DEMO_VISIT_STUDY"] == "1"
        relicStudy = snapshotPath != nil && env["DV_DEMO_RELIC_STUDY"] == "1"
        routineStudy = snapshotPath != nil && env["DV_DEMO_ROUTINE_STUDY"] == "1"
        windowWarmthStudy = snapshotPath != nil && env["DV_DEMO_WINDOW_WARMTH_STUDY"] == "1"
        if let parts = env["DV_DEMO_SIZE"]?.split(separator: "x").compactMap({ Double($0) }), parts.count == 2, parts[0] > 0, parts[1] > 0 {
            snapshotSize = CGSize(width: parts[0], height: parts[1])
        }
    }
    #endif

    func makeArt() -> ArtProvider {
        let art = AtlasArt()
        #if !DV_RELEASE
        if let level = researchArtLevel { return ResearchArtStudy(art: art, level: level) }
        #endif
        return art
    }
}

#if !DV_RELEASE
@MainActor
enum DemoSnapshots {
    static func write(to path: String, _ demo: DemoOptions) {
        if demo.treeStudy { save(trees(),path);return }
        if demo.residentStudy { residents(path);return }
        if demo.encounterStudy { encounters(path);return }
        let size = demo.snapshotSize ?? NSScreen.screens.first?.frame.size ?? CGSize(width: 1728, height: 1117)
        if demo.visitStudy { VisitStudy.write(to:path,size:size,demo:demo);return }
        if demo.relicStudy { RelicStudy.write(to:path,size:size,demo:demo);return }
        if demo.routineStudy { RoutineStudy.write(to:path,size:size,demo:demo);return }
        if demo.windowWarmthStudy { WindowWarmthStudy.write(to:path,size:size,demo:demo);return }
        if demo.ambientStudy { ambientStudy(size,demo,path);return }
        guard path.hasSuffix("/") else {
            save(scene(size, demo.village ?? .demo(level: 5), demo.sky ?? .sunset, art: demo.makeArt()).snapshot(), path)
            return
        }
        try? FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)
        let leaders = Category.allCases
        for level in 1...8 {
            save(scene(size, .demo(level: level, leader: leaders[(level + 2) % 6]), .sunset).snapshot(), path + "level\(level).png")
        }
        // Screens with little room: an old MacBook Air and Pro, and a monitor on its side.
        for (w, h) in [(1280, 800), (1440, 900), (1080, 1920)] {
            save(scene(CGSize(width: w, height: h), .demo(level: 8), .day).snapshot(), path + "level8-\(w)x\(h).png")
        }
        for sky in SkyPhase.allCases {
            save(scene(size, .demo(level: 6, leader: .art), sky).snapshot(), path + "sky-\(sky.rawValue).png")
        }
        save(scene(size, nil, .night).snapshot(), path + "sky-only.png")
        save(bigCleanup(size), path + "bundles.png")
        wallpaper(size, path)
        save(buildings(), path + "buildings.png")
        save(landmarks(), path + "landmarks.png")
        save(extras(), path + "sprites.png")
        checkLandmarkSizes()
    }

    private static func ambientStudy(_ size: CGSize, _ demo: DemoOptions, _ path: String) {
        let folder = URL(fileURLWithPath:path,isDirectory:true)
        try? FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let view = VillageView(logicalSize:FramePolicy.logicalSize(for:size),pixelScale:FramePolicy.pixelScale(for:size),
                               art:demo.makeArt(),reduceAmbientMotion:{ false })
        view.show(SceneLook(sky:demo.sky ?? .day,village:demo.village ?? .demo(level:8),groundInset:4))
        let destination = CGImageDestinationCreateWithURL(folder.appendingPathComponent("ambient.gif") as CFURL,
                                                         UTType.gif.identifier as CFString,48,nil)!
        CGImageDestinationSetProperties(destination,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
        let start = CFAbsoluteTimeGetCurrent()
        var encounterFrames = 0
        for frame in 0..<48 {
            let image = view.snapshot()
            if view.residentsInTown.contains(where:{ $0.encounter != nil }) {
                if encounterFrames == 0 { save(image,folder.appendingPathComponent("meeting.png").path) }
                encounterFrames += 1
            }
            CGImageDestinationAddImage(destination,image,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:0.25]] as CFDictionary)
            if frame==0 || frame==47 { save(image,folder.appendingPathComponent(frame==0 ? "start.png" : "end.png").path) }
            for _ in 0..<5 { view.tick(dt:0.05) }
        }
        precondition(CGImageDestinationFinalize(destination),"Cannot write ambient study GIF")
        if let data = try? JSONSerialization.data(withJSONObject:["framesWithEncounter":encounterFrames,"totalFrames":48],options:[.prettyPrinted]) {
            try? data.write(to:folder.appendingPathComponent("encounter-observation.json"))
        }
        print("wrote 48 native frames, 12 seconds at 4 fps; export took \(CFAbsoluteTimeGetCurrent()-start)s")
    }

    /// A scene that has been running for a while, with files at every stage of their journey.
    private static func scene(_ size: CGSize, _ village: Village?, _ sky: SkyPhase, art: ArtProvider = AtlasArt()) -> VillageView {
        let view = makeView(size, village, sky, art: art)
        for step in 0..<420 {
            if step == 60 { view.spawnDeletion([.art, .trade]) }
            if step == 150 { view.spawnDeletion([.music]) }
            if step == 290 { view.spawnDeletion([.tech, .mystic]) }
            if step == 370 { view.spawnDeletion([.history, .art, .music]) }
            view.tick(dt: 1.0 / 30)
        }
        return view
    }

    /// The picture for the Mac wallpaper, and the scene it was taken from: the same without files.
    private static func wallpaper(_ size: CGSize, _ path: String) {
        let view = scene(size, .demo(level: 5, leader: .art), .sunset)
        save(view.snapshot(), path + "wallpaper-scene.png")
        if let image = view.picture(scale: 2)?.render() { save(image, path + "wallpaper-sample.png") }
    }

    /// Dozens of files thrown out at once, caught while some bundles are falling and others are being pulled.
    private static func bigCleanup(_ size: CGSize) -> CGImage {
        let view = makeView(size, .demo(level: 6, leader: .art), .day)
        let all = Category.allCases
        for step in 0..<20_000 {
            if step % 400 == 30 { view.spawnDeletion((0..<23).map { _ in all.randomElement()! }) }
            view.tick(dt: 1.0 / 30)
            let bundles = view.filesInTown.filter(\.isBundle)
            let falling = bundles.contains { $0.height > 60 && $0.height < 250 }
            let pulled = bundles.filter(\.isCarried)
            if falling, Set(pulled.map(\.carrierFacing)).count == 2 {   // pulled both ways
                for b in pulled { print("pulled: \(b.category) at \(Int(b.x)), facing \(b.carrierFacing ?? 0)") }
                return view.snapshot()
            }
        }
        print("bundles.png: never saw bundles falling and pulled both ways at once")
        return view.snapshot()
    }

    private static func makeView(_ size: CGSize, _ village: Village?, _ sky: SkyPhase, art: ArtProvider = AtlasArt()) -> VillageView {
        let view = VillageView(logicalSize: FramePolicy.logicalSize(for: size),
                               pixelScale: FramePolicy.pixelScale(for: size), art: art)
        view.frame = NSRect(origin: .zero, size: size)
        view.show(SceneLook(sky: sky, village: village, groundInset: 4))
        return view
    }

    // MARK: Sheets

    private static func encounters(_ path: String) {
        let folder = URL(fileURLWithPath:path,isDirectory:true)
        try? FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        var sim = TownSim(villagerCount:8,minX:0,maxX:160,seed:17)
        var frames: [[VillagerState]] = [], first: Int?, ids = Set<Int>(), origin = 0.0
        var duration = 0.0
        for step in 0..<1200 {
            let people = sim.villagers
            frames.append(people)
            let pair = people.filter { $0.encounter != nil }
            if first == nil, pair.count == 2 {
                first = step; ids = Set(pair.map(\.id)); origin = (pair[0].x+pair[1].x)/2-48
                duration = pair[0].encounter!.duration
            }
            if let first, step >= first+60 { break }
            _ = sim.step(dt:0.1) { _ in 150 }
        }
        guard let first else { preconditionFailure("Seeded encounter study never met") }
        let clip = Array(frames[max(0,first-20)...])
        let art = AtlasArt()
        var motion = ResidentMotion(), poses = Set<Int>()
        let destination = CGImageDestinationCreateWithURL(folder.appendingPathComponent("encounters.gif") as CFURL,
                                                         UTType.gif.identifier as CFString,clip.count,nil)!
        CGImageDestinationSetProperties(destination,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
        var greetingSaved = false, responseSaved = false
        for (index,people) in clip.enumerated() {
            let g = PixelCanvas(width:96,height:48)
            let selected = people.filter { ids.contains($0.id) }
            let selectedPoses = selected.map { motion.pose(for:$0,time:Double(index)*0.1,reducedMotion:false) }
            for (row,sky) in [SkyPhase.night,.day].enumerated() {
                let y = row*24
                g.rect(0,y,96,24,sky == .day ? 0xbfd9e0 : 0x283653)
                g.rect(0,y,96,4,sky == .day ? 0x687b54 : 0x353d40)
                g.rect(0,y+3,96,1,sky == .day ? 0x8b9c6c : 0x505d55)
                for (i,v) in selected.enumerated() {
                    let pose = selectedPoses[i]; poses.insert(pose.rawValue)
                    let sprite = HourLight.of(sky).lit(art.residentImage(style:v.id,pose:pose),mirrored:v.facing<0)
                    g.draw(sprite,x:Int((v.x-origin).rounded())-sprite.width/2,y:y+4)
                }
            }
            let ctx = CGContext(data:nil,width:576,height:288,bitsPerComponent:8,bytesPerRow:0,
                                space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.noneSkipFirst.rawValue)!
            ctx.interpolationQuality = .none;ctx.setShouldAntialias(false)
            ctx.draw(g.image(),in:CGRect(x:0,y:0,width:576,height:288))
            let image = ctx.makeImage()!
            CGImageDestinationAddImage(destination,image,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:0.1]] as CFDictionary)
            if index == 0 { save(image,folder.appendingPathComponent("start.png").path) }
            if selectedPoses.contains(.greet), !greetingSaved {
                save(image,folder.appendingPathComponent("greeting.png").path); greetingSaved = true
            }
            if selectedPoses.contains(.nod), !responseSaved {
                save(image,folder.appendingPathComponent("response.png").path); responseSaved = true
            }
            if index == clip.count-1 { save(image,folder.appendingPathComponent("end.png").path) }
        }
        precondition(CGImageDestinationFinalize(destination),"Cannot write encounter study")
        precondition(greetingSaved && responseSaved && poses.contains(ResidentPose.talk.rawValue))
        let details: [String:Any] = ["seed":17,"residentIDs":ids.sorted(),"frames":clip.count,
                                     "seconds":Double(clip.count)*0.1,"frameDelayMs":100,
                                     "width":576,"height":288,"encounterDuration":duration,
                                     "observedPoseIDs":poses.sorted(),"simulationDriven":true]
        if let data = try? JSONSerialization.data(withJSONObject:details,options:[.prettyPrinted,.sortedKeys]) {
            try? data.write(to:folder.appendingPathComponent("study.json"))
        }
        print("wrote native encounter study: \(clip.count) frames, residents \(ids.sorted()), duration \(duration)s")
    }

    private static func residents(_ path: String) {
        let folder = URL(fileURLWithPath:path,isDirectory:true)
        try? FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let art = AtlasArt()
        let poses: [ResidentPose] = [.idle,.look,.read,.tend,.walkA,.passing,.walkB,.carryPassing,.pullPassing]
        for scale in [1,6] {
            save(sheet(columns:12,rows:poses.count,cell:(16,20),scale:scale) { col,row in
                art.residentImage(style:col,pose:poses[row])
            },folder.appendingPathComponent("wardrobe-\(scale)x.png").path)
        }
        save(sheet(columns:6,rows:4,cell:(28,24),scale:4) { col,row in
            let g = PixelCanvas(width:26,height:18)
            let bundle = row>=2, style = (row%2)*6+col
            if bundle { g.draw(art.fileImage(.trade,bundle:true),x:3,y:0) }
            g.draw(art.residentImage(style:style,pose:bundle ? .pullPassing : .carryPassing),x:16,y:0)
            if !bundle { g.draw(art.fileImage(.art,bundle:false),x:17,y:art.carriedFileHeight) }
            return g.image()
        },folder.appendingPathComponent("cargo-4x.png").path)
        let destination = CGImageDestinationCreateWithURL(folder.appendingPathComponent("actions.gif") as CFURL,
                                                         UTType.gif.identifier as CFString,60,nil)!
        CGImageDestinationSetProperties(destination,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
        // Held bank review, not a replacement for the actual VillageView day/night recordings.
        for frame in 0..<60 {
            let t = Double(frame)*0.2
            let image = sheet(columns:6,rows:2,cell:(24,22),scale:6) { col,row in
                let id = row*6+col
                let local = (t+Double(id)*0.4).truncatingRemainder(dividingBy:12)
                let pose: ResidentPose
                if local<4 { pose = [.walkA,.passing,.walkB,.passing][Int(local*6/2.5)%4] }
                else if local<5 { pose = .idle }
                else if local<6.5 { pose = .look }
                else if local<9 { pose = Int(local/1.4)%3 == 0 ? .turnPage : .read }
                else if local<11 { pose = Int(local/1.1)%3 == 0 ? .liftSprig : .tend }
                else { pose = .idle }
                return art.residentImage(style:id,pose:pose)
            }
            CGImageDestinationAddImage(destination,image,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:0.2]] as CFDictionary)
        }
        precondition(CGImageDestinationFinalize(destination),"Cannot write resident study GIF")
        print("wrote 12 native residents, 9 pose rows and a 12-second pose-bank review")
    }

    private static func sheet(columns: Int, rows: Int, cell: (w: Int, h: Int), scale: Int,
                              _ sprite: (Int, Int) -> CGImage?) -> CGImage {
        let g = PixelCanvas(width: columns * cell.w, height: rows * cell.h)
        for row in 0..<rows {
            let y = (rows - 1 - row) * cell.h
            g.rect(0, y, g.width, cell.h, 0x8f7f9c)
            g.rect(0, y, g.width, 5, 0x4d7a42); g.rect(0, y + 4, g.width, 1, 0x6fa055)
            for column in 0..<columns {
                guard let s = sprite(column, row) else { continue }
                g.draw(s, x: column * cell.w + (cell.w - s.width) / 2, y: y + 5)
            }
        }
        let small = g.image()
        let big = CGContext(data: nil, width: small.width * scale, height: small.height * scale, bitsPerComponent: 8,
                            bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue)!
        big.interpolationQuality = .none
        big.draw(small, in: CGRect(x: 0, y: 0, width: big.width, height: big.height))
        return big.makeImage()!
    }

    private static func buildings() -> CGImage {
        let art = AtlasArt(), plain = LandmarkAppearance(stage: 8, base: .mystic, accents: [])
        return sheet(columns: 8, rows: 6, cell: (56, 64), scale: 4) { column, row in
            art.image(for: .building(Category.allCases[row], level: column + 1), landmark: plain)
        }
    }

    private static func landmarks() -> CGImage {
        let art = AtlasArt(), all = Category.allCases
        return sheet(columns: 8, rows: 8, cell: (112, 120), scale: 2) { column, row in
            if row < 6 { return art.image(for: .landmark, landmark: LandmarkAppearance(stage: column + 1, base: all[row], accents: [])) }
            if row == 6 {   // one decoration at a time, then all of them
                let accents = column < 6 ? [all[column]] : all.filter { $0 != .history }
                let base: Category? = column == 0 ? .trade : column < 6 ? .art : column == 6 ? .history : nil
                return art.image(for: .landmark, landmark: LandmarkAppearance(stage: 6, base: base, accents: accents))
            }
            return art.image(for: .landmark, landmark: LandmarkAppearance(stage: column + 1, base: nil, accents: []))
        }
    }

    private static func trees() -> CGImage {
        let kinds=WoodlandGroves.Species.allCases
        return sheet(columns:kinds.count,rows:2,cell:(48,58),scale:4) { col,row in
            let heights=[44,34,40,24,24],radii=[13,8,10,9,9]
            let g=PixelCanvas(width:48,height:52)
            let tree=WoodlandGroves.Tree(species:kinds[col],x:24,height:row==0 ? heights[col] : 20,
                                        radius:row==0 ? radii[col] : 6,far:false,seed:43+col*19,start:0,end:48)
            WoodlandGroves.drawTree(g,tree:tree,ground:0)
            return g.image()
        }
    }

    private static func extras() -> CGImage {
        let art = AtlasArt(), plain = LandmarkAppearance(stage: 1, base: nil, accents: [])
        var sprites: [CGImage] = []
        for v in 0..<VillageLayout.houseVariantCount { for tall in [false, true] { sprites.append(art.image(for: .house(variant: v, tall: tall), landmark: plain)) } }
        for v in 0..<3 { sprites.append(art.image(for: .tree(variant: v), landmark: plain)) }
        for n in 0..<ArtSpec.shirtCount { sprites += art.villagerFrames(shirt: n) }
        for c in Category.allCases { sprites += [art.fileImage(c, bundle: false), art.fileImage(c, bundle: true)] }
        for r in RelicCatalog.all { sprites.append(art.image(for: .relic(id: r.id), landmark: plain)) }
        sprites.append(art.image(for: .relic(id: "unknown"), landmark: plain))
        let columns = 12
        return sheet(columns: columns, rows: (sprites.count + columns - 1) / columns, cell: (36, 44), scale: 5) { column, row in
            let i = row * columns + column
            return i < sprites.count ? sprites[i] : nil
        }
    }

    /// The landmark must tower over every research building, even one that is a level ahead.
    private static func checkLandmarkSizes() {
        let art = AtlasArt()
        for stage in 1...8 {
            let bases: [Category?] = stage == 1 ? [nil] : Category.allCases
            for base in bases {
                let hall = art.image(for: .landmark, landmark: LandmarkAppearance(stage: stage, base: base, accents: []))
                for c in Category.allCases {
                    let b = art.image(for: .building(c, level: min(8, stage + 1)), landmark: LandmarkAppearance(stage: 1, base: nil, accents: []))
                    let sizes = "\(hall.width)x\(hall.height) vs \(b.width)x\(b.height)"
                    if hall.width <= b.width || hall.height <= b.height || hall.width * hall.height * 10 < b.width * b.height * 15 {
                        print("landmark too small: stage \(stage) \(base?.rawValue ?? "plain") \(sizes) \(c.rawValue)")
                    }
                    if b.width > 48 || b.height > 64 { print("building too big: \(c.rawValue) \(b.width)x\(b.height)") }
                }
            }
        }
        print("size check done")
    }

    private static func save(_ image: CGImage, _ path: String) {
        let url = URL(fileURLWithPath: path)
        guard let out = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            print("cannot write \(path)"); return
        }
        CGImageDestinationAddImage(out, image, nil)
        print(CGImageDestinationFinalize(out) ? "wrote \(path)" : "cannot write \(path)")
    }
}
#endif
