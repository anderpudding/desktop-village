import SwiftUI
import VillageCore

/// The order of the relics in the book, and the way from one to the next.
enum RelicIndex {
    static let columns = 7
    static let relics = RelicGrade.allCases.flatMap { grade in RelicCatalog.all.filter { $0.grade == grade } }

    /// Every grade starts a new row.
    static let rows: [[Int]] = RelicGrade.allCases.flatMap { rows(of: $0) }

    static func rows(of grade: RelicGrade) -> [[Int]] {
        let all = relics.indices.filter { relics[$0].grade == grade }
        return stride(from: 0, to: all.count, by: columns).map { Array(all[$0..<min($0 + columns, all.count)]) }
    }

    /// Where the book opens: at a new relic, or else at the first one found, or else at the beginning.
    static func opening(found: Set<String>, seen: Set<String>) -> Int {
        relics.firstIndex { found.contains($0.id) && !seen.contains($0.id) }
            ?? relics.firstIndex { found.contains($0.id) } ?? 0
    }

    static func move(from index: Int, _ direction: MoveCommandDirection) -> Int {
        guard let row = rows.firstIndex(where: { $0.contains(index) }), let column = rows[row].firstIndex(of: index) else { return 0 }
        switch direction {
        case .left: return max(index - 1, 0)
        case .right: return min(index + 1, relics.count - 1)
        case .up, .down:
            let next = row + (direction == .up ? -1 : 1)
            guard rows.indices.contains(next) else { return index }
            return rows[next][min(column, rows[next].count - 1)]
        @unknown default: return index
        }
    }
}

/// What the book says about a relic. One that has not been found keeps everything but its grade to itself.
struct RelicEntry {
    let grade: RelicGrade
    let name: String
    let description: String?
    let story: String?
    /// For VoiceOver.
    let label: String
    let isFound: Bool, isNew: Bool

    init(_ relic: Relic, found: Set<String>, seen: Set<String>) {
        grade = relic.grade
        isFound = found.contains(relic.id)
        isNew = isFound && !seen.contains(relic.id)
        name = isFound ? relic.localizedName : L10n.t(.relicUnknown)
        description = isFound ? relic.localizedDescription : nil
        story = isFound ? relic.localizedStory : nil
        label = [isFound ? relic.localizedName : L10n.t(.relicNotFoundYet), relic.grade.localizedName,
                 isNew ? L10n.t(.relicNew) : nil].compactMap { $0 }.joined(separator: ", ")
    }
}

/// An open book: the index on the left, the entry of the chosen relic on the right.
struct RelicBookView: View {
    @ObservedObject var game: GameController
    let art: ArtProvider
    /// Found before the book was opened; anything else is new.
    let seen: Set<String>

    @State private var selection: Int
    @FocusState private var indexFocused: Bool

    init(game: GameController, art: ArtProvider, seen: Set<String>, selection: Int? = nil) {
        self.game = game
        self.art = art
        self.seen = seen
        _selection = State(initialValue: selection ?? RelicIndex.opening(found: game.state.foundRelics, seen: seen))
    }

    var body: some View {
        GeometryReader { area in
            let small = area.size.width < 840
            HStack(spacing: 0) {
                index(cell: small ? 34 : 38)
                    .frame(width: small ? 320 : 348)
                    .frame(maxHeight: .infinity)
                    .villageFrame("page")
                RelicPage(entry: entry(selection), sprite: sprite(selection), number: selection + 1)
                    .villageFrame("page")
                    .overlay(alignment: .leading) { VillageTile(name: "fold").frame(width: 32).offset(x: -8) }
            }
            .padding(EdgeInsets(top: 22, leading: 26, bottom: 30, trailing: 26))
            .overlay(alignment: .bottom) {
                VillageTile(name: "edge").frame(height: 12).padding(.horizontal, 28).padding(.bottom, 16)
            }
        }
        .villageWindow("cover")
        .frame(minWidth: 800, maxWidth: .infinity, minHeight: 620, maxHeight: .infinity)
        .defaultFocus($indexFocused, true)
    }

    private func entry(_ index: Int) -> RelicEntry {
        RelicEntry(RelicIndex.relics[index], found: game.state.foundRelics, seen: seen)
    }

    private func sprite(_ index: Int) -> CGImage? {
        let id = RelicIndex.relics[index].id
        guard game.state.foundRelics.contains(id) else { return nil }
        return art.image(for: .relic(id: id), landmark: LandmarkAppearance(stage: 1, base: nil, accents: []))
    }

    // MARK: The left page

    @Environment(\.village) private var village

    private func index(cell: CGFloat) -> some View {
        let found = game.state.foundRelics
        return VStack(alignment: .leading, spacing: 0) {
            Text(L10n.t(.relicBook)).villageTitle()
            Text(L10n.t(.relicsFound, "\(RelicIndex.relics.filter { found.contains($0.id) }.count)", "\(RelicIndex.relics.count)"))
                .font(.system(size: 12)).foregroundStyle(village.muted).padding(.top, 4)
            Text(L10n.t(.relicsNote))
                .font(.system(size: 12)).foregroundStyle(village.muted).lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8).padding(.bottom, 6)
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(RelicGrade.allCases, id: \.self) { grade in group(grade, cell: cell) }
                    }
                    .padding(EdgeInsets(top: 3, leading: 3, bottom: 5, trailing: 5))
                }
                .scrollBounceBehavior(.basedOnSize)
                .onAppear { scroll.scrollTo(selection) }
                .focusable(interactions: .edit)
                .focusEffectDisabled()
                .focused($indexFocused)
                .onMoveCommand { direction in
                    selection = RelicIndex.move(from: selection, direction)
                    scroll.scrollTo(selection)
                }
                .onKeyPress(.home) { selection = 0; scroll.scrollTo(selection); return .handled }
                .onKeyPress(.end) { selection = RelicIndex.relics.count - 1; scroll.scrollTo(selection); return .handled }
            }
            PageFoot(left: L10n.t(.relicsBrowse), right: "01")
        }
        .foregroundStyle(village.ink)
        .padding(EdgeInsets(top: 26, leading: 24, bottom: 24, trailing: 26))
    }

    private func group(_ grade: RelicGrade, cell: CGFloat) -> some View {
        let relics = RelicIndex.relics.filter { $0.grade == grade }
        let found = relics.filter { game.state.foundRelics.contains($0.id) }.count
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text("\(grade.localizedName)  \(found)/\(relics.count)").font(.system(size: 11)).foregroundStyle(village.muted)
                VillageRule()
            }
            .frame(height: 16)
            .padding(.top, 4)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            ForEach(RelicIndex.rows(of: grade), id: \.self) { row in
                HStack(spacing: 4) {
                    ForEach(row, id: \.self) { index in
                        RelicSlot(entry: entry(index), sprite: sprite(index), isSelected: index == selection,
                                  isFocused: index == selection && indexFocused) {
                            selection = index
                            indexFocused = true
                        }
                        .frame(width: cell)
                        .id(index)
                    }
                }
            }
        }
    }
}

/// A relic on the page. Many are as pale as light paper, so there it casts a shadow of one of its pixels.
private struct RelicPicture: View {
    @Environment(\.village) private var village
    let sprite: CGImage
    let scale: CGFloat

    var body: some View {
        PixelImage(sprite, scale: scale).background {
            if !village.dark {
                village.line.mask { PixelImage(sprite, scale: scale) }.offset(x: scale, y: scale)
            }
        }
    }
}

private struct RelicSlot: View {
    @Environment(\.village) private var village
    @State private var isHovered = false
    let entry: RelicEntry
    let sprite: CGImage?
    let isSelected: Bool, isFocused: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) { slot }
            .buttonStyle(SlotStyle(shade: isSelected ? 0.08 : isHovered ? 0.09 : 0))
            .focusable(false)   // the arrow keys go through the index, not Tab
            .onHover { isHovered = $0 }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(entry.label)
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction(.default, choose)
    }

    private var slot: some View {
        VStack(spacing: 0) {
            Group {
                if let sprite {
                    RelicPicture(sprite: sprite, scale: UIArt.scale)
                } else {
                    Text(L10n.t(.relicUnknown)).font(.system(size: 11)).foregroundStyle(village.muted)
                }
            }
            .frame(height: height)
            if entry.isNew {
                Text(L10n.t(.relicNew)).font(.system(size: 10, weight: .semibold)).foregroundStyle(village.accent)
                    .fixedSize().frame(height: 14)
            }
        }
        .frame(maxWidth: .infinity)
        .overlay { if isSelected { Rectangle().strokeBorder(village.accent, lineWidth: 2) } }
        .overlay {
            if isFocused {
                Rectangle().strokeBorder(village.accent, style: StrokeStyle(lineWidth: 1, dash: [3, 2])).padding(-3)
            }
        }
    }

    private struct SlotStyle: ButtonStyle {
        @Environment(\.village) private var village
        let shade: Double

        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .background(village.accent.opacity(configuration.isPressed ? 0.12 : shade))
                .contentShape(Rectangle())
        }
    }

    /// As tall as the tallest relic of the grade.
    private var height: CGFloat {
        switch entry.grade {
        case .common: 32
        case .rare: 36
        case .epic: 44
        case .legendary: 52
        }
    }
}

/// The right page: what the relic is and the story of it. What does not fit scrolls.
struct RelicPage: View {
    @Environment(\.village) private var village
    let entry: RelicEntry
    let sprite: CGImage?
    let number: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(L10n.t(.relicNew))
                        .font(.system(size: 11)).foregroundStyle(village.accent)
                        .padding(.horizontal, 6).padding(.vertical, 3)
                        .border(village.accent)
                        .opacity(entry.isNew ? 1 : 0)   // the relic stays where it is
                        .accessibilityHidden(!entry.isNew)
                    Group {
                        if let sprite {
                            RelicPicture(sprite: sprite, scale: UIArt.scale * 4)
                        } else {
                            Text(L10n.t(.relicUnknown)).font(VillageFont.title).foregroundStyle(village.muted)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 200)
                    .accessibilityHidden(true)
                    Text(entry.name).villageTitle()
                        .accessibilityLabel(entry.isFound ? entry.name : L10n.t(.relicNotFoundYet))
                        .padding(.top, 18).padding(.bottom, 10)
                    GradeStamp(grade: entry.grade)
                    if let description = entry.description {
                        VillageRule(height: 2).padding(.vertical, 20)
                        Text(description).font(.system(size: 15, weight: .medium)).lineSpacing(6)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let story = entry.story {
                        Text(story).font(.system(size: 14)).lineSpacing(7)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 12)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .id(number)   // every page opens at its top
            PageFoot(left: "TUCKTOWN", right: String(format: "%02d", number + 1))
        }
        .foregroundStyle(village.ink)
        .padding(EdgeInsets(top: 26, leading: 40, bottom: 24, trailing: 26))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The grade in words, in a border of its own for each: colour alone would not tell them apart.
private struct GradeStamp: View {
    @Environment(\.village) private var village
    let grade: RelicGrade

    var body: some View {
        Text(grade.localizedName)
            .font(.system(size: 12)).foregroundStyle(village.muted)
            .padding(.horizontal, 12).padding(.top, 5).padding(.bottom, grade == .legendary ? 9 : 5)
            .background { if grade == .epic { village.line.offset(x: 3, y: 3); village.paper } }
            .overlay {
                Rectangle().strokeBorder(village.muted, lineWidth: grade < .epic ? 1 : 2)
                if grade == .rare { Rectangle().strokeBorder(village.muted, lineWidth: 1).padding(2) }
            }
            .overlay(alignment: .bottom) {
                if grade == .legendary { village.muted.frame(height: 1).padding(.bottom, 4) }
            }
    }
}

private struct PageFoot: View {
    @Environment(\.village) private var village
    let left: String, right: String

    var body: some View {
        VStack(spacing: 10) {
            VillageRule()
            HStack {
                Text(left)
                Spacer()
                Text(right)
            }
            .font(.system(size: 10)).foregroundStyle(village.muted)
        }
        .padding(.top, 12)
        .accessibilityHidden(true)
    }
}
