import SwiftUI

// SwiftUI's keyframe animator starts at iOS 17. This one has the same names and follows the
// same curves, and the tests compare the two. Delete this file once iOS 17 is the minimum.
struct Spring {
    var duration = 0.5
    var bounce = 0.0

    // Where the spring is after `time`, and how fast it moves.
    func motion(from start: Double, to end: Double, velocity: Double, time: Double) -> (value: Double, velocity: Double) {
        let pull = 2 * .pi / duration, damping = 1 - bounce, offset = start - end
        guard damping < 1 else {
            let push = velocity + pull * offset, fade = exp(-pull * time)
            return (end + (offset + push * time) * fade, (push - pull * (offset + push * time)) * fade)
        }
        let decay = damping * pull, swing = pull * (1 - damping * damping).squareRoot()
        let push = (velocity + decay * offset) / swing, fade = exp(-decay * time)
        let wave = cos(swing * time), side = sin(swing * time)
        return (end + fade * (offset * wave + push * side),
                fade * ((push * swing - decay * offset) * wave - (offset * swing + decay * push) * side))
    }
}

protocol Keyframe {
    var to: Double { get }
    var duration: Double { get }
}

struct MoveKeyframe: Keyframe {
    let to: Double, duration = 0.0
    init(_ to: Double) { self.to = to }
}

struct LinearKeyframe: Keyframe {
    let to, duration: Double
    init(_ to: Double, duration: Double) { (self.to, self.duration) = (to, duration) }
}

struct CubicKeyframe: Keyframe {
    let to, duration: Double
    init(_ to: Double, duration: Double) { (self.to, self.duration) = (to, duration) }
}

struct SpringKeyframe: Keyframe {
    let to, duration: Double
    let spring: Spring
    init(_ to: Double, duration: Double, spring: Spring) { (self.to, self.duration, self.spring) = (to, duration, spring) }
}

// One number over time.
struct KeyframeCurve {
    private struct Segment {
        let start, duration: Double
        let motion: (Double) -> (value: Double, velocity: Double)
    }

    private var segments: [Segment] = []
    private let initial: Double
    private(set) var duration = 0.0

    init(from initial: Double, _ frames: [Keyframe]) {
        self.initial = initial
        var from = initial, target = initial, speed = 0.0
        for (index, frame) in frames.enumerated() {
            let start = from, entry = speed, to = frame.to, length = frame.duration
            let motion: (Double) -> (value: Double, velocity: Double)
            switch frame {
            case let frame as SpringKeyframe:
                motion = { frame.spring.motion(from: start, to: to, velocity: entry, time: $0) }
            case is CubicKeyframe:
                let exit = Self.exit(frame, from: start, next: index + 1 < frames.count ? frames[index + 1] : nil)
                motion = { Self.cubic(from: start, to: to, entry: entry, exit: exit, duration: length, time: $0) }
            case is LinearKeyframe:
                // A spring may stop just short of its target. The system passes on the speed between the targets.
                let slope = (to - start) / length, planned = (to - target) / length
                motion = { (start + slope * $0, planned) }
            default:
                motion = { _ in (to, 0) }
            }
            segments.append(Segment(start: duration, duration: length, motion: motion))
            (from, speed) = motion(length)
            target = to
            duration += length
        }
    }

    func value(at time: Double) -> Double {
        guard time >= 0, let segment = segments.last(where: { $0.start <= time }) else { return initial }
        return segment.motion(min(time - segment.start, segment.duration)).value
    }

    // The speed that carries a cubic smoothly into whatever comes next.
    private static func exit(_ frame: Keyframe, from: Double, next: Keyframe?) -> Double {
        switch next {
        case let next as LinearKeyframe: (next.to - frame.to) / next.duration
        case let next as CubicKeyframe: (next.to - from) / (frame.duration + next.duration)
        case let next as SpringKeyframe: (next.to - from) / (2 * frame.duration)
        default: 0
        }
    }

    private static func cubic(from: Double, to: Double, entry: Double, exit: Double,
                              duration: Double, time: Double) -> (value: Double, velocity: Double) {
        let part = time / duration, change = to - from
        let a = (entry + exit) * duration - 2 * change
        let b = 3 * change - (2 * entry + exit) * duration
        let c = entry * duration
        return (from + part * (c + part * (b + part * a)), (c + part * (2 * b + 3 * part * a)) / duration)
    }
}

// The number types a track can animate.
protocol KeyframeNumber {
    init(_ value: Double)
    var number: Double { get }
}
extension Double: KeyframeNumber { var number: Double { self } }
extension CGFloat: KeyframeNumber { var number: Double { Double(self) } }

struct KeyframeTrack<Root> {
    fileprivate let curve: (Root) -> KeyframeCurve
    fileprivate let apply: (inout Root, Double) -> Void

    init<Number: KeyframeNumber>(_ path: WritableKeyPath<Root, Number>, @KeyframeTrackBuilder _ frames: () -> [Keyframe]) {
        self.init(path, frames())
    }

    fileprivate init<Number: KeyframeNumber>(_ path: WritableKeyPath<Root, Number>, _ frames: [Keyframe]) {
        curve = { KeyframeCurve(from: $0[keyPath: path].number, frames) }
        apply = { $0[keyPath: path] = Number($1) }
    }
}

@resultBuilder
enum KeyframeTrackBuilder {
    static func buildBlock(_ frames: Keyframe...) -> [Keyframe] { frames }
}

// Takes tracks, or bare keyframes when the value is a single number.
@resultBuilder
enum KeyframesBuilder<Value> {
    static func buildExpression(_ track: KeyframeTrack<Value>) -> KeyframeTrack<Value> { track }
    static func buildExpression(_ frame: Keyframe) -> Keyframe { frame }
    static func buildBlock(_ tracks: KeyframeTrack<Value>...) -> [KeyframeTrack<Value>] { tracks }
    static func buildBlock(_ frames: Keyframe...) -> [KeyframeTrack<Value>] where Value: KeyframeNumber {
        [KeyframeTrack(\.self, frames)]
    }
}

struct KeyframeTimeline<Value> {
    private let initial: Value
    private let tracks: [(curve: KeyframeCurve, apply: (inout Value, Double) -> Void)]
    let duration: Double

    init(initialValue: Value, tracks: [KeyframeTrack<Value>]) {
        initial = initialValue
        self.tracks = tracks.map { ($0.curve(initialValue), $0.apply) }
        duration = self.tracks.map(\.curve.duration).max() ?? 0
    }

    func value(time: Double) -> Value {
        tracks.reduce(into: initial) { value, track in track.apply(&value, track.curve.value(at: time)) }
    }
}

// Plays once each time the trigger changes and then holds the last frame.
struct KeyframeAnimator<Value, Trigger: Equatable, Content: View>: View {
    let initialValue: Value
    let trigger: Trigger
    @ViewBuilder let content: (Value) -> Content
    @KeyframesBuilder<Value> let keyframes: (Value) -> [KeyframeTrack<Value>]

    private struct Run {
        let start: Date
        let timeline: KeyframeTimeline<Value>

        func value(at date: Date) -> Value { timeline.value(time: date.timeIntervalSince(start)) }
    }
    @State private var run: Run?
    @State private var playing = false

    var body: some View {
        TimelineView(.animation(paused: !playing)) { timeline in
            content(run?.value(at: playing ? timeline.date : .distantFuture) ?? initialValue)
        }
        .onChange(of: trigger) {
            let now = Date.now
            let current = run?.value(at: now) ?? initialValue
            run = Run(start: now, timeline: KeyframeTimeline(initialValue: current, tracks: keyframes(current)))
            playing = true
        }
        .task(id: run?.start) {
            guard let run else { return }
            // One more frame, so the last one is drawn before the clock stops.
            do { try await Task.sleep(for: .seconds(run.timeline.duration + 0.02)) } catch { return }
            playing = false
        }
    }
}

extension View {
    func keyframeAnimator<Value, Trigger: Equatable, Content: View>(
        initialValue: Value, trigger: Trigger, @ViewBuilder content: @escaping (Self, Value) -> Content,
        @KeyframesBuilder<Value> keyframes: @escaping (Value) -> [KeyframeTrack<Value>]
    ) -> some View {
        KeyframeAnimator(initialValue: initialValue, trigger: trigger, content: { content(self, $0) }, keyframes: keyframes)
    }
}
