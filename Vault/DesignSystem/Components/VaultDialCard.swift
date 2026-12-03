import SwiftUI
import UIKit

/// One goal on the dial: the goal and how much is in it.
struct DialGoal: Identifiable {
    let goal: Goal
    let saved: Int
    var id: Goal.ID { goal.id }
    var progress: Double { VaultMath.progress(saved: saved, target: goal.targetCents) }
    var reached: Bool { progress >= 1 }
}

/// Whole percent, rounded down like the goal cards (99.6% never reads 100%).
private func wholePercent(_ value: Double) -> String {
    "\(Int((min(max(value, 0), 1) * 100).rounded(.down)))%"
}

/// The Home hero: a safe dial. Each goal is a lime arc on the ring, marked by
/// its icon; the total sits in the middle. Spin the dial (or tap the ring) to
/// bring a goal under the index mark and the centre shows that goal instead.
struct VaultDialCard: View {
    let totalCents: Int
    let goals: [DialGoal]
    let syncStatus: SyncStatus
    let partnerName: String
    var isEmpty = false
    @Binding var hideAmounts: Bool
    var onOpenGoal: (Goal.ID) -> Void = { _ in }
    var onSelect: (Goal.ID?) -> Void = { _ in }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 14) {
            header
            GoalDial(totalCents: totalCents, goals: goals, isEmpty: isEmpty,
                     onOpenGoal: onOpenGoal, onSelect: onSelect)
                .frame(maxWidth: 300)
        }
        .padding(EdgeInsets(top: 12, leading: 18, bottom: 22, trailing: 18))
        .background(VaultColor.card, in: RoundedRectangle(cornerRadius: VaultRadius.hero, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: VaultRadius.hero, style: .continuous)
            .strokeBorder(VaultColor.hairline, lineWidth: 1))
        .shadow(color: .black.opacity(colorScheme == .dark ? 0.5 : 0.08), radius: 22, y: 12)
    }

    /// One row normally; at accessibility text sizes the sync pill moves to
    /// its own line so nothing wraps letter by letter.
    @ViewBuilder private var header: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    title
                    Spacer(minLength: 8)
                    eye
                }
                SyncPill(status: syncStatus, partnerName: partnerName)
            }
            .padding(.trailing, -8)
        } else {
            HStack {
                title
                Spacer()
                SyncPill(status: syncStatus, partnerName: partnerName)
                eye
            }
            .padding(.trailing, -8)
        }
    }

    private var title: some View {
        Text("Saved together").font(.subheadline).foregroundStyle(VaultColor.textSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
    }

    private var eye: some View {
        Button {
            hideAmounts.toggle()
        } label: {
            Image(systemName: hideAmounts ? "eye.slash" : "eye")
                .font(.body)
                .foregroundStyle(VaultColor.textSecondary)
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel(hideAmounts ? "Show balance" : "Hide balance")
    }
}

/// The dial itself: rotating ticks, goal arcs and goal icons under a fixed
/// index mark.
struct GoalDial: View {
    let totalCents: Int
    let goals: [DialGoal]
    var isEmpty = false
    var onOpenGoal: (Goal.ID) -> Void = { _ in }
    var onSelect: (Goal.ID?) -> Void = { _ in }

    /// Degrees, clockwise. 0 puts the gap before the first goal under the mark.
    @State private var rotation = 0.0
    @State private var selected: Int?
    @State private var lastAngle: Double?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Until someone spins the dial on this phone, the summary line says how.
    @AppStorage("dial.hasSpun") private var hasSpun = false
    /// The dial nudges itself once, ever, to show that it turns.
    @AppStorage("dial.hasWiggled") private var hasWiggled = false

    private var count: Int { goals.count }
    private var segment: Double { 360 / Double(max(count, 1)) }

    var body: some View {
        VStack(spacing: 4) {
            IndexMark()
                .fill(VaultColor.textPrimary)
                .frame(width: 14, height: 9)
                .opacity(count == 0 ? 0 : 1)
            GeometryReader { geo in
                let size = min(geo.size.width, geo.size.height)
                ZStack {
                    ZStack {
                        Ticks(skipping: count > 0 ? (0..<count).map { (Double($0) + 0.5) * segment } : [])
                            .stroke(VaultColor.textTertiary.opacity(0.55), lineWidth: 1.2)
                        arcs(size: size)
                    }
                    .rotationEffect(.degrees(rotation))
                    icons(size: size)
                    center
                        .frame(width: size * 0.6)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                }
                .frame(width: size, height: size)
                .contentShape(Circle())
                .gesture(SpinPan(onChanged: { spin(to: $0, size: size) }, onEnded: settle))
                .onTapGesture { step() }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .aspectRatio(1, contentMode: .fit)
        }
        .sensoryFeedback(.selection, trigger: selected)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Savings dial")
        .accessibilityValue(accessibilityValue)
        .accessibilityHint(count > 0 ? "Swipe up or down to move between goals" : "")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: step()
            case .decrement: step(back: true)
            @unknown default: break
            }
        }
        .accessibilityAction(named: "Open goal") {
            if let selected, goals.indices.contains(selected) { onOpenGoal(goals[selected].id) }
        }
        .onChange(of: count) { _, _ in reset(animated: false) }
        .onChange(of: selected) { _, index in
            if index != nil { hasSpun = true }
            onSelect(index.flatMap { goals.indices.contains($0) ? goals[$0].id : nil })
        }
        .task { await wiggleOnce() }
        // Leaving Home (another tab, or into a goal) puts the dial back on the total.
        .onDisappear { reset(animated: false) }
    }

    // MARK: Ring

    private func ringWidth(_ size: CGFloat) -> CGFloat { size * 0.05 }
    private func ringInset(_ size: CGFloat) -> CGFloat { size * 0.1 + ringWidth(size) / 2 }

    private func arcs(size: CGFloat) -> some View {
        let lineWidth = ringWidth(size)
        let radius = size / 2 - ringInset(size)
        // Round caps reach half a line width past each end, so the gap
        // allows for both caps plus a few points of air.
        let gap = count > 1 ? Double((lineWidth + 6) / (2 * .pi * radius)) : 0
        let style = StrokeStyle(lineWidth: lineWidth, lineCap: .round)
        return ZStack {
            if count == 0 {
                Circle().stroke(VaultColor.track, lineWidth: lineWidth)
            }
            ForEach(Array(goals.enumerated()), id: \.element.id) { index, item in
                let start = Double(index) / Double(count) + gap / 2
                let end = Double(index + 1) / Double(count) - gap / 2
                let fill = min(max(item.progress, 0), 1)
                let dimmed = selected != nil && selected != index
                ZStack {
                    Circle().trim(from: start, to: count == 1 ? 1 : end)
                        .stroke(VaultColor.track, style: style)
                    if fill > 0 {
                        Circle().trim(from: start, to: start + (end - start) * fill)
                            .stroke(VaultColor.progress, style: style)
                            .opacity(dimmed ? 0.35 : 1)
                    }
                }
                .rotationEffect(.degrees(-90))
            }
        }
        .padding(ringInset(size))
    }

    /// Each goal's symbol rides between the ticks and its arc, staying upright
    /// as the dial turns. A reached goal shows a lime check instead.
    private func icons(size: CGFloat) -> some View {
        let radius = size / 2 - size * 0.065
        let badge = max(22, size * 0.075)
        return ZStack {
            ForEach(Array(goals.enumerated()), id: \.element.id) { index, item in
                let isSelected = selected == index
                Image(systemName: item.reached ? "checkmark" : item.goal.icon.symbol)
                    .font(.system(size: badge * 0.5, weight: item.reached ? .bold : .medium))
                    .foregroundStyle(item.reached ? VaultColor.progress
                                     : (selected == nil || isSelected ? VaultColor.textPrimary : VaultColor.textTertiary))
                    .frame(width: badge, height: badge)
                    .background(VaultColor.card, in: Circle())
                    .modifier(Orbit(angle: (Double(index) + 0.5) * segment + rotation, radius: radius))
            }
        }
        .frame(width: size, height: size)
        .allowsHitTesting(false)
    }

    // MARK: Centre

    @ViewBuilder private var center: some View {
        if let selected, goals.indices.contains(selected) {
            let item = goals[selected]
            VStack(spacing: 4) {
                Button { onOpenGoal(item.id) } label: {
                    VStack(spacing: 4) {
                        HStack(spacing: 5) {
                            Image(systemName: item.goal.icon.symbol)
                            Text(item.goal.name).lineLimit(1)
                            Image(systemName: "chevron.right").font(.caption2.weight(.bold))
                                .foregroundStyle(VaultColor.textTertiary)
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(VaultColor.textPrimary)
                        .minimumScaleFactor(0.7)
                        MoneyText(cents: item.saved, style: .large, fraction: .never)
                            .foregroundStyle(VaultColor.textPrimary)
                        HStack(spacing: 4) {
                            Text("of")
                            MoneyText(cents: item.goal.targetCents, style: .caption, fraction: .never)
                            Text("·")
                            Text(item.reached ? "Reached" : wholePercent(item.progress))
                                .foregroundStyle(item.progress > 0 ? VaultColor.progress : VaultColor.textSecondary)
                        }
                        .font(.footnote)
                        .foregroundStyle(VaultColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    }
                }
                .buttonStyle(.plain)
                Button { reset() } label: {
                    Label("Total", systemImage: "arrow.uturn.backward")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(VaultColor.accent)
                        .padding(.horizontal, 10)
                        .frame(minHeight: 28)
                        .background(VaultColor.raised, in: Capsule())
                        .contentShape(Rectangle().inset(by: -8))
                }
                .buttonStyle(.plain)
                .padding(.top, 6)
                .accessibilityLabel("Show total")
            }
            .transition(.opacity)
        } else {
            VStack(spacing: 4) {
                MoneyText(cents: totalCents, style: .large)
                    .foregroundStyle(isEmpty ? VaultColor.textTertiary : VaultColor.textPrimary)
                Text(summary)
                    .font(.footnote)
                    .foregroundStyle(VaultColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .transition(.opacity)
        }
    }

    /// Overall progress across goals; each goal counts up to its target.
    private var overall: Double {
        let target = goals.reduce(0) { $0 + $1.goal.targetCents }
        guard target > 0 else { return 0 }
        let saved = goals.reduce(0) { $0 + min(max($1.saved, 0), $1.goal.targetCents) }
        return Double(saved) / Double(target)
    }

    private var summary: String {
        if count > 0 && !hasSpun { return "Spin to see goals" }
        switch count {
        case 0: return "No goals yet"
        case 1: return "1 goal · \(wholePercent(overall))"
        default: return "\(count) goals · \(wholePercent(overall))"
        }
    }

    /// First time on this phone: turn a little past the first goal and settle
    /// back, so the dial reads as something that turns.
    private func wiggleOnce() async {
        guard count > 1, !hasWiggled, !reduceMotion else { return }
        try? await Task.sleep(for: .milliseconds(700))
        guard selected == nil, lastAngle == nil else { return }
        hasWiggled = true
        withAnimation(.easeOut(duration: 0.35)) { rotation = -18 }
        try? await Task.sleep(for: .milliseconds(380))
        guard selected == nil, lastAngle == nil else { return }
        withAnimation(.spring(duration: 0.6, bounce: 0.4)) { rotation = 0 }
    }

    private var accessibilityValue: String {
        if let selected, goals.indices.contains(selected) {
            let item = goals[selected]
            return "\(item.goal.name), \(item.reached ? "reached" : wholePercent(item.progress))"
        }
        let goalsLine = count == 0 ? "no goals yet" : "\(count) goal\(count == 1 ? "" : "s"), \(wholePercent(overall))"
        return "Total, \(goalsLine)"
    }

    // MARK: Spinning

    private func spin(to location: CGPoint, size: CGFloat) {
        guard count > 0 else { return }
        let angle = atan2(location.y - size / 2, location.x - size / 2) * 180 / .pi
        if let lastAngle {
            var delta = angle - lastAngle
            if delta > 180 { delta -= 360 }
            if delta < -180 { delta += 360 }
            rotation += delta
            selected = index(under: rotation)
        }
        lastAngle = angle
    }

    private func settle() {
        lastAngle = nil
        guard count > 0, selected != nil else { return }
        select(index(under: rotation))
    }

    /// The goal whose arc sits under the index mark at a rotation.
    private func index(under rotation: Double) -> Int {
        var a = (-rotation).truncatingRemainder(dividingBy: 360)
        if a < 0 { a += 360 }
        return min(Int(a / segment), count - 1)
    }

    /// Tap the ring or swipe in VoiceOver: next goal, then back to the total.
    private func step(back: Bool = false) {
        guard count > 0 else { return }
        if back {
            if let selected, selected > 0 { select(selected - 1) }
            else if selected == 0 { reset() }
            else { select(count - 1) }
        } else {
            if let selected, selected + 1 < count { select(selected + 1) }
            else if selected != nil { reset() }
            else { select(0) }
        }
    }

    private func select(_ index: Int) {
        var target = -(Double(index) + 0.5) * segment
        target += ((rotation - target) / 360).rounded() * 360
        animate { rotation = target; selected = index }
    }

    private func reset(animated: Bool = true) {
        let target = ((rotation - segment / 2) / 360).rounded() * 360
        if animated { animate { rotation = target; selected = nil } }
        else { rotation = 0; selected = nil }
    }

    private func animate(_ change: () -> Void) {
        if reduceMotion { change() } else { withAnimation(.spring(duration: 0.45, bounce: 0.25), change) }
    }
}

/// A pan that only starts on a mostly sideways drag, so a vertical swipe that
/// lands on the dial still scrolls Home. Once it starts, it follows the
/// finger all the way round.
private struct SpinPan: UIGestureRecognizerRepresentable {
    var onChanged: (CGPoint) -> Void
    var onEnded: () -> Void

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed: onChanged(context.converter.localLocation)
        case .ended, .cancelled, .failed: onEnded()
        default: break
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            let v = pan.velocity(in: pan.view)
            return abs(v.x) > abs(v.y)
        }

        /// The page's scroll waits for this pan to decide, which it does on
        /// the first movement: sideways spins the dial, anything else scrolls.
        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            other.view is UIScrollView
        }
    }
}

/// Moves a view round a circle; animates along the arc, not across it.
private struct Orbit: GeometryEffect {
    var angle: Double
    var radius: CGFloat

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let a = angle * .pi / 180
        return ProjectionTransform(CGAffineTransform(translationX: radius * sin(a), y: -radius * cos(a)))
    }
}

/// Fine dial ticks, with a longer one every 30°. Ticks near a goal's icon are
/// left out so the icon sits in clear space.
private struct Ticks: Shape {
    var skipping: [Double] = []

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        for i in 0..<72 {
            let degrees = Double(i) * 5
            if skipping.contains(where: { abs(Self.distance(degrees, $0)) < 7 }) { continue }
            let a = degrees * .pi / 180
            let length = i % 6 == 0 ? r * 0.055 : r * 0.028
            let dx = sin(a), dy = -cos(a)
            path.move(to: CGPoint(x: c.x + dx * (r - 1), y: c.y + dy * (r - 1)))
            path.addLine(to: CGPoint(x: c.x + dx * (r - 1 - length), y: c.y + dy * (r - 1 - length)))
        }
        return path
    }

    private static func distance(_ a: Double, _ b: Double) -> Double {
        var d = (a - b).truncatingRemainder(dividingBy: 360)
        if d > 180 { d -= 360 }
        if d < -180 { d += 360 }
        return d
    }
}

/// The fixed index mark above the dial, pointing down.
private struct IndexMark: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
