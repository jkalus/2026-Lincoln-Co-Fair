import SwiftUI

struct EventDetailView: View {
    let event: FairEvent

    @Environment(ScheduleStore.self) private var schedule
    @Environment(FavoritesStore.self) private var favorites
    @Environment(WeatherService.self) private var weather
    @Environment(EventReminders.self) private var reminders

    private var timeZone: TimeZone { schedule.book?.timeZone ?? .current }

    private var temperatureRange: (first: Int, last: Int)? {
        weather.temperatureRange(from: event.start, to: event.effectiveEnd)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                if let details = event.details, !details.isEmpty {
                    Text(details)
                        .font(.system(size: 15))
                        .foregroundStyle(FairTheme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let tickets = event.tickets, !tickets.isEmpty {
                    ticketTable(tickets)
                }

                if let url = event.ticketURL {
                    Link(destination: url) {
                        HStack {
                            Text("Buy tickets")
                                .font(FairTheme.display(16))
                            Spacer()
                            Image(systemName: "arrow.up.right")
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 14)
                        .background(FairTheme.pine, in: RoundedRectangle(cornerRadius: 12))
                    }
                }

                if let venue = schedule.book?.venue(named: event.venue),
                   let description = venue.description {
                    VStack(alignment: .leading, spacing: 6) {
                        SectionHeading(text: event.venue)
                        Text(description)
                            .font(.system(size: 14))
                            .foregroundStyle(FairTheme.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 40)
        }
        .background(FairTheme.paper)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    favorites.toggle(event)
                    let starred = favorites.contains(event)
                    Task { await reminders.update(for: event, starred: starred, timeZone: timeZone) }
                } label: {
                    Image(systemName: favorites.contains(event) ? "star.fill" : "star")
                        .foregroundStyle(favorites.contains(event) ? FairTheme.gold : FairTheme.pine)
                }
                .accessibilityLabel(favorites.contains(event) ? "Remove from starred" : "Star this event")
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            if event.isHappening(at: schedule.now) {
                LiveRibbon()
            }

            Text(event.title)
                .font(FairTheme.display(28, weight: .bold))
                .foregroundStyle(FairTheme.ink)
                .fixedSize(horizontal: false, vertical: true)

            if let role = event.performerRole {
                Text(role)
                    .font(FairTheme.display(17))
                    .italic()
                    .foregroundStyle(FairTheme.pine)
            }

            VStack(alignment: .leading, spacing: 4) {
                Label(FairFormat.longDate(event.start, in: timeZone),
                      systemImage: "calendar")
                Label(FairFormat.timeRange(event, in: timeZone),
                      systemImage: "clock")
                Label(event.venue, systemImage: event.category.symbol)

                if let range = temperatureRange {
                    HStack(spacing: 6) {
                        Image(systemName: "thermometer.medium")
                        Text("Forecast")
                        Text("\(range.first)–\(range.last)°")
                            .font(FairTheme.data(14, weight: .semibold))
                            .foregroundStyle(FairWx.temp(Double(range.first)))
                        Text("through the event")
                    }
                }
            }
            .font(FairTheme.data(14))
            .foregroundStyle(FairTheme.inkSoft)
        }
        .padding(.top, 8)
    }

    private func ticketTable(_ tickets: [TicketPrice]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeading(text: "Admission")
                .padding(.bottom, 10)

            ForEach(tickets) { ticket in
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(ticket.label)
                            .font(.system(size: 15))
                            .foregroundStyle(FairTheme.ink)
                        if let note = ticket.note {
                            Text(note)
                                .font(.system(size: 12))
                                .foregroundStyle(FairTheme.inkSoft)
                        }
                    }
                    Spacer(minLength: 12)
                    Text(ticket.display)
                        .font(FairTheme.data(17, weight: .semibold))
                        .foregroundStyle(ticket.price == nil ? FairTheme.pine : FairTheme.gold)
                }
                .padding(.vertical, 9)

                if ticket.id != tickets.last?.id {
                    Rectangle().fill(FairTheme.rule).frame(height: 0.5)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(FairTheme.card, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(FairTheme.rule, lineWidth: 1))
    }
}
