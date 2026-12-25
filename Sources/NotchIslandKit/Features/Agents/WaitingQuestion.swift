import Foundation

/// A question an app asks in a window or a notification of its own, waiting where the user does not look (`WaitingApps`).
/// It is told of at the notch and led to, never answered from there: only the app knows what its buttons do.
nonisolated struct WaitingQuestion: Sendable, Equatable, Identifiable {
    enum Origin: Sendable, Equatable {
        case window
        /// A banner; the text is its ID in Notification Center.
        case notification(String)
    }

    var id = UUID()
    var pid: pid_t
    var app: String
    var headline: String
    var texts: [String]
    var buttons: [String]
    var origin: Origin

    /// As the card shows it. All that is written is, so that the user knows what waits before going there.
    var request: AgentRequest {
        var parts = texts.map { AgentRequest.Part(look: .plain, text: AgentText.visible($0)) }
        if !buttons.isEmpty { parts.append(.init(look: .label, text: buttons.map { "[ \(AgentText.visible($0)) ]" }.joined(separator: "  "))) }
        if parts.isEmpty { parts = [.init(look: .plain, text: AgentText.visible(headline))] }
        let name = AgentText.visible(app)
        return AgentRequest(id: id, session: Self.session(pid), kind: .elsewhere, asker: name, project: name, title: AgentText.visible(headline), parts: parts, signature: "")
    }

    static func session(_ pid: pid_t) -> String { "app \(pid)" }
}

/// A window as Accessibility tells it, only as much as it takes to know a question by.
nonisolated struct WaitingWindow: Sendable, Equatable {
    var isSheet = false
    var isModal = false
    /// A dialog by its kind ("AXDialog", "AXSystemDialog"): also said of palettes and settings, which can be closed.
    var isDialog = false
    var canBeClosed = false
    var title = ""
    var texts: [String] = []
    var buttons: [String] = []
    /// Lists, pages, long texts: something to work in, not a question.
    var hasContent = false
    /// Parts beside each other, as in macOS's own save panel: a question only where it asks something ("Do you want to
    /// keep…?"), not where a place to save is being picked.
    var isPanel = false
    /// Nothing covers it.
    var isInSight = false

    /// `windows`: the ones on the screen, the frontmost first. Not among them: on another Space, or hidden.
    static func isInSight(_ frame: CGRect, of pid: pid_t, among windows: [(pid: pid_t, frame: CGRect)]) -> Bool {
        // A sheet can be its window's part: the app's first window it lies in stands for it.
        guard frame.width > 0, frame.height > 0, let at = windows.firstIndex(where: { $0.pid == pid && $0.frame.insetBy(dx: -2, dy: -2).contains(frame) }) else { return false }
        let over = windows[..<at].map(\.frame)
        var free = 0
        for x in 0..<5 {
            for y in 0..<5 {
                let point = CGPoint(x: frame.minX + frame.width * (CGFloat(x) + 0.5) / 5, y: frame.minY + frame.height * (CGFloat(y) + 0.5) / 5)
                if !over.contains(where: { $0.contains(point) }) { free += 1 }
            }
        }
        return free >= 15
    }

    /// What stands before a field ("Save As:"), not what is asked.
    private static func isLabel(_ text: String) -> Bool { text.count <= 30 && (text.hasSuffix(":") || text.hasSuffix("：")) }

    /// Something to answer, whatever language it is in: a dialog with a text and two buttons or more.
    func question(pid: pid_t, app: String) -> WaitingQuestion? {
        guard isSheet || isModal || (isDialog && !canBeClosed), !hasContent, (2...5).contains(buttons.count) else { return nil }
        var texts = texts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty && !Self.isLabel($0) }
        if isPanel {
            guard let asked = texts.firstIndex(where: { $0.hasSuffix("?") || $0.hasSuffix("？") }) else { return nil }
            texts.insert(texts.remove(at: asked), at: 0)
        }
        guard let first = texts.first else { return nil }
        // Its first text is what is asked; one too long for a title stands whole below.
        let isTitle = first.count <= 120
        if isTitle { texts.removeFirst() }
        return WaitingQuestion(pid: pid, app: app, headline: isTitle ? first : String(localized: "Is waiting for an answer"), texts: texts, buttons: buttons, origin: .window)
    }
}

/// A notification's banner as Accessibility tells it.
nonisolated struct WaitingBanner: Sendable, Equatable {
    var id: String
    /// "App, title, text": the only place its app is named in.
    var label: String
    var title: String
    var body: String

    var app: String? {
        guard !title.isEmpty, let end = label.range(of: ", " + title)?.lowerBound, end > label.startIndex else { return nil }
        return String(label[..<end])
    }

    /// It asks for a yes, by its words: a notification says of itself only what it is written with.
    var asks: Bool {
        let text = (title + "\n" + body).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        return Self.words.contains { word in
            var from = text.startIndex
            while let found = text.range(of: word, range: from..<text.endIndex) {
                // The start of a word, however it ends: "approve", "approval".
                if found.lowerBound == text.startIndex || !text[text.index(before: found.lowerBound)].isLetter { return true }
                from = found.upperBound
            }
            return false
        }
    }

    private static let words = [
        "needs your", "need your", "needs permission", "need permission", "asks for permission", "asking for permission", "requests permission", "permission request", "permission to ",
        "permission needed", "permission required", "needs approval", "approval needed", "approval required", "approval request", "approve or ","requires approval", "requires your", "awaiting approval",
        "waiting for approval", "waiting for permission", "waiting for you", "waiting for your", "wants to ", "would like to ", "asks to ", "is requesting", "approve ", "confirm it", "confirm that it", "confirm your", "confirm sign", "action required", "sign-in request", "input needed",
        "engedelyt ker", "engedelyedre", "engedelyre var", "engedelyezed", "jovahagyas", "jovahagyod", "szeretne", "rad var", "valaszodra var", "megerosites",
        "genehmigung", "bestatig", "mochte ", "wartet auf", "autorisation", "approbation", "souhaite", "en attente de votre", "autorizacion", "aprobacion", "quiere ", "esperando tu", "approvazione", "autorizzazione", "vuole ", "in attesa",
    ].map { $0.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) }

    /// People writing to each other: their "can you approve this?" is a message, not a question of the app's.
    static func isTalk(bundle: String, category: String) -> Bool {
        category == "public.app-category.social-networking"
            || ["com.apple.MobileSMS", "com.apple.mail", "com.apple.FaceTime", "com.apple.mobilephone", "com.apple.iCal", "com.apple.reminders", "com.hnc.Discord", "com.microsoft.Outlook", "com.readdle.SparkDesktop"].contains(bundle)
    }
}
