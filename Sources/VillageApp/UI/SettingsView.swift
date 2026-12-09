import SwiftUI
import VillageCore

struct SettingsView: View {
    @ObservedObject var game: GameController
    @ObservedObject var login: LoginItem
    let showGuide: () -> Void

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
                Toggle(isOn: $game.settings.wallpaperSync) {
                    Text(L10n.t(.wallpaperSync))
                    Text(L10n.t(.wallpaperSyncNote))
                }
                Button(L10n.t(.restoreWallpaper)) {}
                    .disabled(true)   // until Task 14
            }

            Section(L10n.t(.accessSection)) {
                Label {
                    Text(L10n.t(game.watching ? .accessOn : .accessOff))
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

    private var launchAtLogin: Binding<Bool> {
        Binding {
            login.isOn
        } set: {
            game.settings.launchAtLogin = $0
            login.set($0)
        }
    }
}
