import SwiftUI

struct NowView: View {
    @Environment(ScheduleStore.self) private var schedule
    @Environment(WeatherService.self) private var weather

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    switch schedule.state {
                    case .loading:
                        ProgressView().frame(maxWidth: .infinity).padding(.top, 40)

                    case .failed(let message):
                        EmptyNote(icon: "exclamationmark.triangle",
                                  title: "Schedule didn't load",
                                  message: message)

                    case .loaded(let book):
                        content(book)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 32)
            }
            .background(FairTheme.paper)
            .navigationDestination(for: FairEvent.self) { event in
                EventDetailView(event: event)
            }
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
        CurrentWeatherCard(period: weather.current(at: schedule.now),
                           state: weather.state,
                           locationName: book.location.name,
                           timeZone: book.timeZone,
                           observedAt: weather.lastUpdated)
            .padding(.top, 4)

        switch schedule.status {
        case .beforeOpening(let days, let opens):
            beforeOpening(days: days, opens: opens, book: book)
        case .ended:
            EmptyNote(icon: "flag.checkered",
                      title: "That's a wrap",
                      message: "The \(book.year) fair has ended. The full schedule is still in the Schedule tab.")
        case .running, .unknown:
            running(book)
        }
    }

    @ViewBuilder
    private func beforeOpening(days: Int, opens: Date, book: FairBook) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(days == 1 ? "Opens tomorrow" : "Opens in \(days) days")
                .font(FairTheme.display(22, weight: .bold))
                .foregroundStyle(FairTheme.pine)
            Text(FairFormat.longDate(opens, in: book.timeZone))
                .font(.system(size: 15))
                .foregroundStyle(FairTheme.inkSoft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(FairTheme.card, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(FairTheme.rule, lineWidth: 1))

        if let firstDay = book.days.first {
            section("Opening day", events: firstDay.events, book: book, countdown: false)
        }
    }

    @ViewBuilder
    private func running(_ book: FairBook) -> some View {
        let live = schedule.happeningNow
        let soon = schedule.startingSoon()
        let later = schedule.restOfToday

        if live.isEmpty && soon.isEmpty && later.isEmpty {
            EmptyNote(icon: "moon.stars",
                      title: "Nothing on the boards",
                      message: "No events scheduled for the rest of today. Check the Schedule tab for tomorrow.")
        }

        if !live.isEmpty {
            section("Happening now", events: live, book: book, countdown: false)
        }
        if !soon.isEmpty {
            section("Starting soon", events: soon, book: book, countdown: true)
        }
        if !later.isEmpty {
            section("Later today", events: later, book: book, countdown: false)
        }
    }

    private func section(_ title: String, events: [FairEvent],
                         book: FairBook, countdown: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            SectionHeading(text: title, trailing: "\(events.count)")
                .padding(.bottom, 4)

            ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                NavigationLink(value: event) {
                    EventRow(event: event,
                             timeZone: book.timeZone,
                             now: schedule.now,
                             showsCountdown: countdown)
                }
                .buttonStyle(.plain)

                if index < events.count - 1 {
                    Rectangle().fill(FairTheme.rule).frame(height: 0.5)
                }
            }
        }
    }
}
