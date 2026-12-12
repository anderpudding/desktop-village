import CoreGraphics

/// Whole-pixel tiny figures, composed from hair, cloth and held-prop parts.
/// The feet, file anchor and canvas never bob between poses.
enum ResidentPose: Int, CaseIterable {
    case idle, blink, look, read, turnPage, tend, liftSprig
    case walkA, passing, walkB
    case carryA, carryPassing, carryB
    case pullA, pullPassing, pullB
    case greet, talk, nod
    case doorTurn, doorBack, doorHalf, doorSliver

    var gait: Int {
        switch self {
        case .walkA,.carryA,.pullA: return -1
        case .walkB,.carryB,.pullB: return 1
        default: return 0
        }
    }
    var carrying: Bool { [.carryA,.carryPassing,.carryB].contains(self) }
    var pulling: Bool { [.pullA,.pullPassing,.pullB].contains(self) }
}

final class ResidentArt {
    static let styleCount = 12
    static let width = 7, height = 11
    private struct Clothes {
        let top: RGB, light: RGB, lower: RGB, hair: RGB, skin: RGB, accent: RGB
        let cut: Int
    }
    private static let wardrobe: [Clothes] = [
        .init(top:0x68745a,light:0x87916e,lower:0x424c43,hair:0x5b4436,skin:0xd8b18c,accent:0xb6a272,cut:0), // brim / apron
        .init(top:0x79687e,light:0x9a839c,lower:0x4d4956,hair:0x403b3b,skin:0xc38d68,accent:0xc4b899,cut:1), // bun / scarf
        .init(top:0x9b7d58,light:0xb49a70,lower:0x4c5350,hair:0x654b3b,skin:0xe1bd98,accent:0x685444,cut:2), // cap / vest
        .init(top:0x6d8779,light:0x90a18c,lower:0x505b50,hair:0x5c4138,skin:0x9b694d,accent:0xc5b99b,cut:3), // apron / braid
        .init(top:0x876568,light:0xa77e7b,lower:0x504950,hair:0x3c373c,skin:0xd8b18c,accent:0xc8b393,cut:4), // beret / collar
        .init(top:0x9a7562,light:0xb38d72,lower:0x55534b,hair:0x695343,skin:0xc38d68,accent:0x6e5741,cut:5), // coat / bag
        .init(top:0x5f7e7d,light:0x81968e,lower:0x474d4d,hair:0x443d38,skin:0xe1bd98,accent:0xae9a70,cut:6), // field coat / brim
        .init(top:0x646b70,light:0x828c8c,lower:0x48484b,hair:0xb6b2a2,skin:0x9b694d,accent:0xb39b65,cut:7), // silver hair / scarf
        .init(top:0xb4a88d,light:0xcfc1a2,lower:0x696559,hair:0x6a4938,skin:0xd8b18c,accent:0xd1c6ac,cut:8), // soft cap / apron
        .init(top:0x697e90,light:0x8a9cab,lower:0x46596b,hair:0x463c34,skin:0xc38d68,accent:0xbba98b,cut:9), // overalls
        .init(top:0x857183,light:0xa28b9e,lower:0x655162,hair:0x85634a,skin:0xe1bd98,accent:0xc6b794,cut:10), // skirt / braid
        .init(top:0x788775,light:0x9ca58c,lower:0x55574a,hair:0x4b4038,skin:0x9b694d,accent:0xb29b73,cut:11), // vest / satchel
    ]
    private var cache: [Int:CGImage] = [:]

    func image(style: Int, pose: ResidentPose) -> CGImage {
        let n = (style % Self.styleCount + Self.styleCount) % Self.styleCount
        let key = n * ResidentPose.allCases.count + pose.rawValue
        if let image = cache[key] { return image }
        let c = Self.wardrobe[n], g = PixelCanvas(width:Self.width,height:Self.height)
        let shoe: RGB = 0x45453f
        if [.doorTurn,.doorBack,.doorHalf,.doorSliver].contains(pose) {
            let turn = pose == .doorTurn
            g.set(2,0,shoe);g.set(4,0,shoe)
            g.rect(2,1,1,turn ? 2 : 1,c.lower);g.rect(4,1,1,turn ? 2 : 1,c.lower)
            g.rect(2,turn ? 3 : 2,3,turn ? 3 : 2,c.top)
            g.rect(4,turn ? 3 : 2,1,2,c.light)
            if turn { g.set(1,4,c.skin);g.set(5,4,c.skin) }
            g.rect(2,turn ? 6 : 4,3,turn ? 3 : 2,c.hair)
            if [0,2,4,6,8].contains(c.cut) { g.rect(2,turn ? 8 : 5,3,1,c.accent) }
            if c.cut == 9 { g.rect(2,turn ? 3 : 2,3,1,c.lower) }
            if [0,3,8].contains(c.cut) { g.set(3,turn ? 3 : 2,c.accent) }
            if pose == .doorHalf || pose == .doorSliver {
                let visible = PixelCanvas(width:7,height:11)
                for y in 0..<6 { for x in 3...(pose == .doorSliver ? 3 : 4) {
                    if let color = g.color(x,y) { visible.set(x,y,color) }
                } }
                // A central heel stays at the threshold while the jamb covers the far foot.
                visible.set(3,0,shoe)
                visible.set(3,1,c.lower)
                let image=visible.image();cache[key]=image;return image
            }
            let image=g.image();cache[key]=image;return image
        }
        // Contact / passing / opposite contact, feet always at y=0.
        g.rect(2,1,1,2,c.lower); g.rect(4,1,1,2,c.lower)
        if pose.gait < 0 {
            g.set(1,0,shoe); g.set(2,1,c.lower); g.set(5,0,shoe); g.set(4,0,shoe)
        } else if pose.gait > 0 {
            g.set(2,0,shoe); g.set(4,1,c.lower); g.set(5,1,shoe); g.set(3,0,shoe)
        } else { g.set(2,0,shoe); g.set(4,0,shoe) }
        g.rect(2,3,3,3,c.top); g.rect(4,4,1,2,c.light)
        if [5,6].contains(c.cut) { g.rect(1,2,4,2,c.top);g.set(4,2,c.light) }
        if c.cut == 10 { g.rect(1,2,5,2,c.top);g.rect(2,1,3,1,c.lower) }
        if [0,3,8].contains(c.cut) { g.rect(3,3,2,2,c.accent);g.set(3,5,c.accent) }
        if [2,11].contains(c.cut) { g.rect(3,3,1,3,c.accent) }
        if c.cut == 9 { g.rect(2,3,3,1,c.lower);g.set(2,5,c.lower);g.set(4,5,c.lower) }
        // Near and far sleeves; a loaded arm never swings through its cargo.
        g.set(1,5,c.top); g.set(5,5,c.light)
        if pose.carrying {
            g.rect(1,6,1,4,c.skin); g.rect(5,6,1,4,c.skin);g.set(2,10,c.skin);g.set(4,10,c.skin)
        } else if pose.pulling {
            g.rect(0,4,2,1,c.skin);g.set(1,5,c.top);g.set(5,4,c.skin)
        } else {
            g.set(1,pose.gait > 0 ? 3 : 4,c.skin)
            if pose != .greet && pose != .talk { g.set(5,pose.gait < 0 ? 3 : 4,c.skin) }
        }
        // Compact profile with clear face/hair separation, not a dark outline.
        let head = pose == .nod ? -1 : 0
        g.rect(2,6+head,3,3,c.skin);g.rect(2,8+head,3,2,c.hair);g.set(2,7+head,c.hair)
        g.set(pose == .look ? 3 : 4,7+head,pose == .blink ? shade(c.skin,0.8) : 0x4c463e)
        if [1,3].contains(c.cut) { g.rect(1,8+head,1,2,c.hair) }
        if [3,10].contains(c.cut) { g.rect(1,5+head,1,3,c.hair) }
        switch c.cut {
        case 0,6: g.rect(1,9+head,5,1,c.accent);g.rect(2,10+head,3,1,c.accent)
        case 2: g.rect(2,9+head,4,1,c.top);g.set(5,8+head,c.top)
        case 4: g.rect(1,9+head,4,1,c.top);g.set(2,10+head,c.top)
        case 8: g.rect(2,9+head,3,2,c.accent);g.set(1,9+head,c.accent)
        default: break
        }
        if [1,4,7].contains(c.cut) { g.rect(2,6+head,3,1,c.accent);if c.cut == 7 {g.rect(2,4,1,2,c.accent)} }
        if [2,5,11].contains(c.cut) { g.set(2,5,c.accent);g.set(3,4,c.accent);g.rect(1,2,2,2,c.accent) }
        // Raised hands sit outside the hat brim and touch the file at its y=11 anchor.
        if pose.carrying { g.rect(1,6,1,5,c.skin);g.rect(5,6,1,5,c.skin) }
        if pose == .read || pose == .turnPage {
            g.rect(4,3,3,2,0x776650);g.rect(4,4,pose == .read ? 2 : 3,1,0xcabc9d)
            g.set(3,4,c.skin);g.set(6,3,c.skin)
        }
        if pose == .tend || pose == .liftSprig {
            let y = pose == .tend ? 3 : 4
            g.set(5,y,c.skin);g.set(6,y,0x526d4e);g.set(5,y+1,0x829064);g.set(6,y+2,0x829064)
        }
        if pose == .greet { g.set(5,6,c.light);g.rect(6,6,1,2,c.skin) }
        if pose == .talk { g.set(5,4,c.light);g.set(6,5,c.skin) }
        let image = g.image(); cache[key] = image; return image
    }
}
