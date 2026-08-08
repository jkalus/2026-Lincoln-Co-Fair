import SwiftUI

struct ScheduleView: View {
    @Environment(ScheduleStore.self) private var schedule
    @Environment(WeatherService.self) private var weather
    @Environment(FavoritesStore.self) private var favorites

    @State private var selectedDay: Date?
    @State private var starredOnly = false
    @State private var showingInfo = false
    @State private var query = ""
    @State private var path = NavigationPath()
    @FocusState private var searchFocused: Bool

    private var isSearching: Bool {
        !query.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                switch schedule.state {
                case .loading:
                    ProgressView()
                case .failed(let message):
                    EmptyNote(icon: "exclamationmark.triangle",
                              title: "Schedule didn't load",
                              message: message)
                case .loaded(let book):
                    loaded(book)
                }
            }
            .background(FairTheme.paper)
            .navigationTitle("2026 Lincoln Co Fair")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: FairEvent.self) { event in
                EventDetailView(event: event)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showingInfo = true
                    } label: {
                        Image(systemName: "info.circle")
                            .foregroundStyle(FairTheme.pine)
                    }
                    .accessibilityLabel("Fair information")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        starredOnly.toggle()
                    } label: {
                        Image(systemName: starredOnly ? "star.fill" : "star")
                            .foregroundStyle(starredOnly ? FairTheme.gold : FairTheme.pine)
                    }
                    .accessibilityLabel(starredOnly ? "Show all events" : "Show starred only")
                }
            }
            .sheet(isPresented: $showingInfo) {
                FairInfoSheet()
            }
        }
        // Without this the day forecast card is blank for anyone who opens the
        // app straight onto Schedule — the load used to happen only on Now.
        // `load` keeps its own 15-minute cache, so the extra call is free.
        .task {
            if let book = schedule.book {
                await weather.load(latitude: book.location.latitude,
                                   longitude: book.location.longitude)
            }
        }
    }

    @ViewBuilder
    private func loaded(_ book: FairBook) -> some View {
        let days = book.days
        let active = selectedDay ?? defaultDay(in: book) ?? days.first?.date

        VStack(spacing: 0) {
            dayPicker(days: days, active: active, timeZone: book.timeZone)

            searchField

            Divider().overlay(FairTheme.rule)

            if isSearching {
                searchResults(book)
            } else if let active, let day = days.first(where: { $0.date == active }) {
                dayBody(day: day, book: book)
            } else {
                EmptyNote(icon: "calendar",
                          title: "No schedule yet",
                          message: "Add this year's events to fair\(book.year).json.")
            }
        }
    }

    // MARK: - Search

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(FairTheme.inkSoft)

            TextField("Search all nine days", text: $query)
                .font(.system(size: 15))
                .foregroundStyle(FairTheme.ink)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                .focused($searchFocused)

            if isSearching {
                Button {
                    query = ""
                    searchFocused = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(FairTheme.rule)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(FairTheme.card, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(FairTheme.rule, lineWidth: 1))
        .padding(.horizontal, 18)
        .padding(.bottom, 12)
        .background(FairTheme.paper)
    }

    /// Searches every day, not just the selected one — you rarely know which
    /// day the thing you're looking for lands on. Results stay grouped by day
    /// so the answer to "when is it" is the heading above the row.
    private func searchResults(_ book: FairBook) -> some View {
        let needle = query.trimmingCharacters(in: .whitespaces)
        let cal = book.calendar
        let hits = book.sortedEvents.filter {
            matches($0, needle, in: book) && (!starredOnly || favorites.contains($0))
        }
        let grouped = Dictionary(grouping: hits) { cal.startOfDay(for: $0.start) }
            .map { FairDay(date: $0.key, events: $0.value) }
            .sorted { $0.date < $1.date }

        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if hits.isEmpty {
                    EmptyNote(icon: "magnifyingglass",
                              title: "No matches",
                              message: starredOnly
                                ? "Nothing starred matches “\(needle)”. Turn off the star filter to search everything."
                                : "Nothing in the schedule matches “\(needle)”.")
                } else {
                    ForEach(grouped) { day in
                        VStack(alignment: .leading, spacing: 4) {
                            SectionHeading(text: FairFormat.longDate(day.date, in: book.timeZone),
                                           trailing: "\(day.events.count)")
                                .padding(.bottom, 4)

                            ForEach(Array(day.events.enumerated()), id: \.element.id) { index, event in
                                Button {
                                    // Land the day picker on this event's day, so
                                    // clearing the search leaves you where you looked.
                                    selectedDay = day.date
                                    searchFocused = false
                                    path.append(event)
                                } label: {
                                    EventRow(event: event,
                                             timeZone: book.timeZone,
                                             now: schedule.now)
                                }
                                .buttonStyle(.plain)

                                if index < day.events.count - 1 {
                                    Rectangle().fill(FairTheme.rule).frame(height: 0.5)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 32)
        }
        .background(FairTheme.paper)
    }

    /// Matches title, venue, category, the book's own wording in `details`,
    /// ticket labels, and the day's name — so "thursday" and "repeater" both
    /// find something.
    private func matches(_ event: FairEvent, _ needle: String, in book: FairBook) -> Bool {
        var fields = [event.title, event.venue, event.category.label,
                      FairFormat.longDate(event.start, in: book.timeZone)]
        if let role = event.performerRole { fields.append(role) }
        if let details = event.details { fields.append(details) }
        if let tickets = event.tickets {
            fields.append(contentsOf: tickets.map(\.label))
            fields.append(contentsOf: tickets.compactMap(\.note))
        }
        return fields.contains {
            $0.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
    }

    private func defaultDay(in book: FairBook) -> Date? {
        let cal = book.calendar
        // Land on today if the fair is running, otherwise on opening day.
        if let today = book.days.first(where: { cal.isDate($0.date, inSameDayAs: schedule.now) }) {
            return today.date
        }
        return book.days.first?.date
    }

    private func dayPicker(days: [FairDay], active: Date?, timeZone: TimeZone) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(days) { day in
                        let isActive = day.date == active
                        Button {
                            selectedDay = day.date
                        } label: {
                            VStack(spacing: 2) {
                                Text(FairFormat.weekday(day.date, in: timeZone))
                                    .font(FairTheme.eyebrow(10))
                                    .tracking(1.0)
                                Text(FairFormat.dayNumber(day.date, in: timeZone))
                                    .font(FairTheme.data(20, weight: .semibold))
                            }
                            .frame(width: 52, height: 56)
                            .foregroundStyle(isActive ? Color.white : FairTheme.pine)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(isActive ? FairTheme.pine : FairTheme.card)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(isActive ? Color.clear : FairTheme.rule, lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .id(day.date)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
            }
            .onAppear {
                if let active { proxy.scrollTo(active, anchor: .center) }
            }
        }
        .background(FairTheme.paper)
    }

    private func dayBody(day: FairDay, book: FairBook) -> some View {
        let events = starredOnly
            ? day.events.filter { favorites.contains($0) }
            : day.events

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(FairFormat.longDate(day.date, in: book.timeZone))
                    .font(FairTheme.display(20, weight: .bold))
                    .foregroundStyle(FairTheme.ink)

                DayForecastStrip(
                    period: weather.forecast(forDayContaining: day.date, calendar: book.calendar)
                )

                if events.isEmpty {
                    EmptyNote(icon: starredOnly ? "star" : "calendar",
                              title: starredOnly ? "Nothing starred today" : "No events listed",
                              message: starredOnly
                                ? "Tap the star on any event to keep track of it here."
                                : "This day has no entries in the schedule file.")
                } else {
                    ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                        NavigationLink(value: event) {
                            EventRow(event: event,
                                     timeZone: book.timeZone,
                                     now: schedule.now)
                        }
                        .buttonStyle(.plain)

                        if index < events.count - 1 {
                            Rectangle().fill(FairTheme.rule).frame(height: 0.5)
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 32)
        }
        .background(FairTheme.paper)
    }
}
