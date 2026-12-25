import SwiftUI

// How each badge lands. Better moves arrive with more force. Weak ones wobble, slip or fall.
struct Landing {
    // Rises and hangs for a moment before it comes down.
    var windup = 0.0
    var fall = 0.1
    // Where the badge starts, in badge sizes from its place.
    var from = CGSize.zero
    var scale: CGFloat = 2.7
    var peak: CGFloat?
    var squash: CGFloat = 0.82
    var bounce = 0.55
    // Degrees at the start and on contact, then each swing on the way to rest.
    var turn = -28.0
    var tilt = 7.0
    var swings: [Double] = [0, 0, 0]
    // Sideways steps after contact, in badge sizes.
    var slide: CGFloat = 0
    var shakes: [CGFloat] = [0, 0, 0]
    var flips = 0.0
    var rings = 1
    var reach: CGFloat = 1.25
    // A second beat, a moment after the first.
    var pulse: CGFloat = 0

    // When the badge touches the board. Sound and haptics use the same time.
    var contact: Double { windup + fall }

    init(_ grade: String) {
        switch grade {
        case "Brilliant":
            (windup, fall, scale, peak, squash, bounce) = (0.24, 0.09, 0.2, 2.5, 0.7, 0.65)
            (from, turn, tilt, flips, rings, reach) = (CGSize(width: 0, height: -0.9), 0, 0, 1, 2, 2.6)
        case "Great":
            (scale, squash, bounce, turn, tilt, reach) = (3.4, 0.7, 0.7, 0, 0, 1.7)
            from = CGSize(width: 0, height: -1)
        case "Best":
            // The star spins into place.
            (turn, tilt) = (-216, 12)
        case "Excellent":
            // One beat for each check.
            (scale, turn, tilt, pulse, rings) = (2.1, 0, 0, 0.22, 2)
        case "Good":
            (scale, squash, bounce, turn, tilt, rings) = (0.3, 1.1, 0.3, 0, 0, 0)
        case "Inaccuracy":
            (scale, turn, tilt, swings, rings) = (1.6, -14, 20, [-15, 9, -4], 0)
        case "Mistake":
            // Slumps to one side and pulls itself up.
            (scale, turn, tilt, swings, rings) = (1.7, 0, 34, [38, -8, 3], 0)
            from = CGSize(width: 0, height: -0.7)
        case "Miss":
            // Flies past its mark and slides back.
            (scale, squash, turn, tilt, rings) = (1.2, 1, 0, 0, 0)
            (from, slide, shakes) = (CGSize(width: -2.2, height: 0), 0.62, [-0.16, 0.05, 0])
        case "Blunder":
            // Hits hard and rattles.
            (scale, squash, bounce, turn, tilt, reach) = (3.2, 0.66, 0.35, 0, -9, 1.6)
            (from, swings, slide, shakes) = (CGSize(width: 0, height: -1.2), [8, -6, 3], -0.16, [0.16, -0.11, 0.05])
        case "Retry":
            (scale, turn, tilt, rings) = (1.8, 0, 0, 0)
            (slide, shakes) = (-0.15, [0.15, -0.09, 0.03])
        default: break
        }
    }
}

// The grade drops onto the corner of the piece like a stamp.
struct GradeStamp: View {
    let grade: String
    let size: CGFloat
    var delay = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var down = false

    private struct Frame {
        var scale: CGFloat = 1
        var opacity: Double = 0
        var turn: Double = 0
        var flip: Double = 0
        var x: CGFloat = 0
        var y: CGFloat = 0
        var ring: CGFloat = 0
        var echo: CGFloat = 0
    }

    var body: some View {
        let mark = GradeMark(grade: grade, size: size)
        let tint = GradeMark.color(grade), size = size
        let land = Landing(grade), wait = max(0.001, delay), windup = max(0.001, land.windup)
        let start = Frame(scale: land.scale, turn: land.turn, flip: -360 * land.flips,
                          x: land.from.width * size, y: land.from.height * size * (land.windup > 0 ? 0.2 : 1))
        if reduceMotion {
            mark
        } else {
            mark
                .keyframeAnimator(initialValue: start, trigger: down) { content, frame in
                    ZStack {
                        ForEach(Array([frame.ring, frame.echo].prefix(land.rings).enumerated()), id: \.offset) { _, ring in
                            Circle()
                                .stroke(tint, lineWidth: size * 0.2 * (1 - ring))
                                // Without its own size the ring would fill the board.
                                .frame(width: size, height: size)
                                .scaleEffect(1 + land.reach * ring)
                                .opacity(ring > 0 ? 1 - ring : 0)
                        }
                        content
                            .rotation3DEffect(.degrees(frame.flip), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
                            .rotationEffect(.degrees(frame.turn))
                            .scaleEffect(frame.scale)
                            .offset(x: frame.x, y: frame.y)
                            .opacity(frame.opacity)
                    }
                } keyframes: { _ in
                    KeyframeTrack(\.scale) {
                        LinearKeyframe(land.scale, duration: wait)
                        CubicKeyframe(land.peak ?? land.scale, duration: windup)
                        CubicKeyframe(land.squash, duration: land.fall)
                        SpringKeyframe(1, duration: land.pulse > 0 ? 0.13 : 0.36, spring: .init(duration: 0.24, bounce: land.bounce))
                        CubicKeyframe(1 + land.pulse, duration: 0.07)
                        SpringKeyframe(1, duration: 0.3, spring: .init(duration: 0.22, bounce: 0.5))
                    }
                    KeyframeTrack(\.opacity) {
                        LinearKeyframe(0, duration: wait)
                        LinearKeyframe(1, duration: 0.05)
                    }
                    KeyframeTrack(\.turn) {
                        LinearKeyframe(land.turn, duration: wait + windup)
                        CubicKeyframe(land.tilt, duration: land.fall)
                        CubicKeyframe(land.swings[0], duration: 0.11)
                        CubicKeyframe(land.swings[1], duration: 0.1)
                        CubicKeyframe(land.swings[2], duration: 0.09)
                        SpringKeyframe(0, duration: 0.2, spring: .init(duration: 0.2, bounce: 0.4))
                    }
                    KeyframeTrack(\.flip) {
                        LinearKeyframe(-360 * land.flips, duration: wait)
                        CubicKeyframe(0, duration: windup + land.fall)
                    }
                    KeyframeTrack(\.x) {
                        LinearKeyframe(land.from.width * size, duration: wait + windup)
                        CubicKeyframe(land.slide * size, duration: land.fall)
                        CubicKeyframe(land.shakes[0] * size, duration: 0.1)
                        CubicKeyframe(land.shakes[1] * size, duration: 0.08)
                        CubicKeyframe(land.shakes[2] * size, duration: 0.07)
                        CubicKeyframe(0, duration: 0.07)
                    }
                    KeyframeTrack(\.y) {
                        LinearKeyframe(start.y, duration: wait)
                        CubicKeyframe(land.from.height * size, duration: windup)
                        CubicKeyframe(0, duration: land.fall)
                    }
                    KeyframeTrack(\.ring) {
                        LinearKeyframe(0, duration: wait + windup)
                        LinearKeyframe(0.001, duration: land.fall)
                        CubicKeyframe(1, duration: 0.34)
                    }
                    KeyframeTrack(\.echo) {
                        LinearKeyframe(0, duration: wait + windup + land.fall + 0.12)
                        LinearKeyframe(0.001, duration: 0.01)
                        CubicKeyframe(1, duration: 0.38)
                    }
                }
                .onAppear { down = true }
        }
    }
}

// Light around the badge of a strong move. Brilliant gets a show of its own.
struct GradeBurst: View {
    let grade: String
    let center: CGPoint
    let tile: CGFloat
    @State private var clock = EffectClock()

    static func length(_ grade: String) -> Double { ["Brilliant": 1.7, "Great": 0.75, "Best": 0.95][grade] ?? 0 }
    private static let margin: CGFloat = 90

    var body: some View {
        TimelineView(.animation) { timeline in
            let time = clock.time(at: timeline.date), contact = Landing(grade).contact
            Canvas { context, _ in
                context.translateBy(x: center.x + Self.margin, y: center.y + Self.margin)
                switch grade {
                case "Brilliant": Self.brilliant(&context, time: time, contact: contact, tile: tile)
                case "Great": Self.great(&context, time: time - contact, tile: tile)
                default: Self.glints(&context, time: time - contact, tile: tile)
                }
            }
        }
        .padding(-Self.margin)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static let teal = Color(hex: 0x00958a), mint = Color(hex: 0x6ff0dc)

    private static func dot(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }

    private static func brilliant(_ context: inout GraphicsContext, time: Double, contact: Double, tile: CGFloat) {
        // Light gathers while the badge hangs in the air.
        if time < contact {
            for index in 0..<14 {
                let age = (time - 0.09 * noise(index, 1)) / (contact - 0.09)
                guard age > 0, age < 1 else { continue }
                let angle = 2 * .pi * (Double(index) + noise(index, 2)) / 14 + age * 1.1
                let far = tile * (1.3 + 0.7 * noise(index, 3)) * (1 - age * age)
                context.opacity = min(1, age * 3)
                context.fill(dot(cos(angle) * far, sin(angle) * far, tile * 0.055 * (1.4 - age)),
                             with: .color(index.isMultiple(of: 3) ? .white : mint))
            }
            return
        }
        let since = time - contact
        // Turning beams.
        if since < 0.95 {
            let part = since / 0.95, grow = 1 - pow(1 - min(1, part * 2.6), 3)
            var beams = context
            beams.rotate(by: .radians(since * 0.9))
            beams.opacity = 0.85 * pow(1 - part, 1.3)
            for index in 0..<12 {
                let long = tile * (index.isMultiple(of: 2) ? 2.5 : 1.7) * grow
                let angle = Double(index) * .pi / 6, half = 0.105
                let beam = Path { path in
                    path.move(to: .zero)
                    path.addLine(to: CGPoint(x: cos(angle - half) * long, y: sin(angle - half) * long))
                    path.addLine(to: CGPoint(x: cos(angle + half) * long, y: sin(angle + half) * long))
                    path.closeSubpath()
                }
                beams.fill(beam, with: .radialGradient(Gradient(colors: [.white, mint.opacity(0.85), mint.opacity(0)]),
                                                       center: .zero, startRadius: 0, endRadius: max(1, long)))
            }
        }
        if since < 0.2 {
            context.opacity = 1 - since / 0.2
            context.fill(dot(0, 0, tile * (0.45 + 2.6 * since)), with: .color(.white))
        }
        // Stars fly out, slow down and twinkle as they fall.
        for index in 0..<34 {
            let age = (since - 0.04 * noise(index, 4)) / (0.8 + 0.5 * noise(index, 5))
            guard age > 0, age < 1 else { continue }
            let angle = 2 * .pi * (Double(index) + 0.8 * noise(index, 6)) / 34
            let far = tile * (0.8 + 2.3 * noise(index, 7)) * (1 - pow(1 - age, 3))
            var star = context
            star.opacity = min(1, 2.4 * (1 - age)) * (0.72 + 0.28 * sin(time * 24 + Double(index)))
            star.translateBy(x: cos(angle) * far, y: sin(angle) * far + tile * 0.7 * age * age)
            star.rotate(by: .radians(angle + age * 2.4))
            let shape = Sparks.star(tile * (0.11 + 0.15 * noise(index, 8)) * (1 - 0.6 * age))
            star.stroke(shape, with: .color(Theme.navy.opacity(0.35)), lineWidth: 1)
            star.fill(shape, with: .color([mint, .white, Theme.gold, teal][index % 4]))
        }
    }

    // Short strokes shoot straight out, like the mark itself.
    private static func great(_ context: inout GraphicsContext, time: Double, tile: CGFloat) {
        guard time > 0, time < 0.46 else { return }
        let age = time / 0.46, out = 1 - pow(1 - age, 3)
        context.opacity = min(1, 2 * (1 - age))
        for index in 0..<10 {
            let angle = Double(index) * .pi / 5 - .pi / 2, long = index.isMultiple(of: 2) ? 1.25 : 0.95
            let near = tile * (0.3 + 0.62 * out * long), far = near + tile * 0.32 * long * (1 - age)
            let stroke = Path { path in
                path.move(to: CGPoint(x: cos(angle) * near, y: sin(angle) * near))
                path.addLine(to: CGPoint(x: cos(angle) * far, y: sin(angle) * far))
            }
            context.stroke(stroke, with: .color(.white), style: StrokeStyle(lineWidth: tile * 0.13, lineCap: .round))
            context.stroke(stroke, with: .color(GradeMark.color("Great")), style: StrokeStyle(lineWidth: tile * 0.085, lineCap: .round))
        }
    }

    // A few gold glints wink around the star.
    private static func glints(_ context: inout GraphicsContext, time: Double, tile: CGFloat) {
        for (index, spot) in [(-0.4, -0.3, 0.17), (0.38, 0.22, 0.14), (0.3, -0.42, 0.12), (-0.3, 0.36, 0.1)].enumerated() {
            let age = (time - 0.04 - 0.11 * Double(index)) / 0.42
            guard age > 0, age < 1 else { continue }
            var glint = context
            glint.translateBy(x: spot.0 * tile, y: spot.1 * tile)
            glint.rotate(by: .radians(age * 0.8))
            let shape = Sparks.star(tile * spot.2 * 1.35 * sin(.pi * age))
            glint.stroke(shape, with: .color(Theme.navy.opacity(0.5)), lineWidth: 1)
            glint.fill(shape, with: .color(index.isMultiple(of: 2) ? .white : Theme.gold))
        }
    }
}

// Says the grade or checkmate out loud, beside the piece. It outlives the badge, so a quick reply can't cut it short.
struct GradeCallout: View {
    let text: String
    let tile: CGFloat
    var scale: CGFloat = 0.36
    // Drifts away from the piece, so down when it sits below.
    var below = false
    @State private var up = false

    static func length(_ text: String) -> Double { text == "Brilliant" ? 1.75 : 0.95 }

    private struct Frame {
        var y: CGFloat = 0.3
        var scale: CGFloat = 0.4
        var opacity: Double = 0
    }

    var body: some View {
        // The two rarest grades wear their own colors. Brilliant speaks up as its badge lands and stays longer.
        let shining = text == "Brilliant", special = shining || text == "Great"
        let ink = special ? Color.white : Theme.gold
        let wait = shining ? Landing(text).contact : 0.001, hold = shining ? 0.95 : 0.36
        Text(shining ? "Brilliant!!" : text)
            .font(.system(size: tile * scale * (shining ? 1.35 : 1), weight: .heavy, design: .rounded))
            .foregroundStyle(ink)
            .padding(.horizontal, tile * 0.22).padding(.vertical, tile * 0.08)
            .background(special ? AnyShapeStyle(GradeMark.color(text).gradient) : AnyShapeStyle(Theme.navy), in: Capsule())
            .overlay { if shining { Shine(delay: wait + 0.25).clipShape(Capsule()) } }
            .overlay { Capsule().strokeBorder(ink, lineWidth: 1.5) }
            .fixedSize()
            .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
            .keyframeAnimator(initialValue: Frame(), trigger: up) { content, frame in
                content.scaleEffect(frame.scale).opacity(frame.opacity).offset(y: frame.y * tile * (below ? -1 : 1))
            } keyframes: { _ in
                KeyframeTrack(\.y) {
                    LinearKeyframe(0.3, duration: wait)
                    SpringKeyframe(0, duration: 0.3, spring: .init(duration: 0.26, bounce: 0.4))
                    LinearKeyframe(-0.08, duration: hold)
                    CubicKeyframe(-0.4, duration: 0.2)
                }
                KeyframeTrack(\.scale) {
                    LinearKeyframe(0.4, duration: wait)
                    SpringKeyframe(1, duration: 0.4, spring: .init(duration: shining ? 0.32 : 0.24, bounce: 0.5))
                }
                KeyframeTrack(\.opacity) {
                    LinearKeyframe(0, duration: wait)
                    LinearKeyframe(1, duration: 0.08)
                    LinearKeyframe(1, duration: hold + 0.22)
                    LinearKeyframe(0, duration: 0.2)
                }
            }
            .onAppear { up = true }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// One band of light crosses the callout.
private struct Shine: View {
    let delay: Double
    @State private var across = false

    var body: some View {
        GeometryReader { space in
            LinearGradient(colors: [.white.opacity(0), .white.opacity(0.75), .white.opacity(0)], startPoint: .leading, endPoint: .trailing)
                .frame(width: space.size.height * 1.1, height: space.size.height * 2)
                .rotationEffect(.degrees(20))
                .position(x: across ? space.size.width * 1.3 : -space.size.width * 0.3, y: space.size.height / 2)
        }
        .onAppear { withAnimation(.easeInOut(duration: 0.55).delay(delay)) { across = true } }
    }
}

// Where a flying badge leaves the board and where it belongs in the tray.
struct FlightEnds: PreferenceKey {
    struct Ends {
        var from: Anchor<CGRect>?
        var to: Anchor<CGRect>?
    }
    static let defaultValue = Ends()
    static func reduce(value: inout Ends, nextValue: () -> Ends) {
        let next = nextValue()
        value.from = value.from ?? next.from
        value.to = value.to ?? next.to
    }
}

// Lifts off, swings out and speeds up into the tray.
struct BadgeFlight: View {
    let grade: String
    let from: CGRect
    let to: CGRect
    @State private var away = false

    static let length = 0.4

    nonisolated private func place(_ time: CGFloat) -> CGPoint {
        let swing: CGFloat = from.midX > to.midX ? 70 : -40
        let bend = CGPoint(x: (from.midX + to.midX) / 2 + swing, y: from.midY - 24)
        let rest = 1 - time
        let a = rest * rest, b = 2 * rest * time, c = time * time
        return CGPoint(x: a * from.midX + b * bend.x + c * to.midX, y: a * from.midY + b * bend.y + c * to.midY)
    }

    nonisolated private func scale(_ time: CGFloat) -> CGFloat {
        let end = to.width / max(1, from.width)
        let swell = 0.5 * sin(.pi * min(1, time * 1.4)) * (1 - time)
        return 1 + (end - 1) * time + swell
    }

    var body: some View {
        GradeMark(grade: grade, size: from.width)
            .keyframeAnimator(initialValue: CGFloat(0), trigger: away) { content, time in
                content
                    .scaleEffect(scale(time))
                    .rotationEffect(.degrees(-360 * Double(time)))
                    .position(place(time))
            } keyframes: { _ in
                CubicKeyframe(0.12, duration: Self.length * 0.3)
                CubicKeyframe(1, duration: Self.length * 0.7)
            }
            .onAppear { away = true }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// The grades collected in this puzzle. A slot opens first, then the badge drops in.
struct BadgeTray: View {
    let tokens: [Token]
    let flying: Token?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: -4) {
            // Long lines keep the latest badges.
            ForEach(tokens.suffix(5)) { token in
                let waiting = token == flying
                GradeMark(grade: token.grade, size: 21)
                    .scaleEffect(waiting ? 0.2 : 1)
                    .opacity(waiting ? 0 : 1)
                    .animation(reduceMotion || waiting ? nil : .spring(duration: 0.3, bounce: 0.6), value: waiting)
                    .anchorPreference(key: FlightEnds.self, value: .bounds) {
                        FlightEnds.Ends(to: waiting ? $0 : nil)
                    }
                    .transition(.scale(scale: 0.2).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .spring(duration: 0.28, bounce: 0.35), value: tokens)
    }
}
