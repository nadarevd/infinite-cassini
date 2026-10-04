import Foundation

/// How far away something is, in words people read at a glance.
///
/// One formatter for every distance the app shows. The player's chip used
/// `String(format: "%.1f km")`, so a seed on another continent read
/// "5728.4 km", which the chip then truncated to "5728.4…" and lost the unit.
/// Precision now falls as the distance grows, and big numbers are grouped.
enum DistanceText {
    /// "350 m" under a kilometre, "2.4 km" under ten, then whole kilometres
    /// with the locale's grouping ("5,728 km").
    static func format(_ metres: Double, locale: Locale = .current) -> String {
        let metres = metres.isFinite ? max(0, metres) : 0
        let wholeMetres = metres.rounded()
        if wholeMetres < 1_000 {
            return "\(Int(wholeMetres)) m"
        }
        let kilometres = metres / 1_000
        // Rounded first, so 9,960 m reads "10 km", never "10.0 km".
        if (kilometres * 10).rounded() / 10 < 10 {
            return kilometres.formatted(.number.precision(.fractionLength(1)).locale(locale)) + " km"
        }
        return kilometres.formatted(.number.precision(.fractionLength(0)).grouping(.automatic).locale(locale)) + " km"
    }
}
