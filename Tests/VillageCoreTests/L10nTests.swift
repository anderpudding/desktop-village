import Testing
@testable import VillageCore

private typealias Category = VillageCore.Category

private func hasHangul(_ s: String) -> Bool {
    s.unicodeScalars.contains { (0xAC00...0xD7A3).contains($0.value) || (0x3131...0x318E).contains($0.value) }
}

/// "%@" and "%2$@" alike, by the argument they stand for.
private func arguments(_ s: String) -> [Int] {
    var found: [Int] = [], next = 1
    var rest = Substring(s)
    while let percent = rest.firstIndex(of: "%") {
        rest = rest[rest.index(after: percent)...]
        let digits = rest.prefix { $0.isNumber }
        if let n = Int(digits), rest.dropFirst(digits.count).hasPrefix("$@") {
            found.append(n)
        } else if rest.hasPrefix("@") {
            found.append(next)
            next += 1
        } else {
            found.append(-1)   // anything else would crash or print nonsense
        }
    }
    return found.sorted()
}

@Suite struct L10nTests {
    @Test(arguments: [
        (["ko-KR"], Language.ko), (["ko", "en"], .ko),
        (["en"], .en), (["en-US", "ko-KR"], .en), (["en_GB"], .en), (["EN-ca"], .en),
        (["ja-JP", "en-US", "ko"], .en), (["ja-JP", "ko-KR", "en"], .ko), (["KO_kr"], .ko),
        (["ja-JP"], .en), (["kok", "ko"], .ko), (["enm"], .en), ([""], .en), ([], .en),
    ])
    func languageIsTheFirstOneTheAppSpeaks(preferred: [String], expected: Language) {
        #expect(Language.preferred(from: preferred) == expected)
    }

    @Test(arguments: L10n.Key.allCases)
    func everyStringExistsInBothLanguages(key: L10n.Key) {
        let ko = L10n.t(key, in: .ko), en = L10n.t(key, in: .en)
        #expect(!ko.isEmpty && !en.isEmpty)
        #expect(!hasHangul(en), "Korean in the English text")
        #expect(arguments(ko) == arguments(en))
        #expect(!arguments(ko).contains(-1))
    }

    @Test(arguments: L10n.Key.allCases)
    func nothingStillSaysTheOldName(key: L10n.Key) {
        for language in [Language.ko, .en] {
            let text = L10n.t(key, in: language)
            for old in ["DesktopVillage", "Desktop Village", "바탕화면 마을"] { #expect(!text.contains(old)) }
        }
    }

    @Test func theAppHasOneNameInBothLanguages() {
        #expect(L10n.t(.appName, in: .ko) == "Tucktown")
        #expect(L10n.t(.appName, in: .en) == "Tucktown")
    }

    @Test func argumentsGoWhereEachLanguageWantsThem() {
        #expect(L10n.t(.relicsFound, "3", "30", in: .ko) == "30개 중 3개를 찾았어요")
        #expect(L10n.t(.relicsFound, "3", "30", in: .en) == "Found 3 of 30")
    }

    @Test func everyNameExistsInBothLanguages() {
        func check(_ name: (Language) -> String) {
            #expect(hasHangul(name(.ko)))
            #expect(!name(.en).isEmpty && !hasHangul(name(.en)))
        }
        for c in Category.allCases { check(c.name(in:)) }
        for p in SkyPhase.allCases { check(p.name(in:)) }
        for d in DockPlacement.allCases { check(d.name(in:)) }
        for g in RelicGrade.allCases { check(g.name(in:)) }
        for r in RegionID.allCases { check(r.name(in:)) }
    }

    @Test func namesAreTheAgreedOnes() {
        #expect(Category.allCases.map { $0.name(in: .ko) }
            == ["미술 연구", "역사 연구", "음악 연구", "기술 연구", "교역 연구", "신비 연구"])
        #expect(DockPlacement.allCases.map { $0.name(in: .ko) } == ["자동", "Dock 위", "화면 맨 아래"])
        #expect(SkyPhase.allCases.map { $0.name(in: .ko) } == ["새벽", "낮", "노을", "밤"])
        #expect(RelicGrade.allCases.map { $0.name(in: .ko) } == ["일반", "희귀", "영웅", "전설"])
    }

    @Test func eightVillageStages() {
        #expect(L10n.villageStages(in: .ko)
            == ["야영지", "작은 마을", "마을", "큰 마을", "읍내", "도시", "큰 도시", "수도"])
        let en = L10n.villageStages(in: .en)
        #expect(en.count == 8 && Set(en).count == 8)
        #expect(Progression.villageThresholds.count == 8)
        #expect(L10n.villageStage(1, in: .ko) == "야영지")
        #expect(L10n.villageStage(8, in: .ko) == "수도")
        #expect(L10n.villageStage(0, in: .ko) == "야영지")
        #expect(L10n.villageStage(99, in: .ko) == "수도")
    }

    @Test func relicsSpeakBothLanguages() {
        for relic in RelicCatalog.all {
            #expect(relic.name(in: .ko) == relic.nameKo && relic.name(in: .en) == relic.nameEn)
            #expect(relic.description(in: .ko) == relic.descKo && relic.description(in: .en) == relic.descEn)
        }
    }

    /// Sentences are friendly (해요체); only what is said about the user's data is formal (합니다체).
    @Test func koreanKeepsItsTone() {
        let formal: Set<L10n.Key> = [.guideSeesFiles, .guideSeesNames, .guideNeverContents, .guideNeverNames,
                                     .guideNeverNetwork, .guideNeverNetworkButUpdates]
        for key in L10n.Key.allCases {
            let text = L10n.t(key, in: .ko)
            #expect(text.contains("니다") == formal.contains(key), "\(key): \(text)")
        }
        for relic in RelicCatalog.all {
            #expect(relic.descKo.hasSuffix("요.") || relic.descKo.hasSuffix("요?"), "\(relic.descKo)")
        }
    }
}
