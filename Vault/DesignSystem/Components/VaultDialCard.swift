import SwiftUI

/// One goal on the dial: the goal and how much is in it.
struct DialGoal: Identifiable {
    let goal: Goal
    let saved: Int
    var id: Goal.ID { goal.id }
    var progress: Double { VaultMath.progress(saved: saved, target: goal.targetCents) }
}

/// The Home hero: a safe dial. Each goal is a lime arc on the ring; the
/// total sits in the middle. Spin the dial (or tap the ring) to bring a goal
/// under the index mark and the centre shows that goal instead.
struct VaultDialCard: View {
    let totalCents: Int
    let goals: [DialGoal]
    let syncStatus: SyncStatus
    let partnerName: String
    var isEmpty = false
    @Binding var hideAmounts: Bool
    var onAdd: () -> Void
    var onWithdraw: () -> Void
    var onOpenGoal: (Goal.ID) -> Void = { _ in }

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text("Saved together").font(.subheadline).foregroundStyle(VaultColor.textSecondary)
                Spacer()
                SyncPill(status: syncStatus, partnerName: partnerName)
                Button {
                    hideAmounts.toggle()
                } label: {
                    Image(systemName: hideAmounts ? "eye.slash" : "eye")
                        .font(.body)
                        .foregroundStyle(VaultColor.textSecondary)
                        .frame(width: 40, height: 40)
                }
                .accessibilityLabel(hideAmounts ? "Show balance" : "Hide balance")
            }
            .padding(.trailing, -8)

            GoalDial(totalCents: totalCents, goals: goals, isEmpty: isEmpty, onOpenGoal: onOpenGoal)
                .frame(maxWidth: 300)

            HStack(spacing: 10) {
                Button(action: onAdd) {
                    Label("Add deposit", systemImage: "plus")
                }
                .buttonStyle(VaultPrimaryButtonStyle(height: 50))
                if !isEmpty {
                    Button(action: onWithdraw) {
                        Label("Log withdrawal", systemImage: "minus")
                    }
                    .buttonStyle(VaultSecondaryButtonStyle(height: 50))
                }
            }
        }
        .padding(EdgeInsets(top: 12, leading: 18, bottom: 18, trailing: 18))
        .background(VaultColor.card, in: RoundedRectangle(cornerRadius: VaultRadius.hero, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: VaultRadius.hero, style: .continuous)
            .strokeBorder(VaultColor.hairline, lineWidth: 1))
        .shadow(color: .black.opacity(colorScheme == .dark ? 0.5 : 0.08), radius: 22, y: 12)
    }
}

/// The dial itself: rotating ticks and goal arcs under a fixed index mark.
struct GoalDial: View {
    let totalCents: Int
    let goals: [DialGoal]
    var isEmpty = false
    var onOpenGoal: (Goal.ID) -> Void = { _ in }

    /// Degrees, clockwise. 0 puts the gap before the first goal under the mark.
    @State private var rotation = 0.0
    @State private var selected: Int?
    @State private var lastAngle: Double?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
                        Ticks().stroke(VaultColor.textTertiary.opacity(0.55), lineWidth: 1.2)
                        arcs(size: size)
                    }
                    .rotationEffect(.degrees(rotation))
                    center
                        .frame(width: size * 0.62)
                }
                .frame(width: size, height: size)
                .contentShape(Circle())
                .gesture(spin(size: size))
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
        // Leaving Home (another tab, or into a goal) puts the dial back on the total.
        .onDisappear { reset(animated: false) }
    }

    // MARK: Ring

    private func arcs(size: CGFloat) -> some View {
        let lineWidth = size * 0.05
        let inset = size * 0.085 + lineWidth / 2
        let gap = count > 1 ? 0.014 : 0
        return ZStack {
            if count == 0 {
                Circle().stroke(VaultColor.track, lineWidth: lineWidth)
            }
            ForEach(Array(goals.enumerated()), id: \.element.id) { index, item in
                let start = Double(index) / Double(count) + gap / 2
                let end = Double(index + 1) / Double(count) - gap / 2
                let dimmed = selected != nil && selected != index
                ZStack {
                    Circle().trim(from: start, to: end)
                        .stroke(VaultColor.track, style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                    Circle().trim(from: start, to: start + (end - start) * min(max(item.progress, 0), 1))
                        .stroke(VaultColor.progress, style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                        .opacity(dimmed ? 0.35 : 1)
                }
                .rotationEffect(.degrees(-90))
            }
        }
        .padding(inset)
    }

    // MARK: Centre

    @ViewBuilder private var center: some View {
        if let selected, goals.indices.contains(selected) {
            let item = goals[selected]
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
                    MoneyText(cents: item.saved, style: .large, fraction: .never)
                        .foregroundStyle(VaultColor.textPrimary)
                    HStack(spacing: 4) {
                        Text("of")
                        MoneyText(cents: item.goal.targetCents, style: .caption, fraction: .never)
                        Text("·")
                        Text(EntrySheet.percent(min(item.progress, 1)))
                            .foregroundStyle(item.progress > 0 ? VaultColor.progress : VaultColor.textSecondary)
                    }
                    .font(.footnote)
                    .foregroundStyle(VaultColor.textSecondary)
                }
            }
            .buttonStyle(.plain)
            .transition(.opacity)
            .overlay(alignment: .bottom) {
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
                .accessibilityLabel("Show total")
                .offset(y: 40)
                .transition(.opacity)
            }
        } else {
            VStack(spacing: 4) {
                MoneyText(cents: totalCents, style: .large)
                    .foregroundStyle(isEmpty ? VaultColor.textTertiary : VaultColor.textPrimary)
                Text(summary)
                    .font(.footnote)
                    .foregroundStyle(VaultColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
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
        let percent = "\(Int((overall * 100).rounded()))%"
        switch count {
        case 0: return "No goals yet"
        case 1: return "1 goal · \(percent)"
        default: return "\(count) goals · \(percent)"
        }
    }

    private var accessibilityValue: String {
        if let selected, goals.indices.contains(selected) {
            let item = goals[selected]
            return "\(item.goal.name), \(Int((min(item.progress, 1) * 100).rounded())) percent"
        }
        return "Total, \(summary)"
    }

    // MARK: Spinning

    private func spin(size: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                guard count > 0 else { return }
                let c = CGPoint(x: size / 2, y: size / 2)
                let angle = atan2(value.location.y - c.y, value.location.x - c.x) * 180 / .pi
                if let lastAngle {
                    var delta = angle - lastAngle
                    if delta > 180 { delta -= 360 }
                    if delta < -180 { delta += 360 }
                    rotation += delta
                    selected = index(under: rotation)
                }
                lastAngle = angle
            }
            .onEnded { _ in
                lastAngle = nil
                guard count > 0 else { return }
                select(index(under: rotation))
            }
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

/// Fine dial ticks, with a longer one every 30°.
private struct Ticks: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        for i in 0..<72 {
            let a = Double(i) * 5 * .pi / 180
            let length = i % 6 == 0 ? r * 0.055 : r * 0.028
            let dx = sin(a), dy = -cos(a)
            path.move(to: CGPoint(x: c.x + dx * (r - 1), y: c.y + dy * (r - 1)))
            path.addLine(to: CGPoint(x: c.x + dx * (r - 1 - length), y: c.y + dy * (r - 1 - length)))
        }
        return path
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
