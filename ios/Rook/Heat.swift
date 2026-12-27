import SwiftUI

// The first solve lights a small flame, and every solve after it feeds the fire.
// The named steps mark the Volt, Orbit and Crown badges and set the sound, haptics and sparks.
enum StreakHeat: Int, Comparable {
    case cold, kindled, warm, hot, blazing

    init(streak: Int) {
        self = streak >= 25 ? .blazing : streak >= 10 ? .hot : streak >= 5 ? .warm : streak >= 1 ? .kindled : .cold
    }

    static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    // From the top of the frame to the bottom.
    var wall: [Color] {
        switch self {
        case .cold: [Theme.wall, Theme.wall, Theme.wall]
        case .kindled, .warm: [Color(hex: 0xf0852f), Theme.wall, Theme.wall]
        case .hot: [Color(hex: 0xf78f2c), Color(hex: 0xc9481c), Theme.wall]
        case .blazing: [Color(hex: 0xffab26), Color(hex: 0xee5f1c), Color(hex: 0xb02a1a)]
        }
    }

    // Extra beats, sparks and shake on top of a plain win.
    var power: Int { max(0, rawValue - 1) }
    var glow: Color { Color(hex: self == .blazing ? 0xffa22e : 0xf0762a) }
    var wave: Color { Color(hex: [0xf4c763, 0xf4c763, 0xffb53d, 0xff9330, 0xffd35a][rawValue]) }
    var flame: LinearGradient {
        let tones = [[0xe5701c, 0xe5701c], [0xf58a34, 0xe5701c], [0xff9a3d, 0xe5601c], [0xffc83f, 0xea4f1a], [0xffe88a, 0xff6a1a]][rawValue]
        return LinearGradient(colors: tones.map { Color(hex: $0) }, startPoint: .bottom, endPoint: .top)
    }
}

// The size of the fire for any streak. It moves smoothly, so one more solve always burns a little higher.
struct Blaze {
    let streak: Double

    // How high the fire climbs above the frame.
    var reach: CGFloat { Self.read([(0, 0), (1, 16), (5, 17), (10, 20), (25, 27), (100, 35)], streak) }
    // How much of the top edge burns, spreading out from the middle.
    var span: Double { Self.read([(0, 0.05), (1, 0.13), (2, 0.3), (5, 1)], streak) }
    var embers: Double { Self.read([(0, 0), (1, 3), (5, 9), (10, 16), (25, 28), (100, 36)], streak) }
    // The strength of one level's color on the frame.
    func tint(_ level: StreakHeat) -> Double {
        switch level {
        case .warm: Self.read([(0, 0), (1, 0.65), (5, 1)], streak)
        case .hot: Self.read([(5, 0), (10, 1)], streak)
        case .blazing: Self.read([(10, 0), (25, 1)], streak)
        default: 0
        }
    }

    private static func read(_ points: [(Double, Double)], _ x: Double) -> Double {
        guard let after = points.firstIndex(where: { x < $0.0 }) else { return points.last?.1 ?? 0 }
        guard after > 0 else { return points[0].1 }
        let (a, b) = (points[after - 1], points[after])
        return a.1 + (b.1 - a.1) * (x - a.0) / (b.0 - a.0)
    }
}

// Carries the fire from one size to the next between frames.
@MainActor private final class Bellows {
    private var from = 0.0, target = 0.0
    private var changed = Date.distantPast
    private var fed = Date.distantPast
    private(set) var doused: Date?
    // The size of the fire as it went out.
    private(set) var lost = 0.0

    func feed(_ streak: Double, at date: Date = .now, first: Bool = false) {
        from = first ? streak : size(at: date)
        if streak > target && !first { fed = date }
        target = streak
        changed = date
        doused = nil
    }

    func douse(at date: Date = .now) {
        lost = size(at: date)
        from = 0
        target = 0
        doused = date
    }

    func size(at date: Date) -> Double {
        let part = min(1, max(0, date.timeIntervalSince(changed) / 0.7))
        return from + (target - from) * (1 - pow(1 - part, 3))
    }

    // Each solve makes the flames leap before they settle at their new height.
    func leap(at date: Date) -> Double {
        let age = date.timeIntervalSince(fed)
        return age < 0 || age > 2 ? 1 : 1 + 0.9 * min(1, age / 0.12) * exp(-age * 3.2)
    }
}

// Stays in place from puzzle to puzzle, so the fire never restarts between them.
struct HeatWall: View {
    let heat: StreakHeat
    let streak: Int
    let side: CGFloat
    var paused = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bellows = Bellows()
    @State private var flares = 0
    @State private var smoke = 0
    @State private var lost = 0
    @State private var dousing = false

    static let border: CGFloat = 6

    var body: some View {
        let wall = RoundedRectangle(cornerRadius: side * 0.034 + Self.border, style: .continuous)
        let moving = !reduceMotion && !ProcessInfo.processInfo.isLowPowerModeEnabled
        let blaze = Blaze(streak: heat == .cold ? 0 : Double(streak))
        ZStack {
            wall.fill(Theme.wall)
                .shadow(color: Theme.navy.opacity(0.3), radius: 10, y: 7)
            // One layer per level, so each fades into the next and the frame cools slowly at the end.
            ForEach([StreakHeat.warm, .hot, .blazing], id: \.self) { level in
                wall.fill(LinearGradient(colors: level.wall, startPoint: .top, endPoint: .bottom))
                    .shadow(color: level.glow.opacity(heat == level ? 0.24 * Double(level.power) : 0), radius: 5 + 5 * CGFloat(level.power))
                    .opacity(blaze.tint(level))
            }
            // A young fire warms only the part of the frame it burns on.
            .mask { Glow(span: blaze.span).padding(-30) }
            .animation(reduceMotion ? nil : heat == .cold ? .easeOut(duration: 1.1).delay(dousing ? 0.35 : 0) :
                        .easeOut(duration: 0.6), value: blaze.streak)
            // The frame flashes once when it reaches a new level.
            if !reduceMotion {
                wall.stroke(Color(hex: 0xfff1bf), lineWidth: 5)
                    .keyframeAnimator(initialValue: 0.0, trigger: flares) { content, glow in
                        content.opacity(glow).blur(radius: 3).scaleEffect(1 + 0.03 * glow)
                    } keyframes: { _ in
                        CubicKeyframe(flares > 0 ? 1 : 0, duration: 0.1)
                        CubicKeyframe(0, duration: 0.6)
                    }
            }
            if moving && (heat > .cold || dousing) {
                Fire(bellows: bellows, paused: paused).transition(.opacity.animation(.easeOut(duration: 0.4)))
            }
            if smoke > 0 && !reduceMotion {
                Expiring(after: Smoke.length) { Smoke(blaze: Blaze(streak: Double(lost))) }.id(smoke)
            }
        }
        .padding(-Self.border)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { bellows.feed(Double(streak), first: true) }
        // Follow the streak itself. Opening analysis cools the frame but loses nothing.
        .onChange(of: streak) { old, new in
            if new == 0 {
                lost = old
                bellows.douse()
                dousing = true
                smoke += 1
            } else {
                dousing = false
                bellows.feed(Double(new))
                // The first flame catches quietly. The whole frame flashes from Volt up.
                if new > old && StreakHeat(streak: new) > max(.kindled, StreakHeat(streak: old)) { flares += 1 }
            }
        }
        .task(id: smoke) {
            guard dousing else { return }
            do { try await Task.sleep(for: .seconds(Fire.dying)) } catch { return }
            dousing = false
        }
    }

    // A point on the straight part of the top edge, from 0 at the left to 1 at the right.
    static func edge(_ part: Double, width: CGFloat) -> CGFloat {
        let corner = (width - border * 2) * 0.034 + border * 2
        return corner + (width - corner * 2) * part
    }
}

// The same number for the same seed, so an effect keeps its shape from frame to frame.
func noise(_ index: Int, _ salt: Double) -> Double {
    let value = sin(Double(index) * 12.9898 + salt * 78.233) * 43758.5453
    return value - value.rounded(.down)
}

// Fades the frame's color out on both sides of a small fire.
private struct Glow: View, Animatable {
    var span: Double

    var animatableData: Double {
        get { span }
        set { span = newValue }
    }

    var body: some View {
        let half = span / 2, soft = 0.22 * (1 - span)
        LinearGradient(stops: [
            .init(color: span < 0.99 ? .clear : .white, location: 0),
            .init(color: span < 0.99 ? .clear : .white, location: max(0, 0.5 - half - soft)),
            .init(color: .white, location: 0.5 - half * 0.7), .init(color: .white, location: 0.5 + half * 0.7),
            .init(color: span < 0.99 ? .clear : .white, location: min(1, 0.5 + half + soft)),
            .init(color: span < 0.99 ? .clear : .white, location: 1)
        ], startPoint: .leading, endPoint: .trailing)
    }
}

// One soft sheet of fire rolling along the top edge, with embers drifting off it.
private struct Fire: View {
    let bellows: Bellows
    let paused: Bool

    private static let sky: CGFloat = 76
    // From the last gasp to the final ember.
    static let dying = 1.5

    var body: some View {
        // Thirty frames a second is plenty for a flicker and spares the battery.
        TimelineView(.animation(minimumInterval: 1 / 30, paused: paused)) { timeline in
            let date = timeline.date
            let time = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 10_000)
            let death = bellows.doused.map { max(0, date.timeIntervalSince($0)) }
            let blaze = Blaze(streak: death == nil ? bellows.size(at: date) : bellows.lost)
            let life = death.map(Self.gutter) ?? 1
            let reach = min(Self.sky / 1.5, blaze.reach * bellows.leap(at: date)) * life
            // A dying fire draws in to the middle.
            let span = blaze.span * (death.map { 1 - 0.75 * min(1, $0 / 0.95) } ?? 1)
            Canvas { context, size in
                let ground = Self.sky
                let middle = size.width / 2
                let edge = HeatWall.edge(1, width: size.width) - HeatWall.edge(0, width: size.width)
                let half: CGFloat = max(9, edge * CGFloat(span) * 0.5)
                var fire = context
                // The fire stands behind the edge, so the frame itself stays clean.
                fire.clip(to: Path(CGRect(x: 0, y: 0, width: size.width, height: ground + 0.5)))
                fire.addFilter(.blur(radius: 1.1))
                if reach > 0.3 {
                    for (layer, look) in ([(1.0, 0xee5a1a), (0.7, 0xff9a24), (0.42, 0xffe490)] as [(Double, Int)]).enumerated() {
                        let height = reach * look.0
                        let color = Color(hex: look.1)
                        fire.fill(Self.sheet(from: middle - half, to: middle + half, ground: ground, reach: height,
                                             time: time, salt: Double(layer)),
                                  with: .linearGradient(Gradient(colors: [color, color.opacity(0.7), color.opacity(0.1)]),
                                                        startPoint: CGPoint(x: 0, y: ground), endPoint: CGPoint(x: 0, y: ground - height)))
                    }
                }
                for index in 0..<Int(blaze.embers.rounded(.up)) {
                    let life = 1.5 + 1.3 * noise(index, 1)
                    let turn = time / life + noise(index, 2)
                    let age = turn - turn.rounded(.down)
                    let pass = index + Int(turn.truncatingRemainder(dividingBy: 97)) * 31
                    let x = middle + half * (2 * noise(pass, 3) - 1) + 7 * sin(age * 6 + noise(pass, 5) * 6)
                    let y = ground - (24 + 30 * noise(pass, 6)) * age
                    let dot = (1.4 + 1.9 * noise(pass, 7)) * (1 - 0.6 * age)
                    var ember = context
                    // Embers already in the air fade with the fire.
                    ember.opacity = min(1, age * 8) * (1 - age) * (death.map { max(0, 1 - $0 / 0.7) } ?? 1)
                    ember.fill(Path(ellipseIn: CGRect(x: x - dot, y: y - dot, width: dot * 2, height: dot * 2)),
                               with: .color(Color(hex: index.isMultiple(of: 3) ? 0xffc247 : 0xf0702a)))
                }
                if let death, death > 0.7, death < Self.dying {
                    // One coal is left. It pulses twice and goes dark.
                    let age = (death - 0.7) / (Self.dying - 0.7)
                    let glow = sin(.pi * pow(age, 0.5)) * (0.7 + 0.3 * cos(age * 4 * .pi))
                    for (radius, hue, strength) in [(9.0, 0xf0702a, 0.35), (4.5, 0xff8a2a, 0.8), (2.2, 0xffe490, 1)] {
                        var coal = context
                        coal.opacity = glow * strength
                        coal.fill(Path(ellipseIn: CGRect(x: middle - radius, y: ground - 2 - radius, width: radius * 2, height: radius * 2)),
                                  with: .color(Color(hex: hue)))
                    }
                }
            }
        }
        .padding(.top, -Self.sky)
    }

    // The height of a dying fire. It gasps upward, collapses, catches once more and is gone.
    private static func gutter(_ time: Double) -> Double {
        if time < 0.16 { return 1 + 0.45 * sin(.pi * time / 0.16) }
        let fall = max(0, 1 - (time - 0.16) / 0.3)
        let second = time > 0.42 && time < 0.92 ? 0.42 * sin(.pi * (time - 0.42) / 0.5) : 0
        return max(fall * fall, second)
    }

    // Smooth noise sets the height, so no two licks match and none repeat.
    private static func sheet(from start: CGFloat, to end: CGFloat, ground: CGFloat, reach: CGFloat, time: Double, salt: Double) -> Path {
        Path { path in
            // A small fire is one rounded flame. A wide one is a row of licks.
            let shoulder = min(26, (end - start) / 2)
            let small = max(0, 1 - (end - start) / 150)
            path.move(to: CGPoint(x: start, y: ground + 4))
            for x in stride(from: start, through: end, by: min(3, (end - start) / 12)) {
                let slow = drift(x / 40 + time * 0.3, time * 1.2, 0)
                let quick = drift(x / 13 - time * 0.4, time * 3, salt + 4)
                let ends = max(0, min(1, min(x - start, end - x) / shoulder))
                let round = ends * ends * (3 - 2 * ends)
                let lick = 0.14 + 1.6 * small + 2 * pow(0.45 * slow + 0.55 * quick, 2.2)
                // Eases toward the limit, so tall licks keep a rounded tip.
                path.addLine(to: CGPoint(x: x, y: ground - reach * (1 - exp(-lick)) * (ends + (pow(round, 1.4) - ends) * small)))
            }
            path.addLine(to: CGPoint(x: end, y: ground + 4))
            path.closeSubpath()
        }
    }

    // Value noise over position and time, from 0 to 1.
    private static func drift(_ x: Double, _ time: Double, _ salt: Double) -> Double {
        let column = x.rounded(.down), row = time.rounded(.down)
        let across = ease(x - column), along = ease(time - row)
        func corner(_ dx: Double, _ dy: Double) -> Double {
            noise(Int(column + dx) &* 57 &+ Int(row + dy) &* 131, salt + 20)
        }
        let near = corner(0, 0) + (corner(1, 0) - corner(0, 0)) * across
        let far = corner(0, 1) + (corner(1, 1) - corner(0, 1)) * across
        return near + (far - near) * along
    }

    private static func ease(_ part: Double) -> Double { part * part * (3 - 2 * part) }
}

// What rises after the fire goes out. A bigger fire leaves more of it.
private struct Smoke: View {
    let blaze: Blaze
    @State private var clock = EffectClock()

    static let length = 2.6
    private static let sky: CGFloat = 76

    var body: some View {
        TimelineView(.animation) { timeline in
            let time = clock.time(at: timeline.date) - 0.3
            Canvas { context, size in
                let count = Int(5 + 13 * blaze.span)
                let width = (size.width - 40) * max(0.12, blaze.span)
                for index in 0..<count {
                    let age = (time - 0.55 * noise(index, 1)) / 1.6
                    guard age > 0, age < 1 else { continue }
                    let place = (Double(index) + noise(index, 11)) / Double(count) - 0.5
                    let x = size.width / 2 + width * place + 9 * sin(age * 4 + Double(index)) * age
                    let y = Self.sky - (34 + 30 * noise(index, 12)) * age
                    let puff = 3 + 5 * noise(index, 13) + 11 * age
                    var wisp = context
                    wisp.opacity = 0.3 * sin(.pi * pow(age, 0.6))
                    wisp.fill(Path(ellipseIn: CGRect(x: x - puff, y: y - puff, width: puff * 2, height: puff * 2)),
                              with: .color(Color(day: 0x6d7180, night: 0xa9afbf)))
                }
            }
            .blur(radius: 5)
        }
        .padding(.top, -Self.sky)
    }
}

// The flame beside the count. It grows with the streak, then shrinks to a wisp of smoke when the streak ends.
struct StreakFlame: View {
    let heat: StreakHeat
    let streak: Int
    let wins: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lost = StreakHeat.kindled
    @State private var deaths = 0

    private var icon: some View {
        Image(systemName: "flame.fill").font(.system(size: 14 + 6 * min(1, Double(streak) / 25).squareRoot(), weight: .semibold))
    }

    var body: some View {
        let lit = streak > 0
        ZStack {
            if reduceMotion {
                icon.foregroundStyle(lit ? AnyShapeStyle(heat.flame) : AnyShapeStyle(Theme.quiet))
            } else {
                icon.foregroundStyle(lit ? AnyShapeStyle(heat.flame) : AnyShapeStyle(Theme.quiet))
                    .symbolEffect(.bounce, options: .nonRepeating.speed(1.25), value: wins)
                if deaths > 0 && !lit {
                    Expiring(after: DyingFlame.length) { DyingFlame(heat: lost) }.id(deaths)
                }
            }
        }
        .onChange(of: streak) { old, new in
            if new == 0 {
                lost = StreakHeat(streak: old)
                deaths += 1
            }
        }
    }
}

private struct DyingFlame: View {
    let heat: StreakHeat
    @State private var clock = EffectClock()

    static let length = 1.7

    var body: some View {
        TimelineView(.animation) { timeline in
            let time = clock.time(at: timeline.date)
            // A shiver, then it sinks to its base.
            let part = min(1, max(0, (time - 0.12) / 0.6))
            let size = (1 - part * part) * (1 + 0.18 * sin(time * 38) * (1 - part))
            ZStack {
                Image(systemName: "flame.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(heat.flame)
                    .scaleEffect(x: max(0.001, size * (1 - 0.25 * part)), y: max(0.001, size), anchor: .bottom)
                Canvas { context, area in Self.wisps(&context, area: area, time: time) }
                .blur(radius: 1.2)
                .frame(width: 40, height: 60)
            }
        }
        .frame(width: 31, height: 31)
        .allowsHitTesting(false)
    }

    private static func wisps(_ context: inout GraphicsContext, area: CGSize, time: Double) {
        for index in 0..<4 {
            let age = (time - 0.5 - 0.13 * Double(index)) / 0.8
            guard age > 0, age < 1 else { continue }
            let puff = 1.8 + 3.2 * age
            let x = area.width / 2 + 3.5 * sin(age * 5 + Double(index) * 2)
            let y = area.height / 2 + 2 - 21 * age
            context.opacity = 0.6 * sin(.pi * pow(age, 0.6))
            context.fill(Path(ellipseIn: CGRect(x: x - puff, y: y - puff, width: puff * 2, height: puff * 2)),
                         with: .color(Theme.quiet))
        }
    }
}
