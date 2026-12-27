import Foundation

public struct GarageWebhook: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var urlString: String
    public var httpMethod: String
    public var headers: [String: String]
    public var body: String
    public var latitude: Double?
    public var longitude: Double?
    public var triggerRadiusMeters: Double

    public init(
        id: UUID = UUID(),
        name: String,
        urlString: String,
        httpMethod: String = "POST",
        headers: [String: String] = [:],
        body: String = "",
        latitude: Double? = nil,
        longitude: Double? = nil,
        triggerRadiusMeters: Double = 80.0
    ) {
        self.id = id
        self.name = name
        self.urlString = urlString
        self.httpMethod = httpMethod
        self.headers = headers
        self.body = body
        self.latitude = latitude
        self.longitude = longitude
        self.triggerRadiusMeters = triggerRadiusMeters
    }

    public func isWithinProximity(of location: GeoCoordinate) -> Bool {
        guard let lat = latitude, let lon = longitude else { return false }
        let target = GeoCoordinate(latitude: lat, longitude: lon)
        return location.distanceMeters(to: target) <= triggerRadiusMeters
    }
}

public final class GarageWebhookService {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func trigger(_ webhook: GarageWebhook) async throws -> Int {
        guard let url = URL(string: webhook.urlString) else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url)
        request.httpMethod = webhook.httpMethod
        request.timeoutInterval = 8.0
        for (k, v) in webhook.headers {
            request.setValue(v, forHTTPHeaderField: k)
        }
        if !webhook.body.isEmpty && webhook.httpMethod.uppercased() != "GET" {
            request.httpBody = Data(webhook.body.utf8)
        }
        let (_, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        return http.statusCode
    }
}
