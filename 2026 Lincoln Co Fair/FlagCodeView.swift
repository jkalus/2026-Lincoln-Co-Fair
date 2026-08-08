import SwiftUI

/// Flag etiquette, opened to the national anthem. A rodeo opens with a mounted
/// flag presentation and the anthem, so that section leads and everything else
/// sits under it.
///
/// Text follows the United States Flag Code — 36 U.S.C. §§ 301–302 (anthem and
/// pledge) and 4 U.S.C. §§ 6–9 (display and respect). The Code is a statement
/// of custom: it carries no penalty for civilians, which the footer says
/// outright so nobody reads this as enforcement.
struct FlagCodeView: View {

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    anthem
                        .padding(.top, 4)

                    passing
                    pledge
                    respect
                    display
                    halfStaff
                    retiring
                    footer
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 32)
            }
            .background(FairTheme.paper)
            .navigationTitle("Flag Code")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    // MARK: - The anthem

    private var anthem: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("DURING THE NATIONAL ANTHEM")
                    .font(FairTheme.eyebrow(11))
                    .tracking(1.4)
                    .foregroundStyle(FairTheme.gold)
                Text("Stand, face the flag, hand over heart")
                    .font(FairTheme.display(20, weight: .bold))
                    .foregroundStyle(FairTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text("From the first note through the last.")
                    .font(.system(size: 14))
                    .foregroundStyle(FairTheme.inkSoft)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 14)

            Rectangle().fill(FairTheme.rule).frame(height: 0.5)

            VStack(alignment: .leading, spacing: 0) {
                FlagPerson(
                    icon: "figure.stand",
                    who: "Everyone else",
                    what: "Face the flag and stand at attention with your right hand over your heart. Remove your hat with your right hand and hold it at your left shoulder, so the hand stays over the heart."
                )
                FlagPerson(
                    icon: "figure.wave",
                    who: "In uniform",
                    what: "Give the military salute at the first note and hold it until the last."
                )
                FlagPerson(
                    icon: "rosette",
                    who: "Veterans and service members not in uniform",
                    what: "You may render the military salute instead of the hand over the heart."
                )
                FlagPerson(
                    icon: "music.note",
                    who: "No flag in sight",
                    what: "Face toward the music and behave exactly as you would if the flag were displayed.",
                    isLast: true
                )
            }
        }
        .background(FairTheme.card, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(FairTheme.gold.opacity(0.5), lineWidth: 1))
    }

    // MARK: - Flag passing

    private var passing: some View {
        FlagSection(
            title: "When the flag passes",
            caption: "Grand entry, a parade, or any hoisting and lowering ceremony.",
            bullets: [
                "Those in uniform render the military salute.",
                "Veterans and service members out of uniform may salute as well.",
                "Everyone else faces the flag, stands at attention, and places the right hand over the heart — hat removed and held at the left shoulder.",
                "Visitors from other countries stand at attention.",
                "In a moving column, salute at the moment the flag passes you — not before, not after."
            ]
        )
    }

    // MARK: - Pledge

    private var pledge: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(text: "The Pledge of Allegiance")

            VStack(alignment: .leading, spacing: 12) {
                Text("I pledge allegiance to the Flag of the United States of America, and to the Republic for which it stands, one Nation under God, indivisible, with liberty and justice for all.")
                    .font(FairTheme.display(16))
                    .italic()
                    .foregroundStyle(FairTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)

                Rectangle().fill(FairTheme.rule).frame(height: 0.5)

                Text("Delivered standing at attention facing the flag, right hand over the heart. Those in uniform stay silent, face the flag, and salute. Veterans and service members out of uniform may salute.")
                    .font(.system(size: 14))
                    .foregroundStyle(FairTheme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(FairTheme.card, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(FairTheme.rule, lineWidth: 1))
        }
    }

    // MARK: - Respect

    private var respect: some View {
        FlagSection(
            title: "Respect for the flag",
            caption: "The flag is never a surface, a container, or a costume.",
            bullets: [
                "Never let it touch the ground, the floor, water, or anything beneath it.",
                "Never carry it flat or horizontally — always aloft and free.",
                "Never wear it as apparel, use it as bedding, or drape it over anything.",
                "Never use it to carry, hold, or deliver anything.",
                "Never mark it with any letter, word, figure, design, or picture.",
                "Never use it for advertising, and never print it on anything meant to be discarded.",
                "Never display it union down, except as a signal of dire distress."
            ]
        )
    }

    // MARK: - Display

    private var display: some View {
        FlagSection(
            title: "Displaying the flag",
            bullets: [
                "Sunrise to sunset outdoors. All night is fine if it is properly lit.",
                "Raise it briskly. Lower it slowly and ceremoniously.",
                "Don't fly it in bad weather unless it's an all-weather flag.",
                "With other flags on the same staff, the U.S. flag goes at the peak; in a line, at its own right — the marching right."
            ]
        )
    }

    // MARK: - Half-staff

    private var halfStaff: some View {
        FlagSection(
            title: "Half-staff",
            bullets: [
                "Hoist it briskly to the peak for an instant first, then lower it to half-staff.",
                "Raise it back to the peak before lowering it for the day."
            ]
        )
    }

    // MARK: - Retiring

    private var retiring: some View {
        FlagSection(
            title: "Retiring a flag",
            bullets: [
                "When a flag is worn beyond being a fitting emblem, destroy it in a dignified way — preferably by burning.",
                "Local posts of the American Legion and VFW, and most Scout troops, will retire a flag for you."
            ]
        )
    }

    // MARK: - Footer

    private var footer: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("United States Flag Code — 36 U.S.C. §§ 301–302, 4 U.S.C. §§ 6–9.")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(FairTheme.inkSoft)
            Text("The Flag Code records custom rather than enforceable law. It carries no penalty for civilians, and nothing here is a rule anyone can be made to follow.")
                .font(.system(size: 12))
                .foregroundStyle(FairTheme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 4)
    }
}

// MARK: - Pieces

/// One "who you are → what you do" row in the anthem card.
private struct FlagPerson: View {
    let icon: String
    let who: String
    let what: String
    var isLast: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 16))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(FairTheme.pine)
                    .frame(width: 24)

                VStack(alignment: .leading, spacing: 3) {
                    Text(who)
                        .font(FairTheme.display(15))
                        .foregroundStyle(FairTheme.ink)
                    Text(what)
                        .font(.system(size: 13))
                        .foregroundStyle(FairTheme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)

            if !isLast {
                Rectangle()
                    .fill(FairTheme.rule)
                    .frame(height: 0.5)
                    .padding(.leading, 52)
            }
        }
    }
}

/// A titled card of bulleted guidance.
private struct FlagSection: View {
    let title: String
    var caption: String?
    let bullets: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeading(text: title)

            VStack(alignment: .leading, spacing: 10) {
                if let caption {
                    Text(caption)
                        .font(.system(size: 13))
                        .foregroundStyle(FairTheme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 2)
                }

                ForEach(Array(bullets.enumerated()), id: \.offset) { _, bullet in
                    HStack(alignment: .top, spacing: 10) {
                        Circle()
                            .fill(FairTheme.pine)
                            .frame(width: 4, height: 4)
                            .padding(.top, 7)
                        Text(bullet)
                            .font(.system(size: 14))
                            .foregroundStyle(FairTheme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(FairTheme.card, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(FairTheme.rule, lineWidth: 1))
        }
    }
}
