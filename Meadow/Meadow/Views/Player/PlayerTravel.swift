import CoreGraphics

/// The player's shape at any height between the pill and the page.
///
/// Every size is a rectangle on screen: the pill's is wherever the tab bar's
/// accessory put it, the card's sits above the bar, and the page's is the
/// screen. Between two of them the rectangle and its corners blend on the one
/// height a drag drives, so the card grows out of the pill and into the page
/// rather than appearing on top of either. Plain values in and out, so the
/// resting frames are tested without a view.
struct PlayerTravel {
    /// The card's height at default text sizes. At accessibility sizes the
    /// card grows to fit its content (see `SeedPlayer.cardHeight`).
    static let cardHeight: CGFloat = 186
    /// Figma's 367 of 402: the tab bar's own margins.
    static let sideMargin: CGFloat = 17.5
    static let cardCornerRadius: CGFloat = 20
    /// Close to the display's own corners on current Pro phones, so the page
    /// reads as the screen rather than a card inside it.
    static let screenCornerRadius: CGFloat = 55
    /// How far the accessory's glass reaches past the content frame it
    /// reports: about 4pt above and below in the expanded slot, 8pt inline.
    static let expandedBleed: CGFloat = 4
    static let inlineBleed: CGFloat = 8
    /// Clear air between the card and the bar under it.
    static let gap: CGFloat = 8

    let pill: CGRect
    let card: CGRect
    let page: CGRect

    /// - Parameters:
    ///   - accessory: where the pill is. Nil when nothing plays, and the card
    ///     opens with no pill to grow from.
    ///   - tabBarInset: the tab bar's room at the bottom, for that case.
    ///   - cardHeight: the card's height, taller at accessibility sizes.
    init(screen: CGSize, accessory: SeedPlayer.AccessorySlot?, tabBarInset: CGFloat,
         cardHeight: CGFloat = PlayerTravel.cardHeight) {
        let cardBottom: CGFloat
        switch accessory {
        case .some(let slot) where slot.isInline:
            // Above the minimized bar, which the inline pill sits inside.
            cardBottom = slot.frame.minY - Self.inlineBleed - Self.gap
        case .some(let slot):
            // Over the pill it grew from, glass and all.
            cardBottom = slot.frame.maxY + Self.expandedBleed
        case nil:
            cardBottom = screen.height - tabBarInset - Self.gap
        }
        card = CGRect(x: Self.sideMargin, y: cardBottom - cardHeight,
                      width: screen.width - 2 * Self.sideMargin, height: cardHeight)
        pill = accessory?.frame ?? CGRect(x: card.minX, y: cardBottom - 50, width: card.width, height: 50)
        page = CGRect(origin: .zero, size: screen)
    }

    func height(at detent: SeedPlayer.Detent) -> CGFloat {
        switch detent {
        case .hidden: 0
        case .pill: pill.height
        case .card: card.height
        case .page: page.height
        }
    }

    struct Shape: Equatable {
        var frame: CGRect
        var cornerRadius: CGFloat
        /// 0 at the pill, 1 at the card.
        var toCard: CGFloat
        /// 0 at the card, 1 at the page.
        var toPage: CGFloat
    }

    func shape(height: CGFloat) -> Shape {
        let toCard = Self.progress(height, from: pill.height, to: card.height)
        let toPage = Self.progress(height, from: card.height, to: page.height)
        if toPage > 0 {
            return Shape(frame: Self.blend(card, page, toPage),
                         cornerRadius: Self.blend(Self.cardCornerRadius, Self.screenCornerRadius, toPage),
                         toCard: 1, toPage: toPage)
        }
        return Shape(frame: Self.blend(pill, card, toCard),
                     cornerRadius: Self.blend(pill.height / 2, Self.cardCornerRadius, toCard),
                     toCard: toCard, toPage: 0)
    }

    private static func progress(_ value: CGFloat, from low: CGFloat, to high: CGFloat) -> CGFloat {
        high > low ? min(max((value - low) / (high - low), 0), 1) : 0
    }

    private static func blend(_ start: CGFloat, _ end: CGFloat, _ fraction: CGFloat) -> CGFloat {
        start + (end - start) * fraction
    }

    private static func blend(_ start: CGRect, _ end: CGRect, _ fraction: CGFloat) -> CGRect {
        CGRect(x: blend(start.minX, end.minX, fraction), y: blend(start.minY, end.minY, fraction),
               width: blend(start.width, end.width, fraction), height: blend(start.height, end.height, fraction))
    }
}
