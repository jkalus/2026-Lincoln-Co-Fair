import SwiftUI

@main
struct LincolnCountyFairApp: App {
    @State private var schedule = ScheduleStore()
    @State private var weather = WeatherService()
    @State private var favorites = FavoritesStore()
    @State private var reminders = EventReminders()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(schedule)
                .environment(weather)
                .environment(favorites)
                .environment(reminders)
                .tint(FairTheme.pine)
                .task {
                    if let book = schedule.book {
                        await reminders.sync(starredIDs: favorites.ids, book: book)
                    }
                }
        }
    }
}

struct RootTabView: View {
    var body: some View {
        TabView {
            NowView()
                .tabItem {
                    Label("Now", systemImage: "clock")
                }

            ScheduleView()
                .tabItem {
                    Label("Schedule", systemImage: "calendar")
                }

            WeatherView()
                .tabItem {
                    Label("Weather", systemImage: "cloud.sun")
                }

            FlagCodeView()
                .tabItem {
                    Label("Flag Code", systemImage: "flag")
                }
        }
    }
}
