import UIKit

/// The create button's icon when it sits inside the tab bar: a raised accent
/// circle with a white glyph, so it reads as an action rather than a fifth
/// destination.
///
/// Drawn as an original-rendering image because a tab bar tints every
/// template image the same; this keeps its own colours whether or not it is
/// selected, and the large content viewer shows the same picture.
@MainActor
enum PlantBarIcon {
    static let diameter: CGFloat = 34

    private static var cache: [Bool: UIImage] = [:]

    static func image(writes: Bool) -> UIImage {
        if let cached = cache[writes] { return cached }
        let image = render(symbol: writes ? "square.and.pencil" : "plus")
        cache[writes] = image
        return image
    }

    private static func render(symbol: String) -> UIImage {
        let shadowRoom: CGFloat = 3
        let side = diameter + shadowRoom * 2
        let accent = UIColor(named: "AccentColor") ?? .systemGreen
        let format = UIGraphicsImageRendererFormat.preferred()
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { ctx in
            let circle = CGRect(x: shadowRoom, y: shadowRoom - 1, width: diameter, height: diameter)
            let cg = ctx.cgContext
            cg.saveGState()
            cg.setShadow(offset: CGSize(width: 0, height: 1.5), blur: 3,
                         color: UIColor.black.withAlphaComponent(0.22).cgColor)
            accent.setFill()
            UIBezierPath(ovalIn: circle).fill()
            cg.restoreGState()

            let config = UIImage.SymbolConfiguration(pointSize: symbol == "plus" ? 17 : 15, weight: .bold)
            if let glyph = UIImage(systemName: symbol, withConfiguration: config)?
                .withTintColor(.white, renderingMode: .alwaysOriginal) {
                let size = glyph.size
                glyph.draw(in: CGRect(x: circle.midX - size.width / 2, y: circle.midY - size.height / 2,
                                      width: size.width, height: size.height))
            }
        }
        return image.withRenderingMode(.alwaysOriginal)
    }
}
