import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Haalt de actuele Belgische lijst op bij radio-browser.info.
public struct RadioBrowserClient: Sendable {
    private static let hosts = ["de1.api.radio-browser.info", "fi1.api.radio-browser.info", "all.api.radio-browser.info"]

    public init() {}

    /// Ruwe JSON, zodat de app exact dat kan bewaren.
    public func fetchBelgium() async throws -> Data {
        var lastError: Error = URLError(.cannotFindHost)
        for host in Self.hosts {
            do {
                var request = URLRequest(url: URL(string: "https://\(host)/json/stations/bycountrycodeexact/BE?hidebroken=true")!)
                request.timeoutInterval = 15
                request.setValue("RadioBelgie/1.0", forHTTPHeaderField: "User-Agent")
                let (data, response) = try await URLSession.shared.data(for: request)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
                // Een lege of half afgebroken lijst mag een goede nooit vervangen.
                guard try RawStation.decodeList(data).count > 100 else { throw URLError(.cannotParseResponse) }
                return data
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                lastError = error
            }
        }
        throw lastError
    }
}
