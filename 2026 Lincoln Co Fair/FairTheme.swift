import SwiftUI
import UIKit

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

// The visual language borrows from the printed premium book and the ribbon
// board: newsprint paper, timber green, wheat gold, and a barn red reserved
// strictly for "this is live right now." Serif for names of things, rounded
// for times and numbers.

enum FairTheme {

    // MARK: - Color

    /// Newsprint. Slightly gray-warm rather than cream.
    static let paper = dynamic(light: 0xF2EDE5, dark: 0x141916)

    /// Card surface, one step up from paper.
    static let card = dynamic(light: 0xFEFCF7, dark: 0x1E2521)

    /// Star Valley timber.
    static let pine = dynamic(light: 0x1F3A2E, dark: 0xA4C8B1)

    /// Wheat gold — the accent, used with restraint.
    static let gold = dynamic(light: 0xC4982E, dark: 0xE0B84F)

    /// Barn red. Reserved for live events. Nothing else may use it.
    static let live = dynamic(light: 0x9A3324, dark: 0xDA6753)

    /// Rain. Weather charts only — precipitation needs to read as water, and
    /// borrowing gold or barn red for it would break what those two mean.
    static let sky = dynamic(light: 0x35617F, dark: 0x7FB0CE)

    static let ink = dynamic(light: 0x17201C, dark: 0xECEAE3)

    static let inkSoft = dynamic(light: 0x5A665F, dark: 0xA3AAA5)

    static let rule = dynamic(light: 0xCEC8BA, dark: 0x353E38)

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { trait in
            trait.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        })
    }

    // MARK: - Type

    /// Names of things: events, venues, headings.
    static func display(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    /// Times, temperatures, prices — anything you scan rather than read.
    static func data(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    /// Eyebrows and section labels: small, wide-tracked, uppercase.
    static func eyebrow(_ size: CGFloat = 12) -> Font {
        .system(size: size, weight: .bold, design: .default)
    }
}

// MARK: - Ribbon

/// A notched award ribbon tail. This is the app's signature mark: it flags the
/// event that is live at this exact moment, and appears nowhere else.
struct RibbonShape: Shape {
    var notch: CGFloat = 7

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - notch, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

struct LiveRibbon: View {
    var body: some View {
        Text("NOW")
            .font(FairTheme.eyebrow(11))
            .tracking(1.4)
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .padding(.trailing, 4)
            .background(FairTheme.live, in: RibbonShape())
            .accessibilityLabel("Happening now")
    }
}

// MARK: - Section header

struct SectionHeading: View {
    let text: String
    var trailing: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text.uppercased())
                .font(FairTheme.eyebrow())
                .tracking(1.6)
                .foregroundStyle(FairTheme.pine)
                // The rule beside it is elastic; the label is not. Without this
                // a long heading wraps and the rule floats up beside line one.
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
            Rectangle()
                .fill(FairTheme.rule)
                .frame(height: 1)
            if let trailing {
                Text(trailing)
                    .font(FairTheme.data(12))
                    .foregroundStyle(FairTheme.inkSoft)
            }
        }
    }
}

// MARK: - Formatters

enum FairFormat {
    static func time(_ date: Date, in zone: TimeZone) -> String {
        let f = DateFormatter()
        f.timeZone = zone
        f.dateFormat = "h:mm a"
        f.amSymbol = "am"
        f.pmSymbol = "pm"
        return f.string(from: date)
    }

    static func timeRange(_ event: FairEvent, in zone: TimeZone) -> String {
        guard let end = event.end else { return time(event.start, in: zone) }
        return "\(time(event.start, in: zone)) – \(time(end, in: zone))"
    }

    static func weekday(_ date: Date, in zone: TimeZone) -> String {
        let f = DateFormatter()
        f.timeZone = zone
        f.dateFormat = "EEE"
        return f.string(from: date).uppercased()
    }

    static func dayNumber(_ date: Date, in zone: TimeZone) -> String {
        let f = DateFormatter()
        f.timeZone = zone
        f.dateFormat = "d"
        return f.string(from: date)
    }

    static func longDate(_ date: Date, in zone: TimeZone) -> String {
        let f = DateFormatter()
        f.timeZone = zone
        f.dateFormat = "EEEE, MMMM d"
        return f.string(from: date)
    }

    /// "in 40 min" / "in 2 hr 10 min"
    static func countdown(from now: Date, to date: Date) -> String {
        let minutes = max(0, Int(date.timeIntervalSince(now) / 60))
        if minutes < 60 { return "in \(minutes) min" }
        let hours = minutes / 60
        let remainder = minutes % 60
        return remainder == 0 ? "in \(hours) hr" : "in \(hours) hr \(remainder) min"
    }
}
