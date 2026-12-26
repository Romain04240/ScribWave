// ScribWave. Public avatars are fetched only after explicit, session-local opt-in.
import AppKit
import BetterWisprCore
import SwiftUI

private final class AvatarRedirectGuard: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? { nil }
}

@MainActor private enum ContributorAvatarLoader {
    static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = URLCache(memoryCapacity: 2 * 1024 * 1024, diskCapacity: 0)
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        config.timeoutIntervalForRequest = 5
        config.timeoutIntervalForResource = 10
        return URLSession(configuration: config, delegate: AvatarRedirectGuard(), delegateQueue: nil)
    }()

    static func image(_ url: URL) async -> NSImage? {
        guard url.scheme == "https", url.host == "avatars.githubusercontent.com",
              url.user == nil, url.password == nil, url.port == nil,
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        components.queryItems = (components.queryItems ?? []) + [URLQueryItem(name: "s", value: "128")]
        guard let requestURL = components.url else { return nil }
        do {
            let (bytes, response) = try await session.bytes(from: requestURL)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  response.url?.host == "avatars.githubusercontent.com",
                  response.mimeType?.hasPrefix("image/") == true,
                  response.expectedContentLength <= 256 * 1024 else { return nil }
            var data = Data()
            for try await byte in bytes {
                guard !Task.isCancelled, data.count < 256 * 1024 else { return nil }
                data.append(byte)
            }
            return NSImage(data: data)
        } catch { return nil }
    }
}

struct ContributorAvatar: View {
    let name: String
    let identity: ContributorIdentity?
    let enabled: Bool
    @State private var image: NSImage?

    var body: some View {
        Group {
            if let identity {
                Link(destination: identity.profile) { face }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L10n.tr("GitHub profile: %@", identity.login))
            } else {
                face.accessibilityHidden(true)
            }
        }
        .task(id: enabled) {
            image = nil
            guard enabled, let identity else { return }
            let loaded = await ContributorAvatarLoader.image(identity.avatar)
            if !Task.isCancelled { image = loaded }
        }
    }

    private var face: some View {
        ZStack {
            Circle().fill(.secondary.opacity(0.13))
            if enabled, let image {
                Image(nsImage: image).resizable().scaledToFill()
            } else {
                Text(String(name.prefix(2)).uppercased())
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 48, height: 48)
        .clipShape(Circle())
    }
}
