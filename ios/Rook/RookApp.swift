import SwiftUI

@main
struct RookApp: App {
    @State private var game: Game?
    @State private var loadError = false

    var body: some Scene {
        WindowGroup {
            Group {
                if let game {
                    GameScreen(game: game)
                } else if loadError {
                    EmptyPage(title: "Couldn’t open Rook", icon: "exclamationmark.triangle",
                              text: "Check your available storage and try again.") {
                        Button("Retry") { load() }
                    }
                } else {
                    // Matches the launch screen, so the bird is already there when the board arrives.
                    Image("RookMark")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color("Field"))
                        .ignoresSafeArea()
                        .accessibilityLabel("Loading Rook")
                        .task { load() }
                }
            }
            .fontDesign(.rounded)
            .foregroundStyle(Theme.text)
            .tint(Theme.accent)
        }
    }

    private func load() {
        do {
            let folder = try FileManager.default.url(for: .applicationSupportDirectory,
                                                      in: .userDomainMask, appropriateFor: nil, create: true)
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-uitest") {
                let defaults = UserDefaults(suiteName: "RookUITests")!
                let file = folder.appending(path: "ui-test-progress.json")
                if ProcessInfo.processInfo.arguments.contains("-fresh") {
                    defaults.removePersistentDomain(forName: "RookUITests")
                    try? FileManager.default.removeItem(at: file)
                }
                let game = try Game(file: file, defaults: defaults)
                // Start at any streak, for example with -streak 24.
                let streak = UserDefaults.standard.integer(forKey: "streak")
                if streak > 0, var saved = try JSONSerialization.jsonObject(with: game.core.export()) as? [String: Any],
                   var session = saved["session"] as? [String: Any] {
                    for key in ["streak", "best", "clean", "solved", "attempts", "serial"] { session[key] = streak }
                    saved["session"] = session
                    try game.restore(JSONSerialization.data(withJSONObject: saved))
                }
                self.game = game
                return
            }
            #endif
            game = try Game(file: folder.appending(path: "progress.json"))
        } catch { loadError = true }
    }
}

struct GameScreen: View {
    @ObservedObject var game: Game
    @Environment(\.scenePhase) private var scene
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var canAdvance: Bool {
        game.prefs.autoNext && game.complete && game.round.done != "revealed" && !game.round.review &&
        game.panel == nil && game.line == nil && scene == .active
    }

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                let stage = Stage(proxy.size, fold: proxy.fold, analysis: game.line != nil)
                let side = stage.board.width
                StageLayout(stage: stage) {
                    Group {
                        if let line = game.line {
                            AnalysisHeader(game: game, line: line)
                        } else {
                            PlayHeader(game: game)
                        }
                    }
                    .frame(height: stage.header.height)
                    ZStack {
                        // Beside the board, not behind it as a background. A new board id would reset the fire.
                        HeatWall(heat: game.heat, streak: game.displayedStreak, side: side,
                                 paused: scene != .active || game.panel != nil)
                        Board(game: game).id(game.boardID)
                    }
                    .frame(width: side, height: side)
                    .modifier(BoardThump(impact: game.impact))
                    .overlay {
                        if let badge = game.unlockedBadge, game.line == nil {
                            BadgeUnlock(badge: badge)
                                .clipShape(RoundedRectangle(cornerRadius: side * 0.034, style: .continuous))
                        }
                    }
                    .zIndex(1)
                    ViewThatFits(in: .vertical) {
                        footer
                        ScrollView { footer }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .overlayPreferenceValue(FlightEnds.self) { ends in
                    GeometryReader { space in
                        if let token = game.flying, let from = ends.from, let to = ends.to {
                            BadgeFlight(grade: token.grade, from: space[from], to: space[to]).id(token.id)
                        }
                    }
                }
                .animation(reduceMotion ? nil : .snappy(duration: 0.35), value: proxy.fold == nil)
            }
            .background { EffectWarmup() }
            .background(Theme.field.ignoresSafeArea())
            .modifier(BarTitle(title: game.line == nil ? "" : "Analysis"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if game.line != nil {
                        Button("Back to puzzle", systemImage: "chevron.backward") { game.exitAnalysis() }
                    } else if game.round.review {
                        Button("Return", systemImage: "chevron.backward") { game.resume() }
                    } else {
                        Button("Stats", systemImage: "chart.bar.xaxis") { game.panel = .stats }
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if game.line != nil {
                        Button("Flip board", systemImage: "arrow.up.arrow.down") { game.flipped.toggle() }
                        analysisOptions
                    } else {
                        Button("Settings", systemImage: "gearshape") { game.panel = .settings }
                    }
                }
            }
        }
        .sheet(item: $game.panel) { panel in
            GamePanel(game: game, panel: panel)
        }
        .alert("Rook", isPresented: Binding(get: { game.message != nil }, set: { _ in game.message = nil })) {
            Button("OK") { game.message = nil }
        } message: { Text(game.message ?? "") }
        .onChange(of: game.displayedStreak) { old, new in
            if new == 0 && old > 0 { game.feedback.douse(game.prefs) }
        }
        .onChange(of: scene) {
            if scene != .active { game.feedback.stop() }
            game.setActive(scene == .active)
        }
        .task(id: canAdvance ? game.boardID : nil) {
            guard canAdvance else { return }
            do { try await Task.sleep(for: .milliseconds(game.unlockedBadge == nil ? 1500 : 2500)) } catch { return }
            if canAdvance && !Task.isCancelled { game.next() }
        }
    }

    @ViewBuilder private var footer: some View {
        if let line = game.line {
            AnalysisFooter(game: game, line: line)
        } else {
            PlayFooter(game: game)
        }
    }

    private var analysisOptions: some View {
        Menu {
            Toggle("Auto Reply", systemImage: "arrowshape.turn.up.left", isOn: $game.prefs.autoReply)
            Toggle("Best Move Arrow", systemImage: "arrow.up.right", isOn: $game.prefs.arrows)
            Button("Move Grades", systemImage: "medal") { game.panel = .grades }
            Divider()
            Button("Reset Position", systemImage: "arrow.counterclockwise") { game.loadLine(solution: false) }
        } label: {
            Label("Analysis options", systemImage: "ellipsis")
        }
    }
}

// Buttons at the side need no bar across the top. A title would bring one back and shrink the board.
private struct BarTitle: ViewModifier {
    let title: String

    func body(content: Content) -> some View {
        if #available(iOS 27.1, *) {
            content.modifier(Sided(title: title))
        } else {
            content.navigationTitle(title)
        }
    }

    @available(iOS 27.1, *)
    private struct Sided: ViewModifier {
        let title: String
        @Environment(\.toolbarVerticalEdge) private var edge

        func body(content: Content) -> some View {
            content.navigationTitle(edge == nil ? title : "")
        }
    }
}

// The whole board gives a little under a good move.
private struct BoardThump: ViewModifier {
    let impact: Impact?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var strong: Int {
        guard !reduceMotion, let impact, impact.kind == .correct || impact.kind == .win else { return 0 }
        return impact.id
    }

    func body(content: Content) -> some View {
        let depth: CGFloat = (impact?.kind == .win ? 0.022 : 0.01) + 0.005 * CGFloat(impact?.heat.power ?? 0)
        let brilliant = strong != 0 && impact?.grade == "Brilliant"
        content.keyframeAnimator(initialValue: CGFloat(1), trigger: strong) { board, scale in
            board.scaleEffect(scale)
        } keyframes: { _ in
            // A new puzzle clears the impact and must not replay it.
            CubicKeyframe(strong == 0 ? 1 : 1 - depth, duration: 0.05)
            // A brilliant badge hits the board a second time, and harder.
            CubicKeyframe(brilliant ? 1.012 : strong == 0 ? 1 : 1 - depth * 0.6, duration: brilliant ? Landing("Brilliant").contact - 0.05 : 0.02)
            CubicKeyframe(brilliant ? 0.955 : strong == 0 ? 1 : 1 - depth * 0.3, duration: brilliant ? 0.05 : 0.02)
            SpringKeyframe(1, duration: 0.32, spring: .init(duration: 0.22, bounce: 0.5))
        }
    }
}
