import Foundation
import Observation

// MARK: - Wire format
// api.weather.gov is free, keyless, and US-only, which suits a Wyoming county
// fair exactly. It does require a User-Agent that identifies you, or it 403s.

private struct PointsResponse: Decodable {
    struct Properties: Decodable {
        let forecast: URL
        let forecastHourly: URL
        let relativeLocation: RelativeLocation?
    }
    struct RelativeLocation: Decodable {
        struct Properties: Decodable {
            let city: String?
            let state: String?
        }
        let properties: Properties
    }
    let properties: Properties
}

private struct ForecastResponse: Decodable {
    struct Properties: Decodable {
        let periods: [ForecastPeriod]
    }
    let properties: Properties
}

struct ForecastPeriod: Decodable, Identifiable, Hashable {
    struct QuantitativeValue: Decodable, Hashable {
        let value: Int?
    }

    /// Dewpoint comes back as a fractional Celsius value, so it can't share
    /// `QuantitativeValue`'s Int.
    struct MeasuredValue: Decodable, Hashable {
        let value: Double?
    }

    let number: Int
    let name: String?
    let startTime: Date
    let endTime: Date
    let isDaytime: Bool
    let temperature: Int
    let temperatureUnit: String
    let probabilityOfPrecipitation: QuantitativeValue?
    /// Hourly periods only — the daily product omits both.
    let relativeHumidity: QuantitativeValue?
    let dewpoint: MeasuredValue?
    let windSpeed: String?
    let windDirection: String?
    let shortForecast: String
    let detailedForecast: String?

    var id: Int { number }

    var temperatureDisplay: String { "\(temperature)°" }

    var precipChance: Int? {
        guard let value = probabilityOfPrecipitation?.value, value > 0 else { return nil }
        return value
    }

    /// Zero is a real answer here, unlike `precipChance` which hides it.
    var precipChanceDisplay: String {
        "\(probabilityOfPrecipitation?.value ?? 0)%"
    }

    var humidity: Int? { relativeHumidity?.value }

    /// NWS publishes dewpoint in Celsius regardless of the temperature unit.
    var dewpointF: Int? {
        guard let c = dewpoint?.value else { return nil }
        return Int((c * 9 / 5 + 32).rounded())
    }

    var windDisplay: String? {
        guard let speed = windSpeed else { return nil }
        if let dir = windDirection { return "\(dir) \(speed)" }
        return speed
    }

    /// Peak of the forecast range — NWS writes "2 to 10 mph" for a day and
    /// "2 mph" for an hour, and the day's gustiest number is the one worth
    /// planning an evening outdoors around.
    var maxWindMPH: Int? {
        guard let windSpeed else { return nil }
        return windSpeed.split(whereSeparator: { !$0.isNumber })
            .compactMap { Int($0) }
            .max()
    }

    /// "South at 10" — read aloud rather than decoded.
    var windSpelled: String? {
        guard let mph = maxWindMPH else { return nil }
        guard mph > 0 else { return "Calm" }
        guard let dir = windDirection, !dir.isEmpty else { return "\(mph) mph" }
        return "\(Compass.spelled(dir)) at \(mph)"
    }

    /// A one- or two-word condition to sit under the icon. Derived from the
    /// same prose the symbol is, so the word and the glyph never disagree.
    var conditionLabel: String {
        let text = shortForecast.lowercased()
        switch true {
        case text.contains("thunder"): return "Thunderstorms"
        case text.contains("snow"), text.contains("flurr"): return "Snow"
        case text.contains("sleet"), text.contains("freezing"): return "Sleet"
        case text.contains("shower"): return "Showers"
        case text.contains("rain"): return "Rain"
        case text.contains("drizzle"): return "Drizzle"
        case text.contains("smoke"): return "Smoke"
        case text.contains("fog"): return "Fog"
        case text.contains("haze"): return "Haze"
        case text.contains("partly cloudy"), text.contains("partly sunny"):
            return "Partly Cloudy"
        case text.contains("mostly cloudy"): return "Mostly Cloudy"
        case text.contains("overcast"): return "Overcast"
        case text.contains("mostly sunny"): return "Mostly Sunny"
        case text.contains("mostly clear"): return "Mostly Clear"
        case text.contains("cloud"): return "Cloudy"
        case text.contains("wind"): return "Windy"
        case text.contains("sunny"): return "Sunny"
        case text.contains("clear"): return "Clear"
        default: return isDaytime ? "Sunny" : "Clear"
        }
    }

    /// Maps NWS prose to an SF Symbol. NWS text is fairly constrained, so
    /// substring matching holds up well in practice.
    var symbol: String {
        let text = shortForecast.lowercased()
        switch true {
        case text.contains("thunder"): return "cloud.bolt.rain.fill"
        case text.contains("snow"), text.contains("flurr"): return "cloud.snow.fill"
        case text.contains("sleet"), text.contains("freezing"): return "cloud.sleet.fill"
        case text.contains("rain"), text.contains("shower"): return "cloud.rain.fill"
        case text.contains("drizzle"): return "cloud.drizzle.fill"
        case text.contains("fog"), text.contains("haze"), text.contains("smoke"):
            return "cloud.fog.fill"
        case text.contains("mostly cloudy"), text.contains("overcast"): return "cloud.fill"
        case text.contains("partly cloudy"), text.contains("partly sunny"),
             text.contains("mostly sunny"), text.contains("mostly clear"):
            return isDaytime ? "cloud.sun.fill" : "cloud.moon.fill"
        case text.contains("cloud"): return "cloud.fill"
        case text.contains("wind"): return "wind"
        default: return isDaytime ? "sun.max.fill" : "moon.stars.fill"
        }
    }
}

// MARK: - Service

@Observable
final class WeatherService {

    /// Replace with your own contact string before shipping. NWS asks that this
    /// identify the app and give them a way to reach you if it misbehaves.
    static let userAgent = "LincolnCountyFairApp/1.0 (kalusjg@yahoo.com)"

    enum State {
        case idle
        case loading
        case loaded(hourly: [ForecastPeriod], daily: [ForecastPeriod])
        case failed(String)
    }

    private(set) var state: State = .idle
    private(set) var lastUpdated: Date?

    private var cachedForecastURL: URL?
    private var cachedHourlyURL: URL?

    var hourly: [ForecastPeriod] {
        if case .loaded(let hourly, _) = state { return hourly }
        return []
    }

    var daily: [ForecastPeriod] {
        if case .loaded(_, let daily) = state { return daily }
        return []
    }

    /// The period covering right now, which is what the Now tab leads with.
    func current(at date: Date = .now) -> ForecastPeriod? {
        hourly.first { date >= $0.startTime && date < $0.endTime } ?? hourly.first
    }

    /// Daytime periods only, one per day, for the schedule tab's day strip.
    var dailyHighlights: [ForecastPeriod] {
        daily.filter(\.isDaytime)
    }

    func forecast(forDayContaining date: Date, calendar: Calendar) -> ForecastPeriod? {
        daily.first { calendar.isDate($0.startTime, inSameDayAs: date) && $0.isDaytime }
    }

    /// Hourly periods overlapping a window — the hours an event actually runs.
    func hourly(overlapping start: Date, _ end: Date) -> [ForecastPeriod] {
        hourly.filter { $0.startTime < end && $0.endTime > start }
    }

    /// Temperature across an event, in the order it will be felt: what it is
    /// when gates open, and what it has fallen to by the end. Written "75–65°"
    /// rather than low-to-high, because an evening grandstand show cools off
    /// and the second number is the one you bring a jacket for.
    ///
    /// Nil past the end of the hourly forecast, which runs about seven days.
    func temperatureRange(from start: Date, to end: Date) -> (first: Int, last: Int)? {
        let periods = hourly(overlapping: start, end).sorted { $0.startTime < $1.startTime }
        guard let first = periods.first, let last = periods.last else { return nil }
        return (first.temperature, last.temperature)
    }

    // MARK: - Fetch

    @MainActor
    func load(latitude: Double, longitude: Double, force: Bool = false) async {
        if case .loading = state { return }
        if !force, let lastUpdated, Date.now.timeIntervalSince(lastUpdated) < 900 {
            return // NWS updates hourly; refetching more often than every 15 min is noise.
        }

        state = .loading
        do {
            let (forecastURL, hourlyURL) = try await resolveEndpoints(latitude: latitude,
                                                                     longitude: longitude)
            async let hourlyTask: [ForecastPeriod] = fetchPeriods(from: hourlyURL)
            async let dailyTask: [ForecastPeriod] = fetchPeriods(from: forecastURL)
            let (hourly, daily) = try await (hourlyTask, dailyTask)
            state = .loaded(hourly: hourly, daily: daily)
            lastUpdated = .now
        } catch is CancellationError {
            state = .idle
        } catch let error as URLError where error.code == .notConnectedToInternet {
            state = .failed("No connection. The schedule still works offline.")
        } catch {
            state = .failed("Weather is unavailable right now.")
        }
    }

    private func resolveEndpoints(latitude: Double,
                                  longitude: Double) async throws -> (URL, URL) {
        if let forecast = cachedForecastURL, let hourly = cachedHourlyURL {
            return (forecast, hourly)
        }
        // NWS wants no more than four decimal places on the points lookup.
        let lat = String(format: "%.4f", latitude)
        let lon = String(format: "%.4f", longitude)
        guard let url = URL(string: "https://api.weather.gov/points/\(lat),\(lon)") else {
            throw URLError(.badURL)
        }
        let points: PointsResponse = try await get(url)
        cachedForecastURL = points.properties.forecast
        cachedHourlyURL = points.properties.forecastHourly
        return (points.properties.forecast, points.properties.forecastHourly)
    }

    private func fetchPeriods(from url: URL) async throws -> [ForecastPeriod] {
        let response: ForecastResponse = try await get(url)
        return response.properties.periods
    }

    private func get<T: Decodable>(_ url: URL) async throws -> T {
        var request = URLRequest(url: url)
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/geo+json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 15

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        guard (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(T.self, from: data)
    }
}
