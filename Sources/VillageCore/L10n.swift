import Foundation

public enum Language: Sendable {
    case ko, en

    /// The first one the app speaks in the list of languages the user prefers, or else English.
    public static func preferred(from languages: [String]) -> Language {
        for language in languages {
            switch language.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" }).first {
            case "ko": return .ko
            case "en": return .en
            default: continue
            }
        }
        return .en
    }
}

/// Everything the app says, in Korean and English. (Relics carry their own names.)
public enum L10n {
    /// Fixed for as long as the app runs, like the system's own language.
    #if DEBUG
    nonisolated(unsafe) public static var language = preferred   // but pictures of the windows are made in both
    #else
    public static let language = preferred
    #endif

    private static var preferred: Language { Language.preferred(from: Locale.preferredLanguages) }

    /// `arguments` fill the "%@" in order, or the "%1$@" by number.
    public static func t(_ key: Key, _ arguments: String..., in language: Language = L10n.language) -> String {
        let text = pick(key.text, language)
        return arguments.isEmpty ? text : String(format: text, arguments: arguments)
    }

    /// The eight stages of a village, first to last.
    public static func villageStages(in language: Language = L10n.language) -> [String] {
        switch language {
        case .ko: ["야영지", "작은 마을", "마을", "큰 마을", "읍내", "도시", "큰 도시", "수도"]
        case .en: ["Camp", "Hamlet", "Village", "Large Village", "Town", "City", "Great City", "Capital"]
        }
    }

    /// The name of a village of `level`, which starts at 1.
    public static func villageStage(_ level: Int, in language: Language = L10n.language) -> String {
        let stages = villageStages(in: language)
        return stages[min(max(level, 1), stages.count) - 1]
    }

    fileprivate static func pick(_ text: (ko: String, en: String), _ language: Language) -> String {
        language == .ko ? text.ko : text.en
    }

    public enum Key: String, CaseIterable, Sendable {
        case appName
        // Status
        case level, point, points, toNextStage, toNextLevel, topLevel, expeditionWaiting, pausedNote
        case studyingSoon, studyingMinutes, studyingHours, studyingHoursMinutes
        // Status menu
        case observerHint, relicBookItem, newRelics, settingsItem, checkForUpdates, getUpdate, quit
        // In the wrong folder
        case moveTitle, moveText, moveOpenAnyway
        // A save that could not be loaded
        case saveTroubleTitle, saveSetAsideGame, saveSetAsideSettings, saveUnreadableGame, saveUnreadableSettings
        case saveShowFile, saveOK
        // Main menu, for its keyboard shortcuts
        case editMenu, undo, redo, cut, copy, paste, selectAll, windowMenu, minimize, closeWindow
        // Settings
        case settings, lookSection, dockPlacement, dockPlacementNote, sky, skyAuto
        case screensSection, screensNote, screenVillage, screenSkyOnly, screenOff
        case behaviourSection, pause, pauseNote, launchAtLogin, launchNeedsApproval, openLoginItems, launchFailed
        case wallpaperSection, wallpaperSync, wallpaperSyncNote, wallpaperByHand, wallpaperRestorable
        case wallpaperEveryDisplay, wallpaperUnplugged, wallpaperKeepsMatching, wallpaperStopped, wallpaperReview, wallpaperUnreadable
        case restoreWallpaper, restoreNote, restoreByHandTitle, restoreByHandText, restoreByHandLater, openWallpaperSettings
        case wallpaperQuestion, wallpaperQuestionRestore, wallpaperMatch, wallpaperKeep, wallpaperDontRestore
        case accessSection, accessOn, accessPaused, accessOff, guideAgain
        // Relic book
        case relicBook, relicsFound, relicsNote, relicUnknown, relicNotFoundYet, relicNew, relicsBrowse
        // Guide
        case guideTitle, guideIntro, guideSeesTitle, guideSeesFiles, guideSeesNames
        case guideNeverTitle, guideNeverContents, guideNeverNames, guideNeverNetwork, guideNeverNetworkButUpdates
        case guideAskTitle, guideAskWhy, guideStep1, guideStep2, guideStep3, guideRevealApp, guideReopen
        case guideDoneTitle, guideDoneText, guidePausedText, guideLaunchAtLogin, guideLaunchNote, guideLaterNote
        case guideOpenSettings, guideLater, guideStart, guideClose

        fileprivate var text: (ko: String, en: String) {
            switch self {
            case .appName: ("Tucktown", "Tucktown")

            case .level: ("Lv %@", "Lv %@")
            case .point: ("%@점", "%@ pt")
            case .points: ("%@점", "%@ pts")
            case .toNextStage: ("다음 단계까지 %@이 더 필요해요", "%@ to the next stage")
            case .toNextLevel: ("다음 Lv까지 %@", "%@ to next Lv")
            case .topLevel: ("최고 단계", "Top level")
            case .expeditionWaiting: ("원정대가 길을 찾고 있어요", "The expedition is finding its way")
            case .pausedNote: ("일시정지 중이라 버린 파일을 세지 않아요", "Paused: files you throw away don't count")

            case .studyingSoon: ("연구 중 · 곧 끝나요", "Studying · almost done")
            case .studyingMinutes: ("연구 중 · 약 %@분 남음", "Studying · about %@ min left")
            case .studyingHours: ("연구 중 · 약 %@시간 남음", "Studying · about %@ hr left")
            case .studyingHoursMinutes: ("연구 중 · 약 %1$@시간 %2$@분 남음", "Studying · about %1$@ hr %2$@ min left")

            case .observerHint: ("권한 켜고 마을 키우기…", "Allow Access to Grow Your Village…")
            case .relicBookItem: ("유물 도감…", "Relic Book…")
            case .newRelics: ("새 유물 %@개", "%@ new")
            case .settingsItem: ("설정…", "Settings…")
            case .checkForUpdates: ("업데이트 확인…", "Check for Updates…")
            case .getUpdate: ("새 버전 %@ 받기…", "Get Version %@…")
            case .quit: ("종료", "Quit")

            case .moveTitle: ("응용 프로그램 폴더로 옮겨 주세요", "Please Move Me to Applications")
            case .moveText: (
                "여기에서 열면 휴지통 권한, 자동 시작, 업데이트가 제대로 작동하지 않을 수 있어요.\n\n앱을 종료하고 Tucktown을 응용 프로그램 폴더로 옮긴 다음, 그곳에서 다시 열어 주세요.",
                "Opened from here, access to the Trash, starting at login and updates may not work properly.\n\nQuit, move Tucktown to your Applications folder, and open it from there.")
            case .moveOpenAnyway: ("그래도 열기", "Open Anyway")

            case .saveTroubleTitle: ("저장한 내용을 모두 불러오지 못했어요", "Not Everything That Was Saved Could Be Loaded")
            case .saveSetAsideGame: (
                "저장한 마을 파일이 손상돼서 마을을 새로 시작했어요. 이전 파일은 지우지 않고 \u{201C}%@\u{201D}(이)라는 이름으로 같은 폴더에 남겨 뒀어요.",
                "The saved village was damaged, so a new one has begun. The old file was not deleted: it is in the same folder, named \u{201C}%@\u{201D}.")
            case .saveSetAsideSettings: (
                "저장한 설정 파일이 손상돼서 기본 설정으로 시작했어요. 이전 파일은 지우지 않고 \u{201C}%@\u{201D}(이)라는 이름으로 같은 폴더에 남겨 뒀어요.",
                "The saved settings were damaged, so the app starts with its defaults. The old file was not deleted: it is in the same folder, named \u{201C}%@\u{201D}.")
            case .saveUnreadableGame: (
                "저장한 마을 파일을 열 수 없어요. 앱을 다시 켤 때까지 마을의 변화는 저장되지 않아요. 마을 파일은 그대로 뒀어요. Mac을 재시동한 뒤 앱을 다시 켜 주세요.",
                "The saved village can't be opened, so changes to the village won't be saved until the app is started again. The village file was left as it is. Try restarting your Mac, then open the app again.")
            case .saveUnreadableSettings: (
                "저장한 설정 파일을 열 수 없어서 기본 설정으로 시작했어요. 앱을 다시 켤 때까지 바꾼 설정은 저장되지 않아요. 설정 파일은 그대로 뒀어요. Mac을 재시동한 뒤 앱을 다시 켜 주세요.",
                "The saved settings can't be opened, so the app starts with its defaults. Changes to settings won't be saved until the app is started again. The settings file was left as it is. Try restarting your Mac, then open the app again.")
            case .saveShowFile: ("파일 보기", "Show File")
            case .saveOK: ("확인", "OK")

            case .editMenu: ("편집", "Edit")
            case .undo: ("실행 취소", "Undo")
            case .redo: ("실행 복귀", "Redo")
            case .cut: ("오려두기", "Cut")
            case .copy: ("복사하기", "Copy")
            case .paste: ("붙여넣기", "Paste")
            case .selectAll: ("모두 선택", "Select All")
            case .windowMenu: ("윈도우", "Window")
            case .minimize: ("최소화", "Minimize")
            case .closeWindow: ("닫기", "Close")

            case .settings: ("설정", "Settings")
            case .lookSection: ("마을 모습", "Village")
            case .dockPlacement: ("마을 높이", "Village height")
            case .dockPlacementNote: (
                "자동으로 두면 Dock에 가리지 않게 맞춰요.",
                "Automatic keeps the village clear of the Dock.")
            case .sky: ("하늘", "Sky")
            case .skyAuto: ("자동", "Automatic")
            case .screensSection: ("화면", "Screens")
            case .screensNote: (
                "연결된 화면마다 무엇을 보여 줄지 골라 보세요.",
                "Choose what each connected screen shows.")
            case .screenVillage: ("마을", "Village")
            case .screenSkyOnly: ("하늘만", "Sky only")
            case .screenOff: ("끄기", "Off")
            case .behaviourSection: ("동작", "Behavior")
            case .pause: ("일시정지", "Pause")
            case .pauseNote: (
                "일시정지하는 동안 버린 파일은 세지 않아요. 마을은 그대로 볼 수 있어요.",
                "Files you throw away meanwhile don't count. The village stays on screen.")
            case .launchAtLogin: ("로그인할 때 자동으로 시작", "Start when I log in")
            case .launchNeedsApproval: (
                "macOS에서 한 번 더 허용해야 해요. 로그인 항목에서 Tucktown을 켜 주세요.",
                "macOS needs your approval. Turn on Tucktown in Login Items.")
            case .openLoginItems: ("로그인 항목 열기", "Open Login Items")
            case .launchFailed: (
                "설정을 바꾸지 못했어요. 잠시 후 다시 시도해 주세요.",
                "That didn't work. Please try again in a moment.")
            case .wallpaperSection: ("배경화면", "Wallpaper")
            case .wallpaperSync: ("Mac 배경화면도 마을로 맞추기", "Match the Mac wallpaper to the village")
            case .wallpaperSyncNote: (
                "Mission Control과 잠금 화면에서도, 앱을 끈 뒤에도 마을이 보여요.",
                "Shows the village in Mission Control, on the lock screen and after you quit, too.")
            case .wallpaperByHand: (
                "%@ 모니터의 원래 배경화면은 앱에서 되돌릴 수 없어요. 나중에 직접 다시 골라야 해요.",
                "The app can't bring back the original wallpaper on %@. You'd have to choose it again yourself later.")
            case .wallpaperRestorable: (
                "나중에 설정에서 되돌릴 수 있어요. 모니터나 데스크탑마다 배경화면이 다르면 일부는 직접 다시 골라야 할 수도 있어요.",
                "You can restore your wallpaper later in Settings. If your displays or Spaces have different ones, you may have to choose some of them again yourself.")
            case .wallpaperEveryDisplay: (
                "모든 모니터와 데스크탑(Space)의 배경화면이 함께 바뀔 수 있어요. 가끔 쓰는 모니터가 있으면 먼저 연결해 주세요. 그래야 원래 배경화면을 기억해 둘 수 있어요.",
                "This may change the wallpaper on every display and in every Space. If you have a display you use now and then, connect it first, so that the app can remember its wallpaper.")
            case .wallpaperUnplugged: ("%@ (연결 안 됨)", "%@ (not connected)")
            case .wallpaperKeepsMatching: (
                "맞춰 두는 동안 다른 배경화면을 고르면 다시 마을로 바뀔 수 있어요. 되돌릴 때는 가능하면 마지막에 고른 배경화면이 돌아와요.",
                "While it matches, a wallpaper you choose may be changed back to the village. Restoring brings back the last one you chose, where possible.")
            case .wallpaperStopped: (
                "%@ 모니터의 배경화면이 바뀔 수 있어서 잠시 멈췄어요. 계속할지 확인해 주세요.",
                "On hold: this could change the wallpaper on %@. Click Review to decide.")
            case .wallpaperReview: ("확인하기…", "Review…")
            case .wallpaperUnreadable: (
                "%@ 모니터의 배경화면을 확인할 수 없어서 잠시 멈췄어요. 배경화면 설정에서 그 모니터의 배경화면을 다시 골라 주세요.",
                "On hold: the app can't tell what the wallpaper on %@ is. Please choose that display's wallpaper again in Wallpaper settings.")
            case .restoreWallpaper: ("원래 배경화면으로 되돌리기", "Restore My Original Wallpaper")
            case .restoreNote: (
                "되돌려도 마을은 바탕화면에 그대로 있어요. 원래 배경화면은 잠금 화면에서, 그리고 앱을 끄면 보여요.",
                "If you restore it, the village stays on your desktop. You'll see your own wallpaper on the lock screen and after you quit.")
            case .restoreByHandTitle: ("배경화면을 직접 다시 골라 주세요", "Choose Your Wallpaper Again")
            case .restoreByHandText: (
                "다음 모니터의 원래 배경화면은 되돌리지 못했어요: %@\n\n배경화면 설정에서 다시 골라 주세요.",
                "The app couldn't bring back the original wallpaper on: %@\n\nPlease choose it again in Wallpaper settings.")
            case .restoreByHandLater: ("나중에", "Later")
            case .openWallpaperSettings: ("배경화면 설정 열기", "Open Wallpaper Settings")
            case .wallpaperQuestion: ("Mac 배경화면도 마을로 맞출까요?", "Match the Mac wallpaper to the village?")
            case .wallpaperQuestionRestore: ("원래 배경화면으로 되돌릴까요?", "Restore your original wallpaper?")
            case .wallpaperMatch: ("마을로 맞추기", "Match the Village")
            case .wallpaperKeep: ("그대로 두기", "Keep My Wallpaper")
            case .wallpaperDontRestore: ("되돌리지 않기", "Don't Restore")
            case .accessSection: ("휴지통 권한", "Trash access")
            case .accessOn: ("켜져 있어요. 버린 파일로 마을이 자라요.", "On. Files you throw away help your village grow.")
            case .accessPaused: (
                "켜져 있어요. 지금은 일시정지 중이라 버린 파일을 세지 않아요.",
                "On, but paused: files you throw away don't count right now.")
            case .accessOff: ("꺼져 있어요. 지금은 마을을 구경만 할 수 있어요.", "Off. For now you can only watch the village.")
            case .guideAgain: ("안내 다시 보기", "Show the Guide Again")

            case .relicBook: ("유물 도감", "Relic Book")
            case .relicsFound: ("%2$@개 중 %1$@개를 찾았어요", "Found %1$@ of %2$@")
            case .relicsNote: (
                "버린 파일 속에서 가끔 유물이 나와요. 편할 때 천천히 모아 보세요.",
                "Now and then a relic turns up among the files you throw away. No rush.")
            case .relicUnknown: ("???", "???")
            case .relicNotFoundYet: ("아직 찾지 못한 유물", "Not found yet")
            case .relicNew: ("새 유물", "New")
            case .relicsBrowse: ("방향키로 골라 보세요", "Browse with the arrow keys")

            case .guideTitle: ("Tucktown에 오신 걸 환영해요", "Welcome to Tucktown")
            case .guideIntro: (
                "파일을 휴지통에 버리면 주민들이 주워 가서 연구해요. 연구가 쌓이면 마을이 조금씩 자라요.",
                "When you throw files away, the villagers pick them up and study them. Little by little, the village grows.")
            case .guideSeesTitle: ("마을이 확인하는 정보", "What the village looks at")
            case .guideSeesFiles: (
                "휴지통에 새로 들어온 파일의 종류, 크기, 날짜를 확인합니다.",
                "The kind, size and dates of files newly put in the Trash")
            case .guideSeesNames: (
                "이름에 따라 나오는 유물이 있어 파일 이름도 잠시 확인합니다.",
                "File names, for a moment: some relics depend on them")
            case .guideNeverTitle: ("마을이 하지 않는 일", "What it never does")
            case .guideNeverContents: ("파일을 열어 내용을 확인하지 않습니다.", "It never opens your files to look inside")
            case .guideNeverNames: (
                "버린 파일의 이름을 저장하거나 표시하지 않습니다.",
                "It never saves or shows the names of files you throw away")
            case .guideNeverNetwork: ("인터넷으로 어떤 정보도 보내지 않습니다.", "It never sends anything over the internet")
            case .guideNeverNetworkButUpdates: (
                "업데이트를 확인하고 받을 때를 제외하고 인터넷을 사용하지 않습니다.",
                "It never uses the internet, except to check for updates and get them")
            case .guideAskTitle: ("휴지통을 볼 수 있게 허용해 주세요", "Let the village see the Trash")
            case .guideAskWhy: (
                "macOS에는 휴지통만 허용하는 방법이 없어서 ‘전체 디스크 접근 권한’이 필요해요. 권한을 켜도 마을은 휴지통만 확인해요.",
                "macOS has no way to allow only the Trash, so this needs Full Disk Access. The village still looks only at the Trash.")
            case .guideStep1: ("아래의 ‘시스템 설정 열기’를 눌러 주세요.", "Click Open System Settings below.")
            case .guideStep2: ("목록에서 Tucktown을 켜 주세요.", "Turn on Tucktown in the list.")
            case .guideStep3: (
                "목록에 없으면 + 버튼을 누르고 이 앱을 골라 주세요.",
                "Not in the list? Click the + button and choose this app.")
            case .guideRevealApp: ("Finder에서 앱 보기", "Show App in Finder")
            case .guideReopen: (
                "macOS가 앱을 종료하고 다시 열지 물으면 그렇게 해 주세요.",
                "If macOS offers to quit and reopen the app, go ahead.")
            case .guideDoneTitle: ("이제 마을이 휴지통을 볼 수 있어요!", "It worked! The village can see the Trash")
            case .guideDoneText: (
                "파일을 버리면 주민들이 주우러 나와요. 화면 아래쪽을 살펴보세요.",
                "Throw a file away and the villagers will come for it. Watch the bottom of your screen.")
            case .guidePausedText: (
                "지금은 일시정지 중이라 버린 파일을 세지 않아요. 설정에서 일시정지를 끄면 다시 주우러 나와요.",
                "It's paused right now, so files you throw away don't count. Turn off Pause in Settings to start again.")
            case .guideLaunchAtLogin: ("로그인할 때 자동으로 시작하기", "Start when I log in")
            case .guideLaunchNote: ("나중에 설정에서 바꿀 수 있어요.", "You can change this later in Settings.")
            case .guideLaterNote: (
                "나중에 켜도 괜찮아요. 그동안 마을은 자라지 않지만 구경할 수 있어요. 메뉴 막대의 집 아이콘에서 이 안내를 다시 열 수 있어요.",
                "It's fine to do this later. Until then the village won't grow, but you can watch it. You can open this guide again from the house icon in the menu bar.")
            case .guideOpenSettings: ("시스템 설정 열기", "Open System Settings")
            case .guideLater: ("나중에", "Later")
            case .guideStart: ("시작하기", "Start")
            case .guideClose: ("닫기", "Close")
            }
        }
    }
}

// MARK: - Names

extension Category {
    public var localizedName: String { name(in: L10n.language) }

    public func name(in language: Language) -> String {
        switch self {
        case .art: L10n.pick(("미술 연구", "Art Research"), language)
        case .history: L10n.pick(("역사 연구", "History Research"), language)
        case .music: L10n.pick(("음악 연구", "Music Research"), language)
        case .tech: L10n.pick(("기술 연구", "Tech Research"), language)
        case .trade: L10n.pick(("교역 연구", "Trade Research"), language)
        case .mystic: L10n.pick(("신비 연구", "Mystic Research"), language)
        }
    }
}

extension SkyPhase {
    public var localizedName: String { name(in: L10n.language) }

    public func name(in language: Language) -> String {
        switch self {
        case .dawn: L10n.pick(("새벽", "Dawn"), language)
        case .day: L10n.pick(("낮", "Day"), language)
        case .sunset: L10n.pick(("노을", "Sunset"), language)
        case .night: L10n.pick(("밤", "Night"), language)
        }
    }
}

extension DockPlacement {
    public var localizedName: String { name(in: L10n.language) }

    public func name(in language: Language) -> String {
        switch self {
        case .auto: L10n.pick(("자동", "Automatic"), language)
        case .aboveDock: L10n.pick(("Dock 위", "Above the Dock"), language)
        case .screenBottom: L10n.pick(("화면 맨 아래", "Bottom of the screen"), language)
        }
    }
}

extension RelicGrade {
    public var localizedName: String { name(in: L10n.language) }

    public func name(in language: Language) -> String {
        switch self {
        case .common: L10n.pick(("일반", "Common"), language)
        case .rare: L10n.pick(("희귀", "Rare"), language)
        case .epic: L10n.pick(("영웅", "Epic"), language)
        case .legendary: L10n.pick(("전설", "Legendary"), language)
        }
    }
}

extension RegionID {
    public var localizedName: String { name(in: L10n.language) }

    public func name(in language: Language) -> String {
        switch self {
        case .meadow: L10n.pick(("초원 마을", "Meadow Village"), language)
        case .snowpeak: L10n.pick(("설산 마을", "Snowpeak Village"), language)
        case .desert: L10n.pick(("사막 마을", "Desert Village"), language)
        case .seaside: L10n.pick(("바닷가 마을", "Seaside Village"), language)
        }
    }
}

extension Relic {
    public var localizedName: String { name(in: L10n.language) }
    public var localizedDescription: String { description(in: L10n.language) }

    public func name(in language: Language) -> String { L10n.pick((nameKo, nameEn), language) }
    public func description(in language: Language) -> String { L10n.pick((descKo, descEn), language) }
}
