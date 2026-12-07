import Foundation
import UIKit

enum SocialURLHelper {
    /// Normalizes an Instagram handle by trimming whitespace, stripping leading `@`,
    /// and extracting the username if a full Instagram URL was pasted.
    static func normalizeInstagramHandle(_ raw: String) -> String {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }

        if let extracted = extractUsernameFromURLString(trimmed, hostKeywords: ["instagram.com", "instagr.am"]) {
            trimmed = extracted
        }

        while trimmed.hasPrefix("@") {
            trimmed.removeFirst()
        }

        // Remove internal spaces and trailing slashes
        trimmed = trimmed
            .replacingOccurrences(of: " ", with: "")
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        return trimmed
    }

    /// Generates a canonical Instagram web profile URL string from a handle.
    static func instagramWebURLString(fromHandle rawHandle: String) -> String {
        let handle = normalizeInstagramHandle(rawHandle)
        guard !handle.isEmpty else { return "" }
        return "https://www.instagram.com/\(handle)/"
    }

    /// Sanitizes an arbitrary user-entered URL string so `UIApplication.shared.open`
    /// never crashes or fails on missing schemes, spaces, or trailing whitespace.
    static func sanitizeWebURL(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let withScheme: String
        let lower = trimmed.lowercased()
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") {
            withScheme = trimmed
        } else {
            withScheme = "https://\(trimmed)"
        }

        if let directURL = URL(string: withScheme), directURL.host != nil {
            return directURL
        }

        let encoded = withScheme.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? withScheme
        return URL(string: encoded)
    }

    /// Extracts an Instagram username from either a handle or a URL string.
    static func extractInstagramUsername(handle: String, link: String) -> String? {
        let cleanHandle = normalizeInstagramHandle(handle)
        if !cleanHandle.isEmpty {
            return cleanHandle
        }
        let trimmedLink = link.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedLink.isEmpty else { return nil }
        return extractUsernameFromURLString(trimmedLink, hostKeywords: ["instagram.com", "instagr.am"])
    }

    /// Builds the native app URL (`instagram://user?username=...`) and Safari fallback URL.
    static func instagramURLs(handle: String, link: String) -> (appURL: URL?, webURL: URL?) {
        let username = extractInstagramUsername(handle: handle, link: link)
        let webURL: URL?
        if let sanitizedLink = sanitizeWebURL(link) {
            webURL = sanitizedLink
        } else if let username {
            webURL = URL(string: "https://www.instagram.com/\(username)/")
        } else {
            webURL = nil
        }

        let appURL: URL?
        if let username,
           let encodedUser = username.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
            appURL = URL(string: "instagram://user?username=\(encodedUser)")
        } else {
            appURL = nil
        }

        return (appURL, webURL)
    }

    /// Builds the native Facebook app URL (`fb://facewebmodal/f?href=...`) and Safari fallback URL.
    static func facebookURLs(name: String, link: String) -> (appURL: URL?, webURL: URL?) {
        let trimmedLink = link.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)

        let webURL: URL?
        if let sanitized = sanitizeWebURL(trimmedLink) {
            webURL = sanitized
        } else if !trimmedName.isEmpty {
            let slug = trimmedName
                .trimmingCharacters(in: CharacterSet(charactersIn: "@/ "))
                .replacingOccurrences(of: " ", with: "")
            webURL = slug.isEmpty ? nil : URL(string: "https://www.facebook.com/\(slug)")
        } else {
            webURL = nil
        }

        let appURL: URL?
        if let webString = webURL?.absoluteString,
           let encodedHref = webString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
            appURL = URL(string: "fb://facewebmodal/f?href=\(encodedHref)")
        } else {
            appURL = nil
        }

        return (appURL, webURL)
    }

    /// Opens Instagram in the native app if installed, otherwise falls back to Safari.
    @MainActor
    static func openInstagram(handle: String, link: String) {
        let targets = instagramURLs(handle: handle, link: link)
        openWithAppFallback(appURL: targets.appURL, webURL: targets.webURL)
    }

    /// Opens Facebook in the native app if installed, otherwise falls back to Safari.
    @MainActor
    static func openFacebook(name: String, link: String) {
        let targets = facebookURLs(name: name, link: link)
        openWithAppFallback(appURL: targets.appURL, webURL: targets.webURL)
    }

    @MainActor
    static func openWithAppFallback(appURL: URL?, webURL: URL?) {
        let application = UIApplication.shared
        if let appURL, application.canOpenURL(appURL) {
            application.open(appURL, options: [:]) { success in
                if !success, let webURL {
                    Task { @MainActor in
                        application.open(webURL, options: [:], completionHandler: nil)
                    }
                }
            }
            return
        }

        if let webURL {
            application.open(webURL, options: [:], completionHandler: nil)
        }
    }

    private static func extractUsernameFromURLString(_ raw: String, hostKeywords: [String]) -> String? {
        guard let url = sanitizeWebURL(raw),
              let host = url.host?.lowercased(),
              hostKeywords.contains(where: { host.contains($0) }) else {
            return nil
        }
        let pathComponents = url.pathComponents.filter { $0 != "/" && !$0.isEmpty }
        guard let first = pathComponents.first else { return nil }
        let reserved = Set(["p", "reel", "reels", "stories", "explore", "accounts", "tv"])
        guard !reserved.contains(first.lowercased()) else { return nil }
        return first
    }
}
