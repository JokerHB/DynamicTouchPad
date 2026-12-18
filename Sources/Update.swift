import Foundation

struct AppVersion: Equatable, Comparable, CustomStringConvertible {
    let components: [Int]

    init?(_ text: String) {
        var value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.first == "v" || value.first == "V" { value.removeFirst() }
        let parts = value.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...3).contains(parts.count) else { return nil }
        var numbers = [Int]()
        for part in parts {
            guard !part.isEmpty, part.allSatisfy({ $0.isNumber }), let number = Int(part) else { return nil }
            numbers.append(number)
        }
        while numbers.count < 3 { numbers.append(0) }
        components = numbers
    }

    var description: String {
        components.map(String.init).joined(separator: ".")
    }

    static func < (lhs: AppVersion, rhs: AppVersion) -> Bool {
        lhs.components.lexicographicallyPrecedes(rhs.components)
    }
}

struct ReleaseInfo: Equatable {
    let version: AppVersion
    let pageURL: URL
}

enum UpdateOutcome: Equatable {
    case upToDate
    case available(ReleaseInfo)
}

enum UpdateError: Error, Equatable {
    case network
    case noRelease
    case server(Int)
    case invalidResponse
    case invalidVersion

    var message: String {
        switch self {
        case .network:
            return "Couldn't reach GitHub. Check your internet connection and try again."
        case .noRelease:
            return "No published release was found on GitHub."
        case .server(let code):
            return "GitHub couldn't complete the update check (HTTP \(code)). Try again later."
        case .invalidResponse:
            return "GitHub returned an unexpected response. Try again later."
        case .invalidVersion:
            return "The installed version number couldn't be read."
        }
    }
}

enum UpdateChecker {
    static let repositoryPage = URL(string: "https://github.com/JokerHB/DynamicTouchPad")!
    static let releasesPage = URL(string: "https://github.com/JokerHB/DynamicTouchPad/releases")!
    static let latestReleasePage = URL(string: "https://github.com/JokerHB/DynamicTouchPad/releases/latest")!
    static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        configuration.httpCookieStorage = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForRequest = 15
        return URLSession(configuration: configuration)
    }()

    static func request(currentVersion: String) -> URLRequest {
        var request = URLRequest(url: latestReleasePage, cachePolicy: .reloadIgnoringLocalCacheData,
                                 timeoutInterval: 15)
        request.httpMethod = "HEAD"
        request.httpShouldHandleCookies = false
        request.setValue("DynamicTouchPad/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        return request
    }

    // Follow GitHub's latest-release redirect and read the tag from its final
    // URL. This avoids the unauthenticated API's low hourly rate limit.
    static func release(from url: URL) throws -> ReleaseInfo {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.scheme?.lowercased() == "https",
              components.host?.lowercased() == "github.com",
              components.port == nil || components.port == 443 else { throw UpdateError.invalidResponse }
        let parts = components.path.split(separator: "/").map(String.init)
        if parts == ["JokerHB", "DynamicTouchPad", "releases"] { throw UpdateError.noRelease }
        guard parts.count == 5,
              Array(parts.prefix(2)) == ["JokerHB", "DynamicTouchPad"],
              parts[2] == "releases", parts[3] == "tag",
              let version = AppVersion(parts[4]) else { throw UpdateError.invalidResponse }
        return ReleaseInfo(version: version, pageURL: url)
    }

    static func outcome(currentVersion: String, release: ReleaseInfo) throws -> UpdateOutcome {
        guard let current = AppVersion(currentVersion) else { throw UpdateError.invalidVersion }
        return release.version > current ? .available(release) : .upToDate
    }

    static func check(currentVersion: String,
                      completion: @escaping (Result<UpdateOutcome, UpdateError>) -> Void) -> URLSessionDataTask {
        let task = session.dataTask(with: request(currentVersion: currentVersion)) { _, response, error in
            let result: Result<UpdateOutcome, UpdateError>
            if error != nil {
                result = .failure(.network)
            } else {
                do {
                    guard let response = response as? HTTPURLResponse else { throw UpdateError.invalidResponse }
                    if response.statusCode == 404 { throw UpdateError.noRelease }
                    guard (200..<300).contains(response.statusCode) else {
                        throw UpdateError.server(response.statusCode)
                    }
                    guard let url = response.url else { throw UpdateError.invalidResponse }
                    let release = try release(from: url)
                    result = .success(try outcome(currentVersion: currentVersion, release: release))
                } catch let error as UpdateError {
                    result = .failure(error)
                } catch {
                    result = .failure(.invalidResponse)
                }
            }
            DispatchQueue.main.async { completion(result) }
        }
        task.resume()
        return task
    }
}
