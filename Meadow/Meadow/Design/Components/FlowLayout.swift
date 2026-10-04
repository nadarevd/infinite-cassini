import SwiftUI

/// Places its children left to right and starts a new line when the next one
/// would not fit, like words in a paragraph.
///
/// A child wider than the whole line is offered the line's width, so it can
/// truncate instead of pushing the layout off screen.
struct FlowLayout: Layout {
    var spacing: CGFloat = Meadow.Space.m
    var lineSpacing: CGFloat = Meadow.Space.xs

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        let frames = Self.frames(for: sizes(subviews, maxWidth: maxWidth), maxWidth: maxWidth,
                                 spacing: spacing, lineSpacing: lineSpacing)
        let width = frames.map(\.maxX).max() ?? 0
        let height = frames.map(\.maxY).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = sizes(subviews, maxWidth: bounds.width)
        let frames = Self.frames(for: sizes, maxWidth: bounds.width, spacing: spacing, lineSpacing: lineSpacing)
        for (subview, frame) in zip(subviews, frames) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                          proposal: ProposedViewSize(frame.size))
        }
    }

    private func sizes(_ subviews: Subviews, maxWidth: CGFloat) -> [CGSize] {
        subviews.map { subview in
            let ideal = subview.sizeThatFits(.unspecified)
            guard ideal.width > maxWidth else { return ideal }
            return subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
        }
    }

    /// Where each child goes, in order. Pure, so the line breaking is tested
    /// without a view. Children on one line share its top edge.
    static func frames(for sizes: [CGSize], maxWidth: CGFloat,
                       spacing: CGFloat, lineSpacing: CGFloat) -> [CGRect] {
        var frames: [CGRect] = []
        var cursorX: CGFloat = 0
        var cursorY: CGFloat = 0
        var lineHeight: CGFloat = 0
        for size in sizes {
            let width = min(size.width, maxWidth)
            if cursorX > 0, cursorX + width > maxWidth {
                cursorX = 0
                cursorY += lineHeight + lineSpacing
                lineHeight = 0
            }
            frames.append(CGRect(x: cursorX, y: cursorY, width: width, height: size.height))
            cursorX += width + spacing
            lineHeight = max(lineHeight, size.height)
        }
        return frames
    }
}
