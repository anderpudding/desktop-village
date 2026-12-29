import SwiftUI
import VillageCore

enum WallpaperQuestion {
    /// May the Mac wallpaper show the village?
    case match
    /// May the originals be put back, although that can change wallpapers the user has chosen since?
    case restore
}

/// Asks before wallpapers are changed, always about those of all displays. Closing the window means: not now. A
/// key is no answer: the window can come up by itself.
struct WallpaperQuestionView: View {
    @Environment(\.village) private var village
    @ObservedObject var wallpaper: WallpaperManager
    let question: WallpaperQuestion
    let answer: (Bool) -> Void

    var body: some View {
        WholePixels { content }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.t(question == .match ? .wallpaperQuestion : .wallpaperQuestionRestore))
                .villageTitle()
            if question == .match {
                Text(L10n.t(.wallpaperSyncNote)).fixedSize(horizontal: false, vertical: true)
            }
            Text(L10n.t(.wallpaperEveryDisplay)).fixedSize(horizontal: false, vertical: true)
            if question == .match {
                Text(L10n.t(.wallpaperKeepsMatching)).fixedSize(horizontal: false, vertical: true)
            }
            if !wallpaper.notRestorable.isEmpty {
                WallpaperWarning(L10n.t(.wallpaperByHand, wallpaper.notRestorable.joinedNames))
            } else if question == .match {
                Text(L10n.t(.wallpaperRestorable)).font(.callout).foregroundStyle(village.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button(L10n.t(question == .match ? .wallpaperKeep : .wallpaperDontRestore)) { answer(false) }
                Button(L10n.t(question == .match ? .wallpaperMatch : .restoreWallpaper)) { answer(true) }
            }
            .padding(.top, 4)
        }
        .foregroundStyle(village.ink)
        .padding(36)
        .frame(width: 508)
        .villageWindow("page")
    }
}

struct WallpaperWarning: View {
    @Environment(\.village) private var village
    private let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            UIPicture(name: village.art("state-warning"))
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, 14).padding(.trailing, 12).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(village.accent.opacity(0.06))
        .overlay(alignment: .leading) { village.accent.frame(width: 4) }
    }
}

extension [WallpaperManager.Named] {
    var joinedNames: String { map(\.name).joined(separator: ", ") }
}
