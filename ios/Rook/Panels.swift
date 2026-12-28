import SwiftUI
import CoreHaptics

struct GamePanel: View {
    @ObservedObject var game: Game
    let panel: Panel

    var body: some View {
        NavigationStack {
            Group {
                switch panel {
                case .stats: StatsView(game: game)
                case .settings: SettingsView(game: game)
                case .streaks, .grades:
                    Badges(game: game, showGrades: panel == .grades,
                           grade: game.verdict?.grade ?? game.playGrade ?? "Best")
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { game.panel = nil }
                }
            }
        }
        .fontDesign(.rounded)
        .foregroundStyle(Theme.text)
        .tint(Theme.accent)
        .presentationDragIndicator(.visible)
        .presentationDetents(panel == .streaks || panel == .grades ? [.height(548), .large] : [.large])
    }
}

private struct SettingsView: View {
    @ObservedObject var game: Game

    var body: some View {
        Form {
            Group {
                Section {
                    Toggle("Sound Effects", isOn: $game.prefs.audio)
                    // An iPad can't vibrate.
                    if CHHapticEngine.capabilitiesForHardware().supportsHaptics {
                        Toggle("Haptics", isOn: $game.prefs.haptics)
                    }
                }
                Section {
                    Toggle("Board Coordinates", isOn: $game.prefs.coordinates)
                    Toggle("Show Legal Moves", isOn: $game.prefs.dots)
                    Toggle("Auto-Advance", isOn: $game.prefs.autoNext)
                }
                Section {
                    NavigationLink { TransferView(game: game) } label: {
                        Label("Transfer Progress", systemImage: "arrow.left.arrow.right")
                    }
                    NavigationLink { AboutView() } label: {
                        Label("How to Play & Credits", systemImage: "info.circle")
                    }
                }
            }
            .listRowBackground(Theme.card)
        }
        .onField()
        .navigationTitle("Settings")
    }
}

private struct Badges: View {
    @ObservedObject var game: Game
    @State var showGrades: Bool
    @State private var selectedBadge: StreakBadge?
    @State var grade: String
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var badge: StreakBadge {
        selectedBadge ?? StreakBadge.earned(at: game.state.streak) ?? StreakBadge.earned(at: game.state.best) ?? .ember
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                Picker("Badges", selection: $showGrades) {
                    Text("Streaks").tag(false)
                    Text("Move Grades").tag(true)
                }
                .pickerStyle(.segmented)
                if showGrades {
                    grades
                } else {
                    streaks
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .background(Theme.field.ignoresSafeArea())
        .navigationTitle("Badges")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 8), count: typeSize.isAccessibilitySize ? 2 : 3)
    }

    private var streaks: some View {
        let best = game.state.best
        let earned = best >= badge.rawValue
        return VStack(spacing: 20) {
            HStack {
                Label("\(game.state.streak) in a row", systemImage: "flame.fill")
                    .foregroundStyle(game.state.streak > 0 ? Theme.flame : Theme.quiet)
                Spacer()
                Text("Best \(best)").foregroundStyle(Theme.quiet)
            }
            .font(.headline).monospacedDigit()
            .padding(.horizontal, 5)
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(StreakBadge.allCases) { item in
                    let unlocked = best >= item.rawValue
                    Button {
                        guard badge != item else { return }
                        game.feedback.select(game.prefs)
                        selectedBadge = item
                    } label: {
                        VStack(spacing: 7) {
                            Medal(badge: item, size: 54, earned: unlocked)
                                .scaleEffect(!reduceMotion && unlocked && badge == item ? 1.07 : 1)
                            HStack(spacing: 4) {
                                if !unlocked { Image(systemName: "lock.fill").font(.caption2) }
                                Text(item.rawValue.formatted())
                            }
                            .font(.subheadline.weight(.medium))
                        }
                        .selectionFrame(item == badge)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(item.name), \(item.rawValue) in a row")
                    .accessibilityValue(unlocked ? "Earned" : "Locked")
                    .accessibilityAddTraits(item == badge ? .isSelected : [])
                }
            }
            HStack(spacing: 12) {
                Medal(badge: badge, size: 46, earned: earned)
                    .accessibilityHidden(true)
                explanation(badge.name, earned ? "Earned at \(badge.rawValue) in a row." :
                                "Solve \(badge.rawValue) in a row on your first try.")
            }
            .badgeDetail()
            .id(badge)
            .transition(.opacity)
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.26), value: badge)
    }

    private var grades: some View {
        VStack(spacing: 20) {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(GradeMark.guide, id: \.0) { name, _ in
                    Button {
                        guard grade != name else { return }
                        game.feedback.select(game.prefs)
                        grade = name
                    } label: {
                        VStack(spacing: 8) {
                            GradeMark(grade: name, size: 37)
                                .scaleEffect(!reduceMotion && grade == name ? 1.07 : 1)
                            Text(name).font(.subheadline.weight(.medium)).minimumScaleFactor(0.85)
                        }
                        .selectionFrame(grade == name)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(name)
                    .accessibilityAddTraits(grade == name ? .isSelected : [])
                }
            }
            if let description = GradeMark.guide.first(where: { $0.0 == grade })?.1 {
                HStack(spacing: 12) {
                    // Shows how the badge lands during play.
                    GradeStamp(grade: grade, size: 37)
                        .accessibilityHidden(true)
                    explanation(grade, description)
                }
                .badgeDetail()
                .id(grade)
                .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.26), value: grade)
    }

    private func explanation(_ name: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(name).font(.headline)
            Text(detail).foregroundStyle(Theme.quiet).font(.subheadline)
        }
    }
}

private extension View {
    func selectionFrame(_ selected: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 17, style: .continuous)
        return frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(selected ? Theme.card : .clear, in: shape)
            .overlay { if selected { shape.strokeBorder(Color.accentColor, lineWidth: 1.5) } }
            .contentShape(Rectangle())
    }

    func badgeDetail() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(15)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 18))
            .accessibilityElement(children: .combine)
    }
}

private struct AboutView: View {
    var body: some View {
        List {
            Group {
                Section("How to play") {
                    Text("Play from the bottom. Tap a piece and its destination, or drag it. Your opponent replies automatically.")
                    Text("Hint shows the piece, then the move. Show Solution plays out the line. Analyze lets you try other moves with Stockfish.")
                    Text("Solve on your first try to grow your streak. Hints, analysis and mistakes count as assistance. Skipping, revealing or finishing with help ends your streak. Practice leaves your score unchanged.")
                    Text("Stats rates you against each puzzle’s Lichess rating. Only a clean first try counts as a win. A tactic’s number shows how far above or below your overall rating you play it.")
                }
                Section("Analysis") {
                    Text("Positive scores favor White. Negative scores favor Black. M means a forced mate. Tap Best line to play through Stockfish’s suggestion.")
                    Text("Stockfish 19 Lite runs offline on this device. Move grades are estimates. Each search stops at depth 15 or 110,000 nodes.")
                }
                Section("Credits") {
                    Text("Puzzles from the Lichess open database. Chess rules by chess.js. Engine by the Stockfish and Stockfish.js contributors.")
                    Text("[Chess pieces by Cburnett](https://commons.wikimedia.org/wiki/Category:SVG_chess_pieces) · BSD license")
                    Text("Rook is free software under the GNU General Public License, version 3.")
                    Link("Rook source code", destination: URL(string: "https://github.com/GoodBran/rook")!)
                    Link("Stockfish.js source and build instructions", destination: URL(string: "https://github.com/nmrugg/stockfish.js/tree/6ab3d63f7fe06d609b113f1caff2eac039542843")!)
                    NavigationLink("Credits & licenses") {
                        ScrollView {
                            if let file = Bundle.main.url(forResource: "licenses", withExtension: "txt"),
                               let text = try? String(contentsOf: file, encoding: .utf8) {
                                Text(verbatim: text).font(.footnote).textSelection(.enabled).padding()
                            }
                        }
                        .navigationTitle("Credits & licenses")
                    }
                }
            }
            .listRowBackground(Theme.card)
        }
        .onField()
        .navigationTitle("Rook")
    }
}
