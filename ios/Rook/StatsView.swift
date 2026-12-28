import SwiftUI
import Charts

struct StatsView: View {
    @ObservedObject var game: Game
    @State private var stats: Stats?

    var body: some View {
        ScrollView {
            if let stats, stats.count > 0 {
                VStack(spacing: 14) {
                    RatingCard(stats: stats)
                    TacticsCard(stats: stats)
                    if let weakest = stats.tactics.last {
                        Button("Practice \(weakest.name.lowercased())") { game.practice(weakest.name) }
                            .buttonStyle(KeyStyle())
                            .accessibilityHint("Practice doesn’t change your rating or streak")
                    }
                    if stats.missed > 0 { missed(stats.missed) }
                    Text("\(game.state.attempts.formatted()) played · \(game.state.solved.formatted()) solved · \(game.state.clean.formatted()) on the first try")
                        .font(.footnote).foregroundStyle(Theme.quiet)
                        .multilineTextAlignment(.center)
                        .padding(.vertical, 6)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 12)
            } else if stats != nil {
                EmptyPage(title: "No results yet", icon: "chart.bar.xaxis",
                          text: "Finish a puzzle to start your rating.") {}
                    .padding(.top, 120)
            }
        }
        .onField()
        .navigationTitle("Stats")
        .navigationBarTitleDisplayMode(.inline)
        .task { stats = try? game.core.read("stats") }
    }

    private func missed(_ count: Int) -> some View {
        NavigationLink { MissedView(game: game) } label: {
            HStack(spacing: 13) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.headline)
                    .foregroundStyle(Theme.navy)
                    .frame(width: 38, height: 38)
                    .background(Theme.gold, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("Try missed puzzles again").font(.headline)
                    Text("\(count.formatted()) to solve").font(.footnote).foregroundStyle(Theme.quiet)
                }
                Spacer()
                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
            }
            .statCard()
        }
        .buttonStyle(.plain)
    }
}

private extension View {
    func statCard() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct RatingCard: View {
    let stats: Stats

    // Round out to hundreds, so a small wobble never looks like a swing.
    private var range: ClosedRange<Int> {
        let values = stats.curve.map(\.value)
        let low = (values.min() ?? 1500) - 20, high = (values.max() ?? 1500) + 20
        return low / 100 * 100 ... (high / 100 + 1) * 100
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Puzzle rating").font(.subheadline).foregroundStyle(Theme.quiet)
                Text(String(stats.rating)).font(.system(size: 52, weight: .bold, design: .rounded))
            }
            .accessibilityElement(children: .combine)
            Chart {
                ForEach(stats.curve) { point in
                    LineMark(x: .value("Puzzle", point.puzzle), y: .value("Rating", point.value))
                        .foregroundStyle(Theme.accent)
                        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                }
                if let last = stats.curve.last {
                    PointMark(x: .value("Puzzle", last.puzzle), y: .value("Rating", last.value))
                        .foregroundStyle(Theme.flame)
                        .symbolSize(80)
                }
            }
            .chartXAxis(.hidden)
            .chartXScale(domain: 0 ... max(1, stats.count), range: .plotDimension(endPadding: 6))
            .chartYScale(domain: range)
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine().foregroundStyle(Theme.text.opacity(0.12))
                    AxisValueLabel {
                        if let rating = value.as(Int.self) {
                            Text(String(rating)).font(.caption).foregroundStyle(Theme.quiet).fixedSize()
                        }
                    }
                }
            }
            .frame(height: 118)
            .accessibilityHidden(true)
            // The first results move the rating most.
            Text(stats.count < 64 ? "\(stats.count) rated · still settling" : "\(stats.count.formatted()) rated puzzles, oldest to newest")
                .font(.footnote).foregroundStyle(Theme.quiet)
        }
        .statCard()
    }
}

private struct TacticsCard: View {
    let stats: Stats

    var body: some View {
        let widest = max(100, stats.tactics.map { abs($0.difference) }.max() ?? 0)
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Your tactics").font(.headline).accessibilityAddTraits(.isHeader)
                Text(stats.tactics.isEmpty ? "Solve a few more puzzles to see your strengths."
                     : "Rating in each, compared with your \(String(stats.rating))")
                    .font(.footnote).foregroundStyle(Theme.quiet)
            }
            ForEach(stats.tactics) { tactic in
                HStack(spacing: 8) {
                    Text(tactic.name).font(.subheadline).lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    DifferenceBar(share: Double(tactic.difference) / Double(widest)).frame(width: 112, height: 20)
                    Text(signed(tactic.difference)).font(.subheadline.weight(.bold)).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .frame(width: 46, alignment: .trailing)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(tactic.name)
                .accessibilityValue("\(abs(tactic.difference)) \(tactic.difference < 0 ? "below" : "above") your rating, \(tactic.count) puzzles")
            }
            if !stats.tactics.isEmpty && !stats.learning.isEmpty {
                Text("Not enough puzzles yet: \(stats.learning.formatted(.list(type: .and)))")
                    .font(.footnote).foregroundStyle(Theme.quiet)
            }
        }
        .statCard()
    }

    private func signed(_ value: Int) -> String {
        value == 0 ? "0" : (value > 0 ? "+" : "−") + String(abs(value))
    }
}

// Grows from the middle, right for stronger and left for weaker.
private struct DifferenceBar: View {
    let share: Double

    var body: some View {
        GeometryReader { space in
            let middle = space.size.width / 2
            let width = max(2, middle * abs(share))
            Rectangle().fill(Theme.text.opacity(0.25)).frame(width: 1).offset(x: middle - 0.5)
            UnevenRoundedRectangle(topLeadingRadius: share < 0 ? 4 : 0, bottomLeadingRadius: share < 0 ? 4 : 0,
                                   bottomTrailingRadius: share < 0 ? 0 : 4, topTrailingRadius: share < 0 ? 0 : 4)
                .fill(share < 0 ? Theme.flame : Theme.accent)
                .frame(width: width, height: 12)
                .offset(x: share < 0 ? middle - width : middle, y: (space.size.height - 12) / 2)
        }
    }
}

private struct MissedView: View {
    @ObservedObject var game: Game
    @State private var entries: [Entry] = []

    var body: some View {
        List {
            Section {
                ForEach(entries, id: \.number) { entry in
                    Button { game.review(id: entry.id, number: entry.number) } label: {
                        HStack(spacing: 12) {
                            MiniBoard(game: game, id: entry.id)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Puzzle \(entry.number)").font(.headline)
                                Text(reason(entry.result)).font(.footnote).foregroundStyle(Theme.quiet)
                            }
                            Spacer()
                            Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } footer: {
                Text("Solve one without help to clear it from this list.")
            }
            .listRowBackground(Theme.card)
        }
        .onField()
        .navigationTitle("Missed Puzzles")
        .navigationBarTitleDisplayMode(.inline)
        .task { entries = (try? game.core.read("missed")) ?? [] }
    }

    private func reason(_ result: String) -> String {
        ["assisted": "Solved with help", "revealed": "Solution shown", "skipped": "Skipped"][result] ?? result.capitalized
    }
}

private struct MiniBoard: View {
    struct Diagram: Decodable {
        let images: [String?]
        let from, to: Int
    }

    @ObservedObject var game: Game
    let id: String
    @Environment(\.colorScheme) private var scheme
    @State private var diagram: Diagram?

    var body: some View {
        let colors = BoardPalette(night: scheme == .dark)
        Canvas { context, size in
            guard let diagram else { return }
            let tile = size.width / 8
            for (index, image) in diagram.images.enumerated() {
                let row = index / 8, column = index % 8
                let frame = CGRect(x: CGFloat(column) * tile, y: CGFloat(row) * tile, width: tile, height: tile)
                let dark = !(row + column).isMultiple(of: 2)
                let color = colors.square(dark: dark, from: index == diagram.from, to: index == diagram.to)
                context.fill(Path(frame), with: .color(color))
                if let image { context.draw(Image(image), in: frame) }
            }
        }
        .frame(width: 64, height: 64)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .accessibilityHidden(true)
        .task(id: id) { diagram = try? game.core.read("thumbnail", [id]) }
    }
}
