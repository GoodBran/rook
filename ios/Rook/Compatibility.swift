import SwiftUI

// Stand-ins for SwiftUI calls that start at iOS 17, with the same names so the views read as usual.
// Delete this file once iOS 17 is the minimum.
extension View {
    // Runs the newest action with the old and new values. The older system call runs the action
    // from before the change, so the new one travels with the value.
    func onChange<Value: Equatable>(of value: Value, initial: Bool = false,
                                    _ action: @escaping (Value, Value) -> Void) -> some View {
        onChange(of: Change(value: value, action: action)) { [value] change in change.action(value, change.value) }
            .onAppear { if initial { action(value, value) } }
    }

    func onChange<Value: Equatable>(of value: Value, initial: Bool = false, _ action: @escaping () -> Void) -> some View {
        onChange(of: value, initial: initial) { _, _ in action() }
    }

    // The flame's hop after a win.
    @ViewBuilder func bounce(_ count: Int) -> some View {
        if #available(iOS 17, *) {
            symbolEffect(.bounce, options: .nonRepeating.speed(1.25), value: count)
        } else {
            keyframeAnimator(initialValue: 1.0, trigger: count) { icon, scale in
                icon.scaleEffect(scale)
            } keyframes: { _ in
                CubicKeyframe(1.22, duration: 0.14)
                SpringKeyframe(1, duration: 0.4, spring: .init(duration: 0.3, bounce: 0.4))
            }
        }
    }
}

private struct Change<Value: Equatable>: Equatable {
    let value: Value
    let action: (Value, Value) -> Void

    static func == (old: Self, new: Self) -> Bool { old.value == new.value }
}

extension ContentTransition {
    // Rolls the digits up or down with the count. iOS 16 only rolls them one way.
    static func count(_ value: Int) -> ContentTransition {
        if #available(iOS 17, *) { .numericText(value: Double(value)) } else { .numericText() }
    }
}

// An easing curve that can also say how far along it is.
struct UnitCurve {
    let start, end: UnitPoint

    func animation(duration: Double) -> Animation {
        .timingCurve(start.x, start.y, end.x, end.y, duration: duration)
    }

    func value(at progress: Double) -> Double {
        func bezier(_ a: Double, _ b: Double, _ t: Double) -> Double {
            3 * (1 - t) * (1 - t) * t * a + 3 * (1 - t) * t * t * b + t * t * t
        }
        // Halve the range until the curve's time matches.
        var low = 0.0, high = 1.0
        for _ in 0..<24 {
            let middle = (low + high) / 2
            if bezier(start.x, end.x, middle) < progress { low = middle } else { high = middle }
        }
        return bezier(start.y, end.y, (low + high) / 2)
    }
}

// The system's empty page, or the same layout where there isn't one.
struct EmptyPage<Actions: View>: View {
    let title: String
    let icon: String
    let text: String
    @ViewBuilder var actions: Actions

    var body: some View {
        if #available(iOS 17, *) {
            ContentUnavailableView {
                Label(title, systemImage: icon)
            } description: {
                Text(text)
            } actions: {
                actions
            }
        } else {
            VStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 48)).foregroundStyle(.secondary)
                    .padding(.bottom, 10)
                    .accessibilityHidden(true)
                Text(title).font(.title2.bold())
                Text(text).font(.subheadline).foregroundStyle(.secondary)
                actions.padding(.top, 14)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 32)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
