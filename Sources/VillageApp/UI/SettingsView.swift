import SwiftUI
import VillageCore

struct SettingsView: View {
    @Environment(\.village) private var village
    @ObservedObject var game: GameController
    @ObservedObject var login: LoginItem
    @ObservedObject var wallpaper: WallpaperManager
    let showGuide: () -> Void
    let askAboutWallpaper: (WallpaperQuestion) -> Void

    @State private var screens = NSScreen.connected()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                look
                displays
                behaviour
                wallpaperPart
                access
            }
            .padding(28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(village.ink)
        .villageWindow("page")
        .frame(width: 500)
        .frame(minHeight: 300, maxHeight: .infinity)
        .alert(L10n.t(.restoreByHandTitle), isPresented: showsByHand) {
            Button(L10n.t(.openWallpaperSettings)) { WallpaperManager.openWallpaperSettings() }
            Button(L10n.t(.restoreByHandLater), role: .cancel) {}
        } message: {
            Text(L10n.t(.restoreByHandText, wallpaper.byHand.joined(separator: ", ")))
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
            screens = NSScreen.connected()
        }
    }

    private var look: some View {
        SettingsSection(.lookSection) {
            SettingsPicker(L10n.t(.dockPlacement), note: L10n.t(.dockPlacementNote), selection: $game.settings.dockPlacement) {
                ForEach(DockPlacement.allCases, id: \.self) { Text($0.localizedName).tag($0) }
            }
            VillageRule()
            SettingsPicker(L10n.t(.sky), selection: $game.settings.skyMode) {
                Text(L10n.t(.skyAuto)).tag(SkyMode.auto)
                Divider()
                ForEach(SkyPhase.allCases, id: \.self) { Text($0.localizedName).tag(SkyMode.fixed($0)) }
            }
        }
    }

    private var displays: some View {
        SettingsSection(.screensSection) {
            ForEach(screens, id: \.key) { screen in
                SettingsPicker(screen.name, selection: content(of: screen.key)) {
                    ForEach(game.state.villages) { village in
                        Text(name(of: village)).tag(ScreenContent.village(village.id))
                    }
                    Text(L10n.t(.screenSkyOnly)).tag(ScreenContent.skyOnly)
                    Text(L10n.t(.screenOff)).tag(ScreenContent.off)
                }
                VillageRule()
            }
            SettingsNote(L10n.t(.screensNote))
        }
    }

    private var behaviour: some View {
        SettingsSection(.behaviourSection) {
            SettingsToggle(L10n.t(.pause), notes: [L10n.t(.pauseNote)], isOn: $game.settings.paused)
            VillageRule()
            SettingsToggle(L10n.t(.launchAtLogin),
                           notes: (login.needsApproval ? [L10n.t(.launchNeedsApproval)] : []) + (login.failed ? [L10n.t(.launchFailed)] : []),
                           isOn: launchAtLogin)
            if login.needsApproval {
                Button(L10n.t(.openLoginItems)) { login.openSystemSettings() }
            }
        }
    }

    private var wallpaperPart: some View {
        SettingsSection(.wallpaperSection) {
            SettingsToggle(L10n.t(.wallpaperSync),
                           notes: [[.wallpaperSyncNote, .wallpaperEveryDisplay, .wallpaperKeepsMatching].map { L10n.t($0) }.joined(separator: " ")],
                           isOn: wallpaperSync)
            if !wallpaper.stoppedBy.isEmpty {
                WallpaperWarning(L10n.t(.wallpaperStopped, wallpaper.stoppedBy.joinedNames))
                Button(L10n.t(.wallpaperReview)) {
                    askAboutWallpaper(game.settings.wallpaperMatches ? .match : .restore)
                }
            } else if !game.settings.wallpaperMatches, !wallpaper.notRestorable.isEmpty {
                WallpaperWarning(L10n.t(.wallpaperByHand, wallpaper.notRestorable.joinedNames))
            }
            if !wallpaper.unreadable.isEmpty {
                WallpaperWarning(L10n.t(.wallpaperUnreadable, wallpaper.unreadable.joinedNames))
            }
            VillageRule()
            Button(L10n.t(.restoreWallpaper)) { wallpaper.restoreOriginals() }
                .disabled(!wallpaper.canRestore)
            SettingsNote(L10n.t(.restoreNote))
        }
    }

    private var access: some View {
        SettingsSection(.accessSection) {
            HStack(alignment: .top, spacing: 10) {
                UIPicture(name: village.art(!game.watching ? "state-warning" : game.settings.paused ? "state-pause" : "state-ready"))
                Text(L10n.t(!game.watching ? .accessOff : game.settings.paused ? .accessPaused : .accessOn))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(L10n.t(.guideAgain), action: showGuide)
        }
    }

    private func name(of village: Village) -> String {
        game.state.villages.count == 1 ? L10n.t(.screenVillage) : village.region.localizedName
    }

    /// Writes only this screen's entry: those of screens that are not connected stay.
    private func content(of key: String) -> Binding<ScreenContent> {
        Binding {
            ScreenAssignment.resolve(
                screenIDs: [key], mainScreenID: screens.first?.key ?? "", saved: game.settings.screens,
                activeVillage: game.state.activeVillageID, existingVillages: Set(game.state.villages.map(\.id))
            )[key] ?? .off
        } set: {
            game.settings.screens[key] = $0
        }
    }

    private var showsByHand: Binding<Bool> {
        Binding { !wallpaper.byHand.isEmpty } set: { if !$0 { wallpaper.byHand = [] } }
    }

    /// Using the switch answers the question whether the wallpaper may change, unless some display has one that
    /// the user has to agree to lose.
    private var wallpaperSync: Binding<Bool> {
        Binding {
            game.settings.wallpaperMatches
        } set: {
            if $0, wallpaper.needsConsent {
                wallpaper.objectWillChange.send()   // the switch must not stay on
                askAboutWallpaper(.match)
            } else {
                game.settings.answerWallpaper(sync: $0)
            }
        }
    }

    private var launchAtLogin: Binding<Bool> {
        Binding {
            login.isOn
        } set: {
            game.settings.launchAtLogin = $0
            login.set($0)
        }
    }
}

// MARK: - Parts: the village's paper around the Mac's own controls

private struct SettingsSection<Content: View>: View {
    @Environment(\.village) private var village
    let title: L10n.Key
    let content: Content

    init(_ title: L10n.Key, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    village.cover.frame(width: 4, height: 20)
                    Text(L10n.t(title)).villageHeading().foregroundStyle(village.accent)
                }
                VillageRule(height: 2)
            }
            content
        }
    }
}

private struct SettingsNote: View {
    @Environment(\.village) private var village
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.callout).foregroundStyle(village.muted).fixedSize(horizontal: false, vertical: true)
    }
}

private struct SettingsPicker<Value: Hashable, Options: View>: View {
    let title: String
    let note: String?
    @Binding var selection: Value
    let options: Options

    init(_ title: String, note: String? = nil, selection: Binding<Value>, @ViewBuilder options: () -> Options) {
        self.title = title
        self.note = note
        _selection = selection
        self.options = options()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 16) {
                Text(title).accessibilityHidden(true)   // the picker says it
                Spacer(minLength: 0)
                Picker(title, selection: $selection) { options }.labelsHidden().fixedSize()
            }
            if let note { SettingsNote(note) }
        }
    }
}

private struct SettingsToggle: View {
    let title: String
    let notes: [String]
    @Binding var isOn: Bool

    init(_ title: String, notes: [String] = [], isOn: Binding<Bool>) {
        self.title = title
        self.notes = notes
        _isOn = isOn
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(isOn: $isOn) { Text(title).frame(maxWidth: .infinity, alignment: .leading) }
                .toggleStyle(.switch)
                .controlSize(.small)
            ForEach(notes, id: \.self) { SettingsNote($0) }
        }
    }
}
