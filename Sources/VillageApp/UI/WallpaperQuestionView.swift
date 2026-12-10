import SwiftUI
import VillageCore

/// Asks whether the Mac wallpaper may show the village. Closing the window is no answer, and neither is a key:
/// the window can come up by itself.
struct WallpaperQuestionView: View {
    @ObservedObject var wallpaper: WallpaperManager
    let answer: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.t(.wallpaperQuestion)).font(.title2.bold())
            Text(L10n.t(.wallpaperSyncNote)).fixedSize(horizontal: false, vertical: true)
            WallpaperNote(isRestorable: wallpaper.isRestorable)
            if wallpaper.isRestorable {
                Text(L10n.t(.guideLaunchNote)).font(.callout).foregroundStyle(.secondary)
            }
            HStack {
                Spacer()
                Button(L10n.t(.wallpaperKeep)) { answer(false) }
                Button(L10n.t(.wallpaperMatch)) { answer(true) }
            }
            .padding(.top, 4)
        }
        .padding(24)
        .frame(width: 460)
    }
}

/// Whether the user will be able to go back to the wallpaper of the moment.
struct WallpaperNote: View {
    let isRestorable: Bool

    var body: some View {
        Label {
            Text(L10n.t(isRestorable ? .wallpaperRestorable : .wallpaperByHand))
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: isRestorable ? "arrow.uturn.backward.circle" : "exclamationmark.triangle.fill")
                .foregroundStyle(isRestorable ? Color.secondary : .orange)
                .accessibilityHidden(true)
        }
    }
}
