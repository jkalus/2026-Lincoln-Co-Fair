import SwiftUI
import Charts

/// The week tab. Current conditions, a seven-day trend, then the full run of
/// NWS periods in prose.
///
/// The trend chart is adapted from Weather Capt's `WeeklyChart` — same
/// dual-axis idea (temperature line riding over precipitation bars, both
/// mapped into one Y domain), rebuilt on `ForecastPeriod` and the fair palette.
/// The one real difference: NWS's daily product publishes probability of
/// precipitation, not accumulation, so the right axis is a percentage rather
/// than inches.
struct WeatherView: View {
    @Environment(ScheduleStore.self) private var schedule
    @Environment(WeatherService.self) private var weather

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if let book = schedule.book {
                        CurrentWeatherCard(period: weather.current(at: schedule.now),
                                           state: weather.state,
                                           locationName: book.location.name,
                                           timeZone: book.timeZone,
                                           observedAt: weather.lastUpdated)
                            .padding(.top, 4)

                        content(book)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 32)
            }
            .background(FairTheme.paper)
            .navigationTitle("2026 Lincoln Co Fair")
            .navigationBarTitleDisplayMode(.inline)
            .refreshable {
                if let book = schedule.book {
                    await weather.load(latitude: book.location.latitude,
                                       longitude: book.location.longitude,
                                       force: true)
                }
            }
        }
        .task {
            if let book = schedule.book {
                await weather.load(latitude: book.location.latitude,
                                   longitude: book.location.longitude)
            }
        }
    }

    @ViewBuilder
    private func content(_ book: FairBook) -> some View {
        switch weather.state {
        case .idle, .loading:
            EmptyView()

        case .failed:
            EmptyNote(icon: "cloud.slash",
                      title: "No forecast right now",
                      message: "The schedule works offline. Pull down to try the forecast again.")

        case .loaded:
            let highs = weather.dailyHighlights

            if highs.count >= 2 {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeading(text: "Seven-day trend", trailing: "high · rain")
                    WeeklyTrendChart(periods: highs, timeZone: book.timeZone)
                }
            }

            if !weather.daily.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    SectionHeading(text: "The week ahead")
                        .padding(.bottom, 4)

                    ForEach(Array(weather.daily.enumerated()), id: \.element.id) { index, period in
                        ForecastPeriodRow(period: period)

                        if index < weather.daily.count - 1 {
                            Rectangle().fill(FairTheme.rule).frame(height: 0.5)
                        }
                    }
                }
            }

            if let updated = weather.lastUpdated {
                Text("National Weather Service · updated \(FairFormat.time(updated, in: book.timeZone))")
                    .font(.system(size: 12))
                    .foregroundStyle(FairTheme.inkSoft)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
    }
}

// MARK: - Trend chart

/// Temperature line over probability-of-precipitation bars, sharing one Y
/// domain so both read off a single plot. The bars are mapped into the
/// temperature scale and the right-hand axis relabels that same space as a
/// percentage — the trick Weather Capt uses to avoid a second chart.
struct WeeklyTrendChart: View {
    let periods: [ForecastPeriod]
    let timeZone: TimeZone

    /// Percent scale is fixed at 0–100 rather than the data's own max, so a
    /// dry week reads as flat bars instead of a misleading full-height one.
    private let maxPercent = 100.0

    var body: some View {
        let temps = periods.map { Double($0.temperature) }
        let minT = (temps.min() ?? 0) - 6
        let maxT = (temps.max() ?? 100) + 6
        let span = maxT - minT

        Chart {
            ForEach(periods) { period in
                let pop = Double(period.probabilityOfPrecipitation?.value ?? 0)

                BarMark(
                    x: .value("Day", FairFormat.weekday(period.startTime, in: timeZone)),
                    yStart: .value("Base", minT),
                    yEnd: .value("Chance", minT + (min(pop, maxPercent) / maxPercent) * span),
                    width: .ratio(0.5)
                )
                .foregroundStyle(FairTheme.sky.opacity(0.35))
                .accessibilityLabel(FairFormat.weekday(period.startTime, in: timeZone))
                .accessibilityValue("\(Int(pop)) percent chance of precipitation")

                LineMark(
                    x: .value("Day", FairFormat.weekday(period.startTime, in: timeZone)),
                    y: .value("High", Double(period.temperature))
                )
                .foregroundStyle(FairTheme.pine)
                .lineStyle(StrokeStyle(lineWidth: 2))
                .symbol {
                    Circle()
                        .fill(FairTheme.card)
                        .stroke(FairTheme.pine, lineWidth: 2)
                        .frame(width: 9, height: 9)
                }
                .accessibilityLabel(FairFormat.weekday(period.startTime, in: timeZone))
                .accessibilityValue("High \(period.temperature) degrees")
            }
        }
        .chartYScale(domain: minT...maxT)
        .chartXAxis {
            AxisMarks { _ in
                AxisValueLabel()
                    .font(FairTheme.eyebrow(10))
                    .foregroundStyle(FairTheme.inkSoft)
            }
        }
        .chartYAxis {
            // Left: temperature, the primary read.
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 4]))
                    .foregroundStyle(FairTheme.rule)
                AxisValueLabel {
                    if let temp = value.as(Double.self) {
                        Text("\(Int(temp))°")
                            .font(FairTheme.data(11))
                            .foregroundStyle(FairTheme.inkSoft)
                    }
                }
            }
            // Right: the same space relabelled as chance of rain.
            AxisMarks(position: .trailing,
                      values: [minT, minT + span / 2, maxT]) { value in
                AxisValueLabel {
                    if let raw = value.as(Double.self) {
                        let percent = Int(((raw - minT) / span * maxPercent).rounded())
                        Text("\(percent)%")
                            .font(FairTheme.data(11))
                            .foregroundStyle(FairTheme.sky)
                    }
                }
            }
        }
        .frame(height: 170)
        .padding(.top, 6)
        .padding(.horizontal, 12)
        .padding(.bottom, 12)
        .background(FairTheme.card, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(FairTheme.rule, lineWidth: 1))
    }
}

// MARK: - Period row

/// One NWS period — "Thursday", "Thursday Night" — with its prose forecast.
struct ForecastPeriodRow: View {
    let period: ForecastPeriod

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: period.symbol)
                .font(.system(size: 20))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(FairTheme.pine)
                .frame(width: 30)

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(period.name ?? "")
                        .font(FairTheme.display(16))
                        .foregroundStyle(FairTheme.ink)

                    Spacer(minLength: 0)

                    if let precip = period.precipChance {
                        Label("\(precip)%", systemImage: "umbrella")
                            .font(FairTheme.data(12))
                            .foregroundStyle(FairTheme.sky)
                    }

                    Text(period.temperatureDisplay)
                        .font(FairTheme.data(18, weight: .semibold))
                        .foregroundStyle(FairTheme.ink)
                }

                Text(period.detailedForecast ?? period.shortForecast)
                    .font(.system(size: 13))
                    .foregroundStyle(FairTheme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)

                if let wind = period.windDisplay {
                    Label(wind, systemImage: "wind")
                        .font(FairTheme.data(12))
                        .foregroundStyle(FairTheme.inkSoft)
                }
            }
        }
        .padding(.vertical, 12)
    }
}
