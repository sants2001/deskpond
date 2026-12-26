import AppKit

final class UpdateChecker {
    private struct Feed: Decodable {
        struct Build: Decodable { let version: String }
        let mac: Build
    }
    let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
    private let defaults = UserDefaults.standard
    private var show: (String?) -> Void = { _ in }
    private var checking = false
    private var requested = false
    private var timer: Timer?
    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForResource = 14
        config.httpShouldSetCookies = false
        return URLSession(configuration: config)
    }()

    var enabled: Bool {
        get { !defaults.bool(forKey: "disable-update-checks") }
        set {
            defaults.set(!newValue, forKey: "disable-update-checks")
            if !newValue { show(nil) }
        }
    }

    static func available(_ data: Data, current: String) throws -> String? {
        let next = try JSONDecoder().decode(Feed.self, from: data).mac.version
        guard next.wholeMatch(of: #/[0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4}/#) != nil else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return next.compare(current, options: .numeric) == .orderedDescending ? next : nil
    }

    func start(show: @escaping (String?) -> Void) {
        self.show = show
        check()
        timer = Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { [weak self] _ in self?.check() }
    }

    func later() {
        defaults.set(Date().addingTimeInterval(86400), forKey: "update-reminder")
        show(nil)
    }

    func download(_ version: String) {
        let url = "https://github.com/sants2001/deskpond/releases/download/v\(version)/Deskpond-\(version)-macOS-universal.zip"
        if NSWorkspace.shared.open(URL(string: url)!) { later() }
    }

    func check(manual: Bool = false) {
        let date = Date()
        let reminder = defaults.object(forKey: "update-reminder") as? Date ?? .distantPast
        let last = defaults.object(forKey: "update-checked") as? Date ?? .distantPast
        guard manual || (enabled && date >= reminder) else { return }
        if !manual && (0..<86400).contains(date.timeIntervalSince(last)) {
            if let payload = defaults.data(forKey: "update-feed") {
                show(try? Self.available(payload, current: version))
            }
            return
        }
        requested = requested || manual
        guard !checking else { return }
        checking = true
        let url = URL(string: "https://deskpond.vercel.app/api/releases")!
        session.dataTask(with: url) { [weak self] data,response,_ in
            DispatchQueue.main.async {
                guard let self else { return }
                let interactive = self.requested
                self.requested = false
                self.checking = false
                guard interactive || self.enabled else { return }
                let next: String?
                do {
                    guard let data, data.count <= 16384, (response as? HTTPURLResponse)?.statusCode == 200 else {
                        throw URLError(.badServerResponse)
                    }
                    next = try Self.available(data, current: self.version)
                    self.defaults.set(data, forKey: "update-feed")
                    self.defaults.set(Date(), forKey: "update-checked")
                } catch {
                    if interactive { self.prompt("Couldn’t check for updates", "Check your connection and try again.") }
                    return
                }
                if !interactive, let until = self.defaults.object(forKey: "update-reminder") as? Date, Date() < until { return }
                self.show(next)
                if interactive {
                    if let next {
                        self.prompt("Deskpond \(next) is available", "Quit Deskpond after downloading, then replace the app in Applications. Your local save stays in place.", next)
                    } else {
                        self.prompt("Deskpond is up to date", "Installed version \(self.version)")
                    }
                }
            }
        }.resume()
    }

    private func prompt(_ title: String, _ details: String, _ next: String? = nil) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = details
        if let next {
            alert.addButton(withTitle: "Download update")
            alert.addButton(withTitle: "Remind me later")
            if alert.runModal() == .alertFirstButtonReturn { download(next) } else { later() }
        } else { alert.runModal() }
    }
}
