import SwiftUI

/// A label with its value or control, as used in the add and move sheets.
/// Side by side normally; at accessibility text sizes the value moves under
/// the label so neither has to squeeze into half the width.
struct DetailRow<Content: View>: View {
    let label: String
    var minHeight: CGFloat = 48
    @ViewBuilder var content: Content
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 6) {
                Text(label)
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 10)
        } else {
            HStack {
                Text(label)
                Spacer(minLength: 12)
                content
            }
            .frame(minHeight: minHeight)
        }
    }
}

/// A row of chips that never wraps text inside a chip: when they don't fit
/// side by side, they stack.
struct ChipRow<Content: View>: View {
    var spacing: CGFloat = 8
    var alignment: HorizontalAlignment = .leading
    @ViewBuilder var content: Content

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: spacing) { content }
            VStack(alignment: alignment, spacing: spacing) { content }
        }
    }
}
