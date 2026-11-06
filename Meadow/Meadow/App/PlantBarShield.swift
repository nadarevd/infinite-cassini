import UIKit
import SwiftUI

/// Catches touches on the in-bar plant item before the tab bar sees them.
///
/// The iOS 26 tab bar starts sliding its glass selection capsule on touch
/// down, before SwiftUI's selection binding is ever asked, so refusing the
/// selection afterwards still showed the capsule lunge toward the button and
/// snap back. This view sits above the bar (a sibling, not a subview, so the
/// bar's own gesture recognizers never receive the touch) over the middle
/// item, follows the bar's frame, visibility and minimizing every frame, and
/// runs the plant action itself.
///
/// It is invisible and hidden from accessibility: VoiceOver still reads and
/// activates the real tab item, whose selection the binding turns into the
/// same action, and the bar's large content viewer keeps working through the
/// shield's own interaction.
struct PlantBarShield: UIViewRepresentable {
    var title: String
    var image: UIImage
    var action: () -> Void

    func makeUIView(context: Context) -> Anchor {
        Anchor()
    }

    func updateUIView(_ anchor: Anchor, context: Context) {
        anchor.shield.action = action
        anchor.shield.largeContentTitle = title
        anchor.shield.largeContentImage = image
    }

    static func dismantleUIView(_ anchor: Anchor, coordinator: ()) {
        anchor.shield.detach()
    }

    /// A zero-size view placed in the hierarchy only to find the window.
    final class Anchor: UIView {
        let shield = Shield()

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil { shield.attach(near: self) } else { shield.detach() }
        }
    }

    final class Shield: UIControl, UILargeContentViewerInteractionDelegate {
        var action: () -> Void = {}
        private weak var tabBar: UITabBar?
        private var link: CADisplayLink?
        private weak var anchor: UIView?

        override init(frame: CGRect) {
            super.init(frame: frame)
            backgroundColor = .clear
            isAccessibilityElement = false
            accessibilityElementsHidden = true
            showsLargeContentViewer = true
            scalesLargeContentImage = false
            addInteraction(UILargeContentViewerInteraction(delegate: self))
            addTarget(self, action: #selector(tapped), for: .touchUpInside)
        }

        required init?(coder: NSCoder) { fatalError() }

        @objc private func tapped() { action() }

        func attach(near anchor: UIView) {
            self.anchor = anchor
            guard link == nil else { return }
            let link = CADisplayLink(target: self, selector: #selector(sync))
            link.add(to: .main, forMode: .common)
            self.link = link
            sync()
        }

        func detach() {
            link?.invalidate()
            link = nil
            removeFromSuperview()
        }

        @objc private func sync() {
            if tabBar == nil || tabBar?.window == nil {
                tabBar = anchor?.window.flatMap { Self.findTabBar(in: $0) }
            }
            guard let bar = tabBar, let host = bar.superview else {
                isHidden = true
                return
            }
            if superview !== host || host.subviews.last !== self {
                host.addSubview(self)
            }
            let visible = bar.window != nil && !bar.isHidden && bar.alpha > 0.01
                && !(bar.layer.presentation()?.opacity ?? 1).isLess(than: 0.01)
            // A minimized bar (scrolled down) has no middle item; let it be.
            let item = Self.middleItemFrame(in: bar)
            guard visible, let item else {
                isHidden = true
                return
            }
            isHidden = false
            let target = bar.convert(item, to: host)
            if self.frame != target { self.frame = target }
        }

        /// The middle of five evenly spaced item buttons, from the bar's own
        /// item views so it follows the platter wherever iOS draws it.
        private static func middleItemFrame(in bar: UITabBar) -> CGRect? {
            let items = itemViews(in: bar)
            guard items.count == 5 else { return nil }
            let sorted = items.sorted { $0.frame.midX < $1.frame.midX }
            let middle = sorted[2]
            guard middle.bounds.width > 20 else { return nil }
            return middle.convert(middle.bounds, to: bar)
        }

        /// Item views are the bar's descendants that are controls, wide
        /// enough to be a button, and in a row.
        private static func itemViews(in bar: UITabBar) -> [UIView] {
            var best: [UIView] = []
            func walk(_ view: UIView) {
                let controls = view.subviews.filter { $0 is UIControl && !$0.isHidden && $0.bounds.width > 20 }
                if controls.count > best.count { best = controls }
                view.subviews.forEach(walk)
            }
            walk(bar)
            return best
        }

        private static func findTabBar(in view: UIView) -> UITabBar? {
            if let bar = view as? UITabBar, !bar.isHidden { return bar }
            for sub in view.subviews {
                if let bar = findTabBar(in: sub) { return bar }
            }
            return nil
        }

        func largeContentViewerInteraction(_ interaction: UILargeContentViewerInteraction,
                                           didEndOn item: UILargeContentViewerItem?, at point: CGPoint) {
            if bounds.contains(point) { action() }
        }
    }
}
