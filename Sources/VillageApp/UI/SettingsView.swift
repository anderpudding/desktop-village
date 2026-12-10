import SwiftUI
import VillageCore

struct SettingsView: View {
    @ObservedObject var game: GameController
    @ObservedObject var login: LoginItem
    @ObservedObject var wallpaper: WallpaperManager
    let showGuide: () -> Void
    let askAboutWallpaper: (WallpaperQuestion) -> Void

    @State private var screens = NSScreen.connected()

    var body: some View {
        Form {
            Section(L10n.t(.lookSection)) {
                Picker(selection: $game.settings.dockPlacement) {
                    ForEach(DockPlacement.allCases, id: \.self) { Text($0.localizedName).tag($0) }
                } label: {
                    Text(L10n.t(.dockPlacement))
                    Text(L10n.t(.dockPlacementNote))
                }
                Picker(L10n.t(.sky), selection: $game.settings.skyMode) {
                    Text(L10n.t(.skyAuto)).tag(SkyMode.auto)
                    Divider()
                    ForEach(SkyPhase.allCases, id: \.self) { Text($0.localizedName).tag(SkyMode.fixed($0)) }
                }
            }

            Section {
                ForEach(screens, id: \.key) { screen in
                    Picker(screen.name, selection: content(of: screen.key)) {
                        ForEach(game.state.villages) { village in
                            Text(name(of: village)).tag(ScreenContent.village(village.id))
                        }
                        Text(L10n.t(.screenSkyOnly)).tag(ScreenContent.skyOnly)
                        Text(L10n.t(.screenOff)).tag(ScreenContent.off)
                    }
                }
            } header: {
                Text(L10n.t(.screensSection))
            } footer: {
                Text(L10n.t(.screensNote))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Section(L10n.t(.behaviourSection)) {
                Toggle(isOn: $game.settings.paused) {
                    Text(L10n.t(.pause))
                    Text(L10n.t(.pauseNote))
                }
                Toggle(isOn: launchAtLogin) {
                    Text(L10n.t(.launchAtLogin))
                    if login.needsApproval { Text(L10n.t(.launchNeedsApproval)) }
                    if login.failed { Text(L10n.t(.launchFailed)) }
                }
                if login.needsApproval {
                    Button(L10n.t(.openLoginItems)) { login.openSystemSettings() }
                }
            }

            Section(L10n.t(.wallpaperSection)) {
                Toggle(isOn: wallpaperSync) {
                    Text(L10n.t(.wallpaperSync))
                    Text([.wallpaperSyncNote, .wallpaperEveryDisplay, .wallpaperKeepsMatching].map { L10n.t($0) }.joined(separator: " "))
                }
                if !wallpaper.stoppedBy.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        WallpaperWarning(L10n.t(.wallpaperStopped, wallpaper.stoppedBy.joinedNames))
                        Button(L10n.t(.wallpaperReview)) {
                            askAboutWallpaper(game.settings.wallpaperMatches ? .match : .restore)
                        }
                    }
                } else if !game.settings.wallpaperMatches, !wallpaper.notRestorable.isEmpty {
                    WallpaperWarning(L10n.t(.wallpaperByHand, wallpaper.notRestorable.joinedNames))
                }
                if !wallpaper.unreadable.isEmpty {
                    WallpaperWarning(L10n.t(.wallpaperUnreadable, wallpaper.unreadable.joinedNames))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Button(L10n.t(.restoreWallpaper)) { wallpaper.restoreOriginals() }
                        .disabled(!wallpaper.canRestore)
                    Text(L10n.t(.restoreNote)).font(.callout).foregroundStyle(.secondary)
                }
            }

            Section(L10n.t(.accessSection)) {
                Label {
                    Text(L10n.t(!game.watching ? .accessOff : game.settings.paused ? .accessPaused : .accessOn))
                } icon: {
                    Image(systemName: game.watching ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(game.watching ? .green : .orange)
                        .accessibilityHidden(true)
                }
                Button(L10n.t(.guideAgain), action: showGuide)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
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
