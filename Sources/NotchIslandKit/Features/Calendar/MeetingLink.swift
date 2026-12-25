import AppKit
import Foundation

/// The services whose calls NotchIsland knows how to join.
nonisolated enum MeetingService: String, Sendable, Hashable, CaseIterable {
    case zoom, googleMeet, teams, webex, faceTime, slack, whereby, jitsi, goTo

    var title: String {
        switch self {
        case .zoom: "Zoom"
        case .googleMeet: "Google Meet"
        case .teams: "Microsoft Teams"
        case .webex: "Webex"
        case .faceTime: "FaceTime"
        case .slack: "Slack"
        case .whereby: "Whereby"
        case .jitsi: "Jitsi Meet"
        case .goTo: "GoTo Meeting"
        }
    }

    /// Hosts whose links are the service's own: exactly these, or anything under them.
    private var hosts: [String] {
        switch self {
        case .zoom: ["zoom.us", "zoom.com", "zoomgov.com"]
        case .googleMeet: ["meet.google.com"]
        case .teams: ["teams.microsoft.com", "teams.live.com", "teams.cloud.microsoft", "teams.microsoft.us"]
        case .webex: ["webex.com"]
        case .faceTime: ["facetime.apple.com"]
        case .slack: ["app.slack.com"]
        case .whereby: ["whereby.com"]
        case .jitsi: ["meet.jit.si"]
        case .goTo: ["meet.goto.com", "global.gotomeeting.com", "gotomeet.me"]
        }
    }

    /// Whose link `host` is, if it is one of the services'.
    static func of(host: String) -> MeetingService? {
        allCases.first { $0.hosts.contains { host == $0 || host.hasSuffix("." + $0) } }
    }

    /// Whether `url`, on one of this service's hosts, leads into a call — not to its help, its
    /// downloads, the numbers to dial or the meeting's options, which invitations name as well.
    fileprivate func isCall(_ url: URLComponents) -> Bool {
        let parts = url.path.split(separator: "/").map(String.init)
        let first = parts.first?.lowercased() ?? "", last = parts.last ?? ""
        func isNumber(_ text: String) -> Bool { text.count >= 6 && text.allSatisfy(\.isASCIINumber) }
        switch self {
        case .zoom:
            guard parts.count >= 2 else { return false }
            return switch first {
            case "j", "s", "w": !parts[1].isEmpty
            case "my": true
            case "wc": parts.contains(where: isNumber)
            default: false
            }
        case .googleMeet:
            if first == "lookup" { return parts.count == 2 }
            return parts.count == 1 && first.split(separator: "-", omittingEmptySubsequences: false).map(\.count) == [3, 4, 3]
                && first.allSatisfy { $0.isASCII && ($0.isLetter || $0 == "-") }
        case .teams:
            return parts.contains { $0.lowercased() == "meetup-join" } || (first == "meet" && parts.count >= 2)
        case .webex:
            if last.lowercased() == "j.php" { return url.queryItems?.contains { $0.name.lowercased() == "mtid" } == true }
            return parts.count >= 2 && ["meet", "join", "m"].contains(first)
                || ["webappng", "wbxmjs"].contains(first) && parts.contains { ["meeting", "joinservice", "download"].contains($0.lowercased()) }
        case .faceTime:
            return first == "join" && !(url.fragment ?? "").isEmpty
        case .slack:
            return first == "huddle" && parts.count >= 3
        case .whereby:
            // The rooms are on a team's own address (team.whereby.com/room); whereby.com itself is their site.
            return url.host?.lowercased() != "whereby.com" && url.host?.lowercased() != "www.whereby.com" && parts.count == 1
        case .jitsi:
            return parts.count == 1 && !first.hasPrefix("static")
        case .goTo:
            return first == "join" ? parts.count >= 2 : parts.count == 1 && !first.isEmpty
        }
    }
}

private nonisolated extension Character {
    var isASCIINumber: Bool { isASCII && isNumber }
}

/// The call an event is held in: the link Join opens, and whose it is.
///
/// Found in the event itself, on this Mac, by the services' own addresses (`MeetingService`): a link
/// to anything else never gets a Join button, however the invitation calls it. Always https, and
/// never one with a name and password before its host.
nonisolated struct MeetingLink: Sendable, Hashable {
    var service: MeetingService
    var url: URL

    /// How much of the notes is looked through: an invitation's link stands near its start or its end,
    /// and some paste a whole agenda.
    static let longest = 20_000

    /// The first call named in `texts`, looked through in order: an event's own link, its place, its notes.
    static func find(in texts: [String?]) -> MeetingLink? {
        for text in texts {
            if let text, let link = find(in: text) { return link }
        }
        return nil
    }

    static func find(in text: String) -> MeetingLink? {
        var text = text
        if text.utf8.count > longest { text = String(text.prefix(longest / 2)) + "\n" + String(text.suffix(longest / 2)) }
        // Most events name none: decided without the search below.
        guard needles.contains(where: { text.range(of: $0, options: .caseInsensitive) != nil }) else { return nil }
        let whole = NSRange(text.startIndex..., in: text)
        for match in links.matches(in: text, range: whole) {
            guard let range = Range(match.range, in: text) else { continue }
            if let link = MeetingLink(String(text[range])) { return link }
        }
        return nil
    }

    /// The call `address` leads to, also when a mail filter or Google wrapped its link in one of its own.
    init?(_ address: String) {
        guard let link = Self.link(address, depth: 0) else { return nil }
        self = link
    }

    private init(service: MeetingService, url: URL) {
        self.service = service
        self.url = url
    }

    private static func link(_ address: String, depth: Int) -> MeetingLink? {
        guard depth < 4 else { return nil }
        var address = trimmed(address.replacingOccurrences(of: "&amp;", with: "&", options: .caseInsensitive))
        if address.range(of: "://") == nil { address = "https://" + address }
        guard var parts = URLComponents(string: address), let scheme = parts.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = parts.host?.lowercased(), parts.user == nil, parts.password == nil,
              parts.port == nil || parts.port == 443 || parts.port == 80 else { return nil }
        if let service = MeetingService.of(host: host) {
            guard service.isCall(parts) else { return nil }
            parts.scheme = "https"
            parts.port = nil
            return parts.url.map { MeetingLink(service: service, url: $0) }
        }
        return unwrapped(parts, host: host, address: address).flatMap { link($0, depth: depth + 1) }
    }

    // MARK: Finding links in text

    private static let needles = MeetingService.allCases.flatMap { service -> [String] in
        switch service {
        case .zoom: ["zoom"]
        case .googleMeet: ["meet.google"]
        case .teams: ["teams."]
        case .webex: ["webex"]
        case .faceTime: ["facetime"]
        case .slack: ["slack.com"]
        case .whereby: ["whereby"]
        case .jitsi: ["jit.si"]
        case .goTo: ["goto"]
        }
    }

    /// An address in running text, with or without its scheme; not the end of an e-mail address or of another scheme's. A name
    /// between two dots is at most 63 letters long, as everywhere, so a long run of letters costs nothing.
    private static let links = try! NSRegularExpression(
        pattern: #"(?:(?<![a-z0-9@._%+-])https?://|(?<![a-z0-9@._%+/-]))(?:[a-z0-9-]{1,63}\.){1,8}[a-z]{2,24}(?::[0-9]{1,5})?(?:[/?#][^\s<>"'\\^`{}|\u201C\u201D\u2019]*)?"#,
        options: [.caseInsensitive])

    /// Without what a sentence puts after it: a full stop, a bracket it was not opened in.
    private static func trimmed(_ address: String) -> String {
        var address = address.trimmingCharacters(in: .whitespacesAndNewlines)
        while let last = address.last {
            if ".,;:!?*'\"\u{2026}>".contains(last) {
                address.removeLast()
            } else if let open = [")": "(", "]": "["][String(last)],
                      address.filter({ $0 == last }).count > address.filter({ String($0) == open }).count {
                address.removeLast()
            } else {
                break
            }
        }
        return address
    }

    // MARK: Wrapped links

    /// The link inside one a mail filter (Outlook's Safe Links, Proofpoint) or Google put round it; nil: it is none.
    private static func unwrapped(_ parts: URLComponents, host: String, address: String) -> String? {
        func query(_ names: String...) -> String? {
            names.lazy.compactMap { name in parts.queryItems?.first { $0.name.lowercased() == name }?.value }.first
        }
        if host.hasSuffix(".safelinks.protection.outlook.com") { return query("url") }
        if host == "www.google.com" || host == "google.com", parts.path == "/url" { return query("q", "url") }
        if host == "urldefense.proofpoint.com", parts.path.hasPrefix("/v2/url") {
            return query("u")?.replacingOccurrences(of: "_", with: "/").replacingOccurrences(of: "-", with: "%").removingPercentEncoding
        }
        if host == "urldefense.com" || host == "urldefense.us", let start = address.range(of: "/v3/__"),
           let end = address.range(of: "__;", range: start.upperBound..<address.endIndex) {
            return proofpoint(String(address[start.upperBound..<end.lowerBound]), replaced: String(address[end.upperBound...]))
        }
        return nil
    }

    /// Proofpoint's third form keeps the link readable, a "*" for each sign it took out: those are in
    /// order behind it, in Base64. Runs of them ("**A") it counts another way: such a link is left alone.
    private static func proofpoint(_ link: String, replaced: String) -> String? {
        guard link.contains("*") else { return link }
        guard !link.contains("**"), let end = replaced.range(of: "!!") else { return nil }
        var code = replaced[..<end.lowerBound].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        code += String(repeating: "=", count: (4 - code.count % 4) % 4)
        guard let data = Data(base64Encoded: code), let signs = String(data: data, encoding: .utf8),
              signs.count == link.filter({ $0 == "*" }).count else { return nil }
        var next = signs.makeIterator()
        return String(link.map { $0 == "*" ? next.next() ?? "*" : $0 })
    }
}

// MARK: Joining

nonisolated extension MeetingLink {
    /// The same call straight in the service's own app, by the address its web page opens the app with:
    /// no page left behind in the browser. nil: the link itself is what opens it.
    var appURL: URL? {
        guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        switch service {
        case .zoom:
            // A number to join by, and nothing of a registered guest's own (`tk`), which only the page knows how to pass on.
            let path = parts.path.split(separator: "/").map(String.init), items = parts.queryItems ?? []
            guard path.count == 2, path[0] == "j", path[1].allSatisfy(\.isASCIINumber), !items.contains(where: { $0.name == "tk" }) else { return nil }
            parts.scheme = "zoommtg"
            parts.path = "/join"
            parts.fragment = nil
            parts.queryItems = [URLQueryItem(name: "action", value: "join"), URLQueryItem(name: "confno", value: path[1])]
                + items.filter { $0.name == "pwd" }
            return parts.url
        case .teams:
            parts.scheme = "msteams"
            return parts.url
        default:
            return nil
        }
    }

    /// Joins: in the service's app where it is installed, else as the link opens (its app, the browser).
    @MainActor func open() {
        let workspace = NSWorkspace.shared
        if let appURL, workspace.urlForApplication(toOpen: appURL) != nil, workspace.open(appURL) { return }
        workspace.open(url)
    }
}
