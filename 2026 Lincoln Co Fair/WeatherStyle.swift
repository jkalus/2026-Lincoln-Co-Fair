import SwiftUI
import UIKit

/// Weather value colors, ported from Weather Capt's `StyleEngine`.
///
/// The breakpoints are Weather Capt's, unchanged — that's the whole point of
/// borrowing them. What changed is that Weather Capt draws on a near-black
/// panel and this app draws on newsprint, so each band carries a light variant.
/// The dark variants are the original StyleEngine values to the digit; the
/// light ones are the same hues taken down far enough to read on paper.
/// Weather Capt's neutral band is `.white`, which would be invisible here, so
/// it maps to the app's ink.
enum FairWx {

    // MARK: - Bands

    private static let ice     = dynamic(light: 0x1B7FB0, dark: 0x38BCF7)
    private static let neutral = dynamic(light: 0x17201C, dark: 0xECEAE3)
    private static let green   = dynamic(light: 0x1E8A4C, dark: 0x4ADE80)
    private static let amber   = dynamic(light: 0xA8760A, dark: 0xFABF24)
    private static let orange  = dynamic(light: 0xC2660A, dark: 0xFF9F0A)
    private static let red     = dynamic(light: 0xB3261E, dark: 0xF04444)

    // MARK: - Scales

    /// StyleEngine.tempColor — °F.
    static func temp(_ f: Double) -> Color {
        if f <= 32 { return ice }
        if f < 60 { return neutral }
        if f <= 75 { return green }
        if f < 90 { return amber }
        return red
    }

    /// StyleEngine.windColor — mph.
    static func wind(_ mph: Double) -> Color {
        if mph <= 5 { return green }
        if mph < 15 { return amber }
        if mph < 30 { return orange }
        return red
    }

    /// StyleEngine.humColor — percent.
    static func humidity(_ percent: Double) -> Color {
        if percent >= 60 { return red }
        if percent >= 50 { return amber }
        if percent >= 30 { return green }
        return neutral
    }

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { trait in
            trait.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        })
    }
}

// MARK: - Compass

enum Compass {
    /// "WSW" → "West-southwest". NWS only ever emits the 16 standard points.
    static func spelled(_ abbreviation: String) -> String {
        let names: [String: String] = [
            "N": "North", "NNE": "North-northeast", "NE": "Northeast", "ENE": "East-northeast",
            "E": "East", "ESE": "East-southeast", "SE": "Southeast", "SSE": "South-southeast",
            "S": "South", "SSW": "South-southwest", "SW": "Southwest", "WSW": "West-southwest",
            "W": "West", "WNW": "West-northwest", "NW": "Northwest", "NNW": "North-northwest"
        ]
        let key = abbreviation.uppercased().trimmingCharacters(in: .whitespaces)
        return names[key] ?? abbreviation
    }
}

// MARK: - A labelled, color-coded value

/// The Weather Capt row shape: neutral label, value carrying the color. Keeping
/// the label uncolored is what makes the color mean something.
struct WxRow: View {
    let label: String
    let value: String
    var color: Color = FairTheme.ink
    var size: CGFloat = 13

    var body: some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: size))
                .foregroundStyle(FairTheme.inkSoft)
            Text(value)
                .font(FairTheme.data(size, weight: .semibold))
                .foregroundStyle(color)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .accessibilityElement(children: .combine)
    }
}
