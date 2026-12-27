import Foundation

public struct WeatherSnapshot: Equatable, Sendable {
    public let temperatureCelsius: Double
    public let weatherCode: Int
    public let windSpeedKmh: Double
    public let iconId: IconId
    public let summary: String
    public let fetchedAt: Date

    public init(
        temperatureCelsius: Double,
        weatherCode: Int,
        windSpeedKmh: Double,
        iconId: IconId,
        summary: String,
        fetchedAt: Date = Date()
    ) {
        self.temperatureCelsius = temperatureCelsius
        self.weatherCode = weatherCode
        self.windSpeedKmh = windSpeedKmh
        self.iconId = iconId
        self.summary = summary
        self.fetchedAt = fetchedAt
    }

    public var formattedTemp: String {
        String(format: "%.0f°C", temperatureCelsius.rounded())
    }
}

public final class WeatherService {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func fetchCurrentWeather(latitude: Double, longitude: Double) async throws -> WeatherSnapshot {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,weather_code,wind_speed_10m"),
            URLQueryItem(name: "timezone", value: "auto")
        ]
        guard let url = components.url else {
            throw URLError(.badURL)
        }
        let (data, _) = try await session.data(from: url)
        return try Self.decode(openMeteoData: data)
    }

    public static func decode(openMeteoData data: Data) throws -> WeatherSnapshot {
        let decoded = try JSONDecoder().decode(OpenMeteoResponse.self, from: data)
        let code = decoded.current.weatherCode
        let (icon, summary) = mapWmoCode(code)
        return WeatherSnapshot(
            temperatureCelsius: decoded.current.temperature2m,
            weatherCode: code,
            windSpeedKmh: decoded.current.windSpeed10m,
            iconId: icon,
            summary: summary
        )
    }

    public static func mapWmoCode(_ code: Int) -> (IconId, String) {
        switch code {
        case 0: return (.weatherSunny, "Clear")
        case 1, 2: return (.weatherSunAndCloud, "Partly Cloudy")
        case 3: return (.weatherCloudy, "Cloudy")
        case 45, 48: return (.weatherFog, "Fog")
        case 51...67, 80...82: return (.weatherRain, "Rain")
        case 71...77, 85, 86: return (.weatherSnow, "Snow")
        case 95...99: return (.weatherStorm, "Thunderstorm")
        default: return (.weatherCloudy, "Cloudy")
        }
    }
}

private struct OpenMeteoResponse: Decodable {
    struct Current: Decodable {
        let temperature2m: Double
        let weatherCode: Int
        let windSpeed10m: Double

        enum CodingKeys: String, CodingKey {
            case temperature2m = "temperature_2m"
            case weatherCode = "weather_code"
            case windSpeed10m = "wind_speed_10m"
        }
    }

    let current: Current
}
