import SwiftUI
import VillageCore

struct RelicBookView: View {
    @ObservedObject var game: GameController
    let art: ArtProvider
    /// Found before the book was opened; anything else is new.
    let seen: Set<String>

    private static let relics = RelicGrade.allCases.flatMap { grade in RelicCatalog.all.filter { $0.grade == grade } }

    var body: some View {
        let found = game.state.foundRelics
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.t(.relicsFound, "\(Self.relics.filter { found.contains($0.id) }.count)", "\(Self.relics.count)"))
                    .font(.title2.bold())
                Text(L10n.t(.relicsNote)).foregroundStyle(.secondary)
                // One width only: a text that has been laid out for another can end up off centre.
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 190, maximum: 190), spacing: 12)],
                          alignment: .leading, spacing: 12) {
                    ForEach(Self.relics) { relic in
                        let isFound = found.contains(relic.id)
                        RelicCell(relic: relic, sprite: isFound ? sprite(relic) : nil,
                                  isNew: isFound && !seen.contains(relic.id))
                    }
                }
                .padding(.top, 12)
            }
            .padding(20)
        }
        .frame(minWidth: 460, maxWidth: .infinity, minHeight: 320, maxHeight: .infinity)
    }

    private func sprite(_ relic: Relic) -> CGImage {
        art.image(for: .relic(id: relic.id), landmark: LandmarkAppearance(stage: 1, base: nil, accents: []))
    }
}

private struct RelicCell: View {
    let relic: Relic
    /// Nil while it has not been found.
    let sprite: CGImage?
    let isNew: Bool

    var body: some View {
        VStack(spacing: 6) {
            Group {
                if let sprite {
                    Image(decorative: sprite, scale: 1 / 3).interpolation(.none)
                } else {
                    Image(systemName: "questionmark").font(.title).foregroundStyle(.tertiary).accessibilityHidden(true)
                }
            }
            .frame(height: 72)
            Text(sprite == nil ? L10n.t(.relicUnknown) : relic.localizedName)
                .font(.headline)
                .accessibilityLabel(sprite == nil ? L10n.t(.relicNotFoundYet) : relic.localizedName)
            Text(relic.grade.localizedName)
                .font(.caption)
                .foregroundStyle(.secondary)
            if sprite != nil {
                Text(relic.localizedDescription)
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .multilineTextAlignment(.center)
        .padding(10)
        .frame(maxWidth: .infinity)
        .frame(height: 210)
        .background(.quaternary.opacity(sprite == nil ? 0.3 : 0.6), in: shape)
        .overlay {
            if sprite != nil { shape.strokeBorder(relic.grade.color, lineWidth: 2) }
        }
        .overlay(alignment: .topTrailing) {
            if isNew {
                Text(L10n.t(.relicNew))
                    .font(.caption2.bold())
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Color.accentColor, in: Capsule())
                    .foregroundStyle(.white)
                    .padding(8)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 10) }
}

private extension RelicGrade {
    var color: Color {
        switch self {
        case .common: .gray
        case .rare: .blue
        case .epic: .purple
        case .legendary: .orange
        }
    }
}
