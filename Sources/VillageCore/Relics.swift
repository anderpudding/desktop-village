import Foundation

public enum RelicGrade: Int, Codable, CaseIterable, Comparable, Sendable {
    case common, rare, epic, legendary

    public static func < (a: RelicGrade, b: RelicGrade) -> Bool { a.rawValue < b.rawValue }
}

public struct RelicContext {
    /// nil means the batch-level context.
    public var item: DeletedItem?
    public var batchSize: Int
    public var deletedAt: Date
    public var calendar: Calendar

    public init(item: DeletedItem?, batchSize: Int, deletedAt: Date, calendar: Calendar) {
        self.item = item
        self.batchSize = batchSize
        self.deletedAt = deletedAt
        self.calendar = calendar
    }
}

public struct Relic: Identifiable, Sendable {
    public let id: String
    public let grade: RelicGrade
    /// Probability per matching file: each item context that satisfies `condition` gets its own
    /// roll (and the batch context one roll), so N files match with N chances.
    public let chance: Double
    public let nameKo: String
    public let nameEn: String
    public let descKo: String
    public let descEn: String
    public let isGrantedOnly: Bool
    public let condition: @Sendable (RelicContext) -> Bool

    public init(id: String, grade: RelicGrade, chance: Double,
                nameKo: String, nameEn: String, descKo: String, descEn: String,
                isGrantedOnly: Bool = false,
                condition: @escaping @Sendable (RelicContext) -> Bool) {
        self.id = id
        self.grade = grade
        self.chance = chance
        self.nameKo = nameKo
        self.nameEn = nameEn
        self.descKo = descKo
        self.descEn = descEn
        self.isGrantedOnly = isGrantedOnly
        self.condition = condition
    }
}

// MARK: - Condition helpers (metadata only; file names are never used)

private enum C {
    static let gib: Int64 = 1_073_741_824
    static let mib: Int64 = 1_048_576
    static let year: TimeInterval = 365.25 * 86_400

    static func item(_ f: @escaping @Sendable (DeletedItem) -> Bool) -> @Sendable (RelicContext) -> Bool {
        { ctx in ctx.item.map(f) ?? false }
    }

    static func ext(_ exts: Set<String>) -> @Sendable (RelicContext) -> Bool {
        item { exts.contains($0.ext.lowercased()) }
    }

    static func extAndSize(_ exts: Set<String>, atLeast size: Int64) -> @Sendable (RelicContext) -> Bool {
        item { exts.contains($0.ext.lowercased()) && $0.sizeBytes >= size }
    }

    /// Item present and the time-based predicate holds for its deletion time.
    static func when(_ f: @escaping @Sendable (DateComponents) -> Bool,
                     components: Set<Calendar.Component> = [.weekday, .hour, .month, .day]) -> @Sendable (RelicContext) -> Bool {
        { ctx in
            guard ctx.item != nil else { return false }
            return f(ctx.calendar.dateComponents(components, from: ctx.deletedAt))
        }
    }

    /// Age (from deletedAt) of created date, falling back to modified date.
    static func age(_ i: DeletedItem, at deletedAt: Date) -> TimeInterval? {
        (i.createdAt ?? i.modifiedAt).map { deletedAt.timeIntervalSince($0) }
    }
}

public enum RelicCatalog {
    public static let expeditionSupplyID = "expedition_supplies"

    public static func relic(id: String) -> Relic? {
        all.first { $0.id == id }
    }

    public static let all: [Relic] = [
        // MARK: Pinned
        Relic(id: "ancient_scroll", grade: .rare, chance: 0.25,
              nameKo: "고대의 두루마리", nameEn: "Ancient Scroll",
              descKo: "5년도 더 전에 만들어진 파일이 마을 도서관에 말없이 걸렸어요.",
              descEn: "A file made more than five years ago now hangs quietly in the village library.",
              condition: { ctx in
                  guard let i = ctx.item, let age = C.age(i, at: ctx.deletedAt) else { return false }
                  return age > 5 * C.year
              }),
        Relic(id: "giants_burden", grade: .rare, chance: 0.3,
              nameKo: "거인의 짐", nameEn: "Giant's Burden",
              descKo: "1GB가 넘는 짐을 거인이 끙끙대며 마을까지 날라 왔어요.",
              descEn: "A giant huffed and puffed to carry a load over 1 GB into the village.",
              condition: C.item { $0.sizeBytes >= C.gib }),
        Relic(id: "endless_manuscript", grade: .epic, chance: 0.5,
              nameKo: "끝나지 않는 원고", nameEn: "Endless Manuscript",
              descKo: "'최종'이 두 번 이상 붙은 원고예요. 정말 이게 마지막일까요?",
              descEn: "A manuscript marked \"final\" more than once. Is this really the last one?",
              condition: C.item { $0.nameFlags.finalCount >= 2 }),
        Relic(id: "empty_box", grade: .common, chance: 0.5,
              nameKo: "빈 상자", nameEn: "Empty Box",
              descKo: "열어 보니 아무것도 없는 0바이트짜리 상자예요.",
              descEn: "A zero-byte box. Nothing inside, but it's a nice box.",
              condition: C.item { $0.sizeBytes == 0 && !$0.isDirectory }),
        Relic(id: "new_year_bell", grade: .legendary, chance: 1.0,
              nameKo: "새해의 종", nameEn: "New Year Bell",
              descKo: "새해 첫 시간에 울린 종소리가 온 마을에 퍼졌어요.",
              descEn: "A bell rung in the first hour of the new year echoes across the village.",
              condition: { ctx in
                  let c = ctx.calendar.dateComponents([.month, .day, .hour], from: ctx.deletedAt)
                  return c.month == 1 && c.day == 1 && c.hour == 0
              }),
        Relic(id: "great_cleanup", grade: .epic, chance: 1.0,
              nameKo: "대청소 기념비", nameEn: "Great Cleanup Monument",
              descKo: "한꺼번에 100개가 넘게 치운 날을 기리는 기념비예요.",
              descEn: "A monument to the day more than 100 things were tidied at once.",
              condition: { ctx in ctx.item == nil && ctx.batchSize > 100 }),
        Relic(id: expeditionSupplyID, grade: .rare, chance: 1.0,
              nameKo: "원정대의 보급 상자", nameEn: "Expedition Supply Crate",
              descKo: "원정에서 돌아온 대원들이 마을에 남기고 간 보급 상자예요.",
              descEn: "A supply crate left in the village by returning expedition members.",
              isGrantedOnly: true,
              condition: { _ in false }),

        // MARK: Common (13)
        Relic(id: "screenshot_shell", grade: .common, chance: 0.3,
              nameKo: "스크린샷 조개껍데기", nameEn: "Screenshot Seashell",
              descKo: "찰칵, 한순간을 담아 둔 조개껍데기가 해변에 밀려왔어요.",
              descEn: "A seashell that captured a single moment washed up on the shore.",
              condition: C.item { $0.nameFlags.isScreenshot }),
        Relic(id: "untitled_pebble", grade: .common, chance: 0.3,
              nameKo: "이름 없는 조약돌", nameEn: "Untitled Pebble",
              descKo: "아직 이름을 얻지 못한 조약돌이에요. 마을 개울가에 놓아 두었어요.",
              descEn: "A pebble that never got a name. It rests by the village creek.",
              condition: C.item { $0.nameFlags.isUntitled }),
        Relic(id: "twin_mirror", grade: .common, chance: 0.3,
              nameKo: "쌍둥이 거울", nameEn: "Twin Mirror",
              descKo: "복사본이 비친 거울이에요. 어느 쪽이 진짜일까요?",
              descEn: "A mirror reflecting a copy. Which one is the original?",
              condition: C.item { $0.nameFlags.hasCopyMarker }),
        Relic(id: "tiny_seed", grade: .common, chance: 0.3,
              nameKo: "작디작은 씨앗", nameEn: "Tiny Seed",
              descKo: "겨우 몇 바이트짜리 씨앗이 마을 화단에 심겼어요.",
              descEn: "A seed of just a few bytes was planted in the village flowerbed.",
              condition: C.item { !$0.isDirectory && (1...4).contains($0.sizeBytes) }),
        Relic(id: "midnight_lantern", grade: .common, chance: 0.3,
              nameKo: "한밤의 등불", nameEn: "Midnight Lantern",
              descKo: "모두가 잠든 새벽, 홀로 깨어 켜 둔 등불이에요.",
              descEn: "A lantern lit by someone still awake while everyone else sleeps.",
              condition: C.when { ($0.hour ?? -1) >= 1 && ($0.hour ?? 99) < 4 }),
        Relic(id: "dawn_dew", grade: .common, chance: 0.3,
              nameKo: "새벽 이슬", nameEn: "Dawn Dew",
              descKo: "이른 아침, 풀잎 끝에 맺힌 이슬 한 방울이에요.",
              descEn: "A drop of dew clinging to a blade of grass in the early morning.",
              condition: C.when { ($0.hour ?? -1) >= 5 && ($0.hour ?? 99) < 7 }),
        Relic(id: "sunday_picnic", grade: .common, chance: 0.25,
              nameKo: "일요일의 소풍 바구니", nameEn: "Sunday Picnic Basket",
              descKo: "느긋한 일요일, 잔디밭에 두고 간 소풍 바구니예요.",
              descEn: "A picnic basket left on the lawn on a lazy Sunday.",
              condition: C.when { $0.weekday == 1 }),
        Relic(id: "monday_mug", grade: .common, chance: 0.25,
              nameKo: "월요일의 머그컵", nameEn: "Monday Mug",
              descKo: "월요일 아침을 버티게 해 준 따뜻한 머그컵이에요.",
              descEn: "A warm mug that got everyone through Monday morning.",
              condition: C.when { $0.weekday == 2 }),
        Relic(id: "payday_coin", grade: .common, chance: 0.25,
              nameKo: "월급날의 금화", nameEn: "Payday Coin",
              descKo: "25일, 반짝이는 금화가 주머니에서 굴러 나왔어요.",
              descEn: "On the 25th, a shiny gold coin rolled out of a pocket.",
              condition: C.when { $0.day == 25 }),
        Relic(id: "paper_boat", grade: .common, chance: 0.3,
              nameKo: "종이배", nameEn: "Paper Boat",
              descKo: "PDF 한 장을 접어 만든 종이배가 연못에 떴어요.",
              descEn: "A paper boat folded from a PDF sails across the pond.",
              condition: C.ext(["pdf"])),
        Relic(id: "polaroid_frame", grade: .common, chance: 0.3,
              nameKo: "폴라로이드 액자", nameEn: "Polaroid Frame",
              descKo: "HEIC 사진 한 장이 마을 벽에 걸렸어요.",
              descEn: "A HEIC photo now hangs on the village wall.",
              condition: C.ext(["heic", "heif"])),
        Relic(id: "cassette_tape", grade: .common, chance: 0.3,
              nameKo: "낡은 카세트테이프", nameEn: "Old Cassette Tape",
              descKo: "지직거리는 오래된 노래가 마을 광장에 흘러요.",
              descEn: "A crackly old song drifts through the village square.",
              condition: C.ext(["mp3", "m4a", "wav", "flac"])),
        Relic(id: "dust_bunny", grade: .common, chance: 0.3,
              nameKo: "먼지 토끼", nameEn: "Dust Bunny",
              descKo: "임시 파일 구석에서 폴폴 튀어나온 먼지 토끼예요.",
              descEn: "A dust bunny hopped out of a corner of the temp files.",
              condition: C.ext(["tmp", "log", "bak", "cache"])),

        // MARK: Rare (6)
        Relic(id: "last_word_quill", grade: .rare, chance: 0.2,
              nameKo: "마지막 한 줄의 깃펜", nameEn: "Quill of the Last Line",
              descKo: "'최종'이라 적힌 원고에 마지막으로 쓰인 깃펜이에요.",
              descEn: "The quill that wrote the last line on a manuscript marked \"final\".",
              condition: C.item { $0.nameFlags.finalCount == 1 }),
        Relic(id: "faded_album", grade: .rare, chance: 0.3,
              nameKo: "빛바랜 사진첩", nameEn: "Faded Photo Album",
              descKo: "10년도 더 된 사진들이 담긴 빛바랜 사진첩이에요.",
              descEn: "A faded album full of photos older than ten years.",
              condition: { ctx in
                  guard let i = ctx.item, C.ext(["jpg", "jpeg", "png", "heic", "gif", "tiff", "bmp"])(ctx),
                        let age = C.age(i, at: ctx.deletedAt) else { return false }
                  return age > 10 * C.year
              }),
        Relic(id: "treasure_chest", grade: .rare, chance: 0.3,
              nameKo: "묵직한 보물 상자", nameEn: "Heavy Treasure Chest",
              descKo: "500MB가 넘는 꾸러미가 단단한 자물쇠와 함께 도착했어요.",
              descEn: "A bundle over 500 MB arrived in a sturdy locked chest.",
              condition: C.extAndSize(["zip", "dmg", "pkg", "rar", "7z", "iso"], atLeast: 500 * C.mib)),
        Relic(id: "hoarders_wagon", grade: .rare, chance: 0.3,
              nameKo: "수집가의 수레", nameEn: "Collector's Wagon",
              descKo: "100MB가 넘는 폴더를 가득 실은 수레가 덜컹덜컹 들어와요.",
              descEn: "A wagon piled with a 100 MB-plus folder rattles into town.",
              condition: C.item { $0.isDirectory && $0.sizeBytes >= 100 * C.mib }),
        Relic(id: "moonlit_festival", grade: .rare, chance: 0.3,
              nameKo: "달빛 축제의 가면", nameEn: "Moonlit Festival Mask",
              descKo: "토요일 한밤, 달빛 아래 축제에서 쓰던 가면이에요.",
              descEn: "A mask worn at the moonlit festival on a Saturday night.",
              condition: C.when { $0.weekday == 7 && ($0.hour ?? 99) < 4 }),
        Relic(id: "time_capsule", grade: .rare, chance: 0.3,
              nameKo: "타임캡슐", nameEn: "Time Capsule",
              descKo: "만든 뒤 3년 넘게 고쳐 써 온 파일이 캡슐에 담겼어요.",
              descEn: "A file revised for over three years since creation was sealed in a capsule.",
              condition: C.item { i in
                  guard let c = i.createdAt, let m = i.modifiedAt else { return false }
                  return m.timeIntervalSince(c) > 3 * C.year
              }),

        // MARK: Epic (3)
        Relic(id: "dragons_hoard", grade: .epic, chance: 0.5,
              nameKo: "용의 보물더미", nameEn: "Dragon's Hoard",
              descKo: "10GB가 넘는 보물더미 위에서 용이 하품을 했어요.",
              descEn: "A dragon yawns atop a hoard larger than 10 GB.",
              condition: C.item { $0.sizeBytes >= 10 * C.gib }),
        Relic(id: "leap_day_star", grade: .epic, chance: 0.5,
              nameKo: "윤일의 별", nameEn: "Leap Day Star",
              descKo: "4년에 한 번, 2월 29일에만 뜨는 별이에요.",
              descEn: "A star that appears only once every four years, on February 29.",
              condition: C.when { $0.month == 2 && $0.day == 29 }),
        Relic(id: "christmas_stocking", grade: .epic, chance: 0.5,
              nameKo: "크리스마스 양말", nameEn: "Christmas Stocking",
              descKo: "12월 25일 아침, 벽난로 곁에서 발견된 선물 양말이에요.",
              descEn: "A gift-filled stocking found by the fireplace on the morning of December 25.",
              condition: C.when { $0.month == 12 && $0.day == 25 }),

        // MARK: Legendary (1)
        Relic(id: "friday_13th_phantom", grade: .legendary, chance: 0.5,
              nameKo: "13일의 금요일 유령", nameEn: "Phantom of Friday the 13th",
              descKo: "13일의 금요일에만 모습을 드러내는 수줍은 유령이에요.",
              descEn: "A shy phantom that shows itself only on Friday the 13th.",
              condition: C.when { $0.weekday == 6 && $0.day == 13 }),
    ]
}

public struct RelicFind: Equatable, Sendable {
    public var id: String
    public var category: Category      // whose study brings it to light

    public init(id: String, category: Category) {
        self.id = id
        self.category = category
    }
}

public enum RelicRoller {
    /// `chance` is a per-file probability: every satisfied item context rolls independently, plus one
    /// roll for the batch context, so deleting files together has the same odds as one by one.
    /// Evaluates every eligible relic against each item context and one batch context;
    /// each satisfied context rolls `chance`. Returns at most one find (highest grade wins;
    /// ties go to catalog order). Already-found and granted-only relics are skipped.
    /// Its category is the winning file's; a batch-context win takes the batch's most common one
    /// (ties go to declaration order).
    public static func roll(batch: DeletionBatch, alreadyFound: Set<String>, calendar: Calendar,
                            rng: inout some RandomNumberGenerator) -> RelicFind? {
        let size = batch.items.count
        var contexts = batch.items.map {
            RelicContext(item: $0, batchSize: size, deletedAt: $0.receivedAt ?? batch.startedAt, calendar: calendar)
        }
        contexts.append(RelicContext(item: nil, batchSize: size, deletedAt: batch.startedAt, calendar: calendar))

        var best: (relic: Relic, category: Category?)?
        for relic in RelicCatalog.all where !relic.isGrantedOnly && !alreadyFound.contains(relic.id) {
            for ctx in contexts where relic.condition(ctx) {
                guard Double.random(in: 0..<1, using: &rng) < relic.chance else { continue }
                if best == nil || relic.grade > best!.relic.grade { best = (relic, ctx.item?.category) }
                break
            }
        }
        return best.map { RelicFind(id: $0.relic.id, category: $0.category ?? largestCategory(of: batch)) }
    }

    private static func largestCategory(of batch: DeletionBatch) -> Category {
        let counts = Dictionary(batch.items.map { ($0.category, 1) }, uniquingKeysWith: +)
        // max(by:) keeps the first of equals.
        return Category.allCases.max { counts[$0, default: 0] < counts[$1, default: 0] }!
    }
}
