//
//  APIService.swift
//  FellasBarApp
//

import Foundation

actor APIService {
    static let shared = APIService()

    private static let productionBaseURL = "https://web-production-24bb25.up.railway.app"
    private let baseURL: String

    init(baseURL: String = APIService.productionBaseURL) {
        self.baseURL = baseURL
    }

    // MARK: - Public API

    func fetchAllVenues() async throws -> [Venue] {
        let url = try buildURL(path: "/api/venues")
        return try await request(url: url)
    }

    func fetchNearbyVenues(lat: Double, lng: Double, radiusMiles: Double = 5) async throws -> [Venue] {
        var components = try buildURLComponents(path: "/api/venues/nearby")
        components.queryItems = [
            URLQueryItem(name: "lat", value: String(lat)),
            URLQueryItem(name: "lng", value: String(lng)),
            URLQueryItem(name: "radiusMiles", value: String(radiusMiles))
        ]
        guard let url = components.url else {
            throw APIError.invalidURL
        }
        return try await request(url: url)
    }

    func fetchVenueDetail(id: Int64) async throws -> Venue {
        let url = try buildURL(path: "/api/venues/\(id)")
        return try await request(url: url)
    }

    // MARK: - Private Helpers

    private func buildURLComponents(path: String) throws -> URLComponents {
        guard var components = URLComponents(string: baseURL) else {
            throw APIError.invalidURL
        }
        components.path = path
        return components
    }

    private func buildURL(path: String) throws -> URL {
        let components = try buildURLComponents(path: path)
        guard let url = components.url else {
            throw APIError.invalidURL
        }
        return url
    }

    private func request<T: Decodable>(url: URL, retries: Int = 2) async throws -> T {
        do {
            let (data, response) = try await URLSession.shared.data(from: url)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }
            guard (200...299).contains(httpResponse.statusCode) else {
                throw APIError.httpError(statusCode: httpResponse.statusCode)
            }

            return try JSONDecoder().decode(T.self, from: data)
        } catch let error as APIError {
            // Don't retry 4xx client errors or decoding failures
            if case .httpError(let code) = error, (400...499).contains(code) { throw error }
            if retries > 0 {
                try await Task.sleep(nanoseconds: 500_000_000) // 0.5s
                return try await request(url: url, retries: retries - 1)
            }
            throw error
        } catch {
            if retries > 0 {
                try await Task.sleep(nanoseconds: 500_000_000) // 0.5s
                return try await request(url: url, retries: retries - 1)
            }
            throw error
        }
    }
}

// MARK: - Errors

enum APIError: LocalizedError {
    case invalidURL
    case invalidResponse
    case httpError(statusCode: Int)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid URL"
        case .invalidResponse:
            return "Invalid response from server"
        case .httpError(let code):
            return "Server returned status \(code)"
        }
    }
}
