import SwiftUI

// MARK: - Event row

struct EventRow: View {
    let event: FairEvent
    let timeZone: TimeZone
    let now: Date
    var showsCountdown: Bool = false

    @Environment(FavoritesStore.self) private var favorites
    @Environment(WeatherService.self) private var weather
    @Environment(EventReminders.self) private var reminders

    private var isLive: Bool { event.isHappening(at: now) }

    /// Every ticketed event on this schedule is outdoors, so a gates-open to
    /// final-whistle temperature belongs next to the price. Nil once the event
    /// is past the end of the hourly forecast.
    private var temperatureRange: (first: Int, last: Int)? {
        guard event.isTicketed else { return nil }
        return weather.temperatureRange(from: event.start, to: event.effectiveEnd)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            timeColumn

            VStack(alignment: .leading, spacing: 5) {
                if isLive { LiveRibbon() }

                Text(event.title)
                    .font(FairTheme.display(17))
                    .foregroundStyle(FairTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)

                if let role = event.performerRole {
                    Text(role)
                        .font(.system(size: 13, weight: .medium))
                        .italic()
                        .foregroundStyle(FairTheme.pine)
                }

                HStack(spacing: 6) {
                    Image(systemName: event.category.symbol)
                        .font(.system(size: 11))
                    Text(event.venue)
                        .font(.system(size: 13))
                    if event.isTicketed {
                        Text("·").foregroundStyle(FairTheme.rule)
                        Text(priceSummary)
                            .font(FairTheme.data(13, weight: .semibold))
                            .foregroundStyle(FairTheme.gold)
                    }
                    if let range = temperatureRange {
                        Text("·").foregroundStyle(FairTheme.rule)
                        Text("\(range.first)–\(range.last)°")
                            .font(FairTheme.data(13, weight: .semibold))
                            .foregroundStyle(FairWx.temp(Double(range.first)))
                    }
                }
                .foregroundStyle(FairTheme.inkSoft)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

                if showsCountdown, event.start > now {
                    Text(FairFormat.countdown(from: now, to: event.start))
                        .font(FairTheme.data(12, weight: .semibold))
                        .foregroundStyle(FairTheme.pine)
                }
            }

            Spacer(minLength: 0)

            Button {
                favorites.toggle(event)
                let starred = favorites.contains(event)
                Task { await reminders.update(for: event, starred: starred, timeZone: timeZone) }
            } label: {
                Image(systemName: favorites.contains(event) ? "star.fill" : "star")
                    .font(.system(size: 15))
                    .foregroundStyle(favorites.contains(event) ? FairTheme.gold : FairTheme.rule)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(favorites.contains(event) ? "Remove from starred" : "Star this event")
        }
        .padding(.vertical, 10)
    }

    private var timeColumn: some View {
        VStack(alignment: .trailing, spacing: 1) {
            Text(FairFormat.time(event.start, in: timeZone))
                .font(FairTheme.data(14, weight: .semibold))
                .foregroundStyle(isLive ? FairTheme.live : FairTheme.ink)
            if let end = event.end {
                Text(FairFormat.time(end, in: timeZone))
                    .font(FairTheme.data(12))
                    .foregroundStyle(FairTheme.inkSoft)
            }
        }
        .frame(width: 68, alignment: .trailing)
    }

    private var priceSummary: String {
        guard let tickets = event.tickets, !tickets.isEmpty else { return "" }
        let prices = tickets.compactMap(\.price)
        guard let low = prices.min() else { return "Free" }
        if prices.count == 1 || prices.min() == prices.max() {
            return TicketPrice(label: "", price: low, note: nil).display
        }
        return "from " + TicketPrice(label: "", price: low, note: nil).display
    }
}

// MARK: - Weather

/// The big card at the top of the Now tab. Laid out after Weather Capt's
/// `NowCardWide`: temperature on the left carrying its own band color, a rule,
/// then labelled rows whose values are colored and whose labels are not.
struct CurrentWeatherCard: View {
    let period: ForecastPeriod?
    let state: WeatherService.State
    let locationName: String
    var timeZone: TimeZone = .current
    var observedAt: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch state {
            case .loading, .idle:
                HStack(spacing: 10) {
                    ProgressView().tint(FairTheme.pine)
                    Text("Checking the sky over \(locationName)…")
                        .font(.system(size: 14))
                        .foregroundStyle(FairTheme.inkSoft)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)

            case .failed(let message):
                HStack(spacing: 10) {
                    Image(systemName: "cloud.slash")
                        .foregroundStyle(FairTheme.inkSoft)
                    Text(message)
                        .font(.system(size: 14))
                        .foregroundStyle(FairTheme.inkSoft)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)

            case .loaded:
                if let period {
                    loaded(period)
                }
            }
        }
        .background(FairTheme.card, in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14).stroke(FairTheme.rule, lineWidth: 1)
        )
    }

    private func loaded(_ period: ForecastPeriod) -> some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(spacing: 3) {
                Text("NOW")
                    .font(FairTheme.eyebrow(11))
                    .tracking(1.4)
                    .foregroundStyle(FairTheme.pine)

                Text(period.temperatureDisplay)
                    .font(FairTheme.data(44, weight: .bold))
                    .foregroundStyle(FairWx.temp(Double(period.temperature)))

                Image(systemName: period.symbol)
                    .font(.system(size: 20))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(FairTheme.pine)

                Text(period.conditionLabel)
                    .font(.system(size: 12))
                    .foregroundStyle(FairTheme.inkSoft)
                    .multilineTextAlignment(.center)

                if let observedAt {
                    Text("as of \(FairFormat.time(observedAt, in: timeZone))")
                        .font(.system(size: 10))
                        .foregroundStyle(FairTheme.inkSoft)
                }
            }
            .frame(width: 108)

            Rectangle()
                .fill(FairTheme.rule)
                .frame(width: 1, height: 108)

            VStack(alignment: .leading, spacing: 7) {
                if let wind = period.windSpelled {
                    WxRow(label: "Wind:", value: wind,
                          color: FairWx.wind(Double(period.maxWindMPH ?? 0)))
                }
                if let humidity = period.humidity {
                    WxRow(label: "Humidity:", value: "\(humidity)%",
                          color: FairWx.humidity(Double(humidity)))
                }
                WxRow(label: "Precip:", value: period.precipChanceDisplay,
                      color: FairTheme.sky)
                if let dew = period.dewpointF {
                    WxRow(label: "Dew point:", value: "\(dew)°",
                          color: FairWx.temp(Double(dew)))
                }
            }

            Spacer(minLength: 0)
        }
        .padding(18)
    }
}

/// Per-day forecast card in the schedule tab's day header. Same colour scale as
/// the Now card, so a red 92° means the same thing on both screens.
struct DayForecastStrip: View {
    let period: ForecastPeriod?

    var body: some View {
        if let period {
            HStack(alignment: .center, spacing: 14) {
                VStack(spacing: 3) {
                    Image(systemName: period.symbol)
                        .symbolRenderingMode(.hierarchical)
                        .font(.system(size: 22))
                        .foregroundStyle(FairTheme.pine)
                    Text(period.conditionLabel)
                        .font(.system(size: 11))
                        .foregroundStyle(FairTheme.inkSoft)
                        .multilineTextAlignment(.center)
                }
                .frame(width: 76)

                VStack(spacing: 0) {
                    Text("HIGH")
                        .font(FairTheme.eyebrow(9))
                        .tracking(1.2)
                        .foregroundStyle(FairTheme.inkSoft)
                    Text(period.temperatureDisplay)
                        .font(FairTheme.data(28, weight: .bold))
                        .foregroundStyle(FairWx.temp(Double(period.temperature)))
                }

                Rectangle()
                    .fill(FairTheme.rule)
                    .frame(width: 1, height: 44)

                VStack(alignment: .leading, spacing: 6) {
                    if let wind = period.windSpelled {
                        WxRow(label: "Wind:", value: wind,
                              color: FairWx.wind(Double(period.maxWindMPH ?? 0)),
                              size: 12)
                    }
                    WxRow(label: "Precip:", value: period.precipChanceDisplay,
                          color: FairTheme.sky, size: 12)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(FairTheme.card, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(FairTheme.rule, lineWidth: 1))
        }
    }
}

// MARK: - Empty state

struct EmptyNote: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 26))
                .foregroundStyle(FairTheme.rule)
            Text(title)
                .font(FairTheme.display(16))
                .foregroundStyle(FairTheme.ink)
            Text(message)
                .font(.system(size: 14))
                .foregroundStyle(FairTheme.inkSoft)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }
}
