import AppKit
import CryptoKit

struct SignedUpdate: Codable {
    let version: String
    let size: Int
    let sha256, signature: String
    static let key = "BBtsZms1E7kn4tnddsYyvxxe6K1/1YXQkKVJVIBV4VJRAZNRfHDNON6TPhwNATJO/pUWYR9KtadrIjTS+Gs0lG0="
    var filename: String { "Deskpond-\(version)-macOS-universal.zip" }
    static func hash(_ data: Data) -> String {
        SHA256.hash(data:data).map { String(format:"%02x",$0) }.joined()
    }
    func validate() throws {
        let message = Data("deskpond-release-v1\nsants2001/deskpond\n\(version)\n\(filename)\n\(size)\nsha256:\(sha256)".utf8)
        guard version.wholeMatch(of:#/(?:0|[1-9][0-9]{0,3})\.(?:0|[1-9][0-9]{0,3})\.(?:0|[1-9][0-9]{0,3})/#) != nil,
              (1...67108864).contains(size), sha256.wholeMatch(of:#/[a-f0-9]{64}/#) != nil,
              let raw = Data(base64Encoded:signature),
              let sig = try? P256.Signing.ECDSASignature(rawRepresentation:raw),
              try P256.Signing.PublicKey(x963Representation:Data(base64Encoded:Self.key)!).isValidSignature(sig,for:message)
        else { throw URLError(.cannotParseResponse) }
    }

    static func verifyApp(_ app: URL, version: String, team: String) throws {
        let info = try Data(contentsOf:app.appendingPathComponent("Contents/Info.plist"))
        let values = try PropertyListSerialization.propertyList(from:info,format:nil) as? [String:Any]
        var code: SecStaticCode?
        var rule: SecRequirement?
        let requirement = "anchor apple generic and identifier \"app.deskpond.game\" and certificate leaf[subject.OU] = \"\(team)\" and certificate leaf[field.1.2.840.113635.100.6.1.13] exists"
        guard values?["CFBundleShortVersionString"] as? String == version,
              SecStaticCodeCreateWithPath(app as CFURL,[],&code) == errSecSuccess, let code,
              SecRequirementCreateWithString(requirement as CFString,[],&rule) == errSecSuccess, let rule,
              SecStaticCodeCheckValidity(code,SecCSFlags(rawValue:kSecCSCheckAllArchitectures),rule) == errSecSuccess
        else { throw CocoaError(.fileReadCorruptFile) }
    }

    func unpack(_ bytes: Data, in folder: URL) throws -> URL {
        try validate()
        guard bytes.count == size, Self.hash(bytes) == sha256 else { throw URLError(.cannotDecodeContentData) }
        let zip = folder.appendingPathComponent("update.zip")
        try bytes.write(to:zip,options:.withoutOverwriting)
        let process = Process()
        process.executableURL = URL(fileURLWithPath:"/usr/bin/ditto")
        process.arguments = ["-xk",zip.path,folder.path]
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw CocoaError(.fileReadCorruptFile) }
        let app = folder.appendingPathComponent("Deskpond.app")
        try Self.verifyApp(app,version:version,team:"S48RKAX9K8")
        return app
    }
}

private final class ReleaseRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        guard request.url?.scheme == "https", request.url?.host == "release-assets.githubusercontent.com" else {
            completionHandler(nil)
            return
        }
        completionHandler(request)
    }
}

final class UpdateChecker {
    let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
    private let defaults = UserDefaults.standard
    var enabled: Bool {
        get { !defaults.bool(forKey:"disable-update-checks") }
        set {
            defaults.set(!newValue,forKey:"disable-update-checks")
            if !newValue { show(nil) }
        }
    }
    var canRestart: () -> Bool = { true }
    private var show: (String?) -> Void = { _ in }
    private var pending: SignedUpdate?
    private var checking = false
    private var installing = false
    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.urlCache = nil
        config.timeoutIntervalForResource = 180
        return URLSession(configuration:config,delegate:ReleaseRedirect(),delegateQueue:nil)
    }()
    private struct Feed: Decodable { let mac: SignedUpdate }
    static func available(_ data: Data, current: String) throws -> SignedUpdate? {
        let item = try JSONDecoder().decode(Feed.self,from:data).mac
        try item.validate()
        return item.version.compare(current,options:.numeric) == .orderedDescending ? item : nil
    }

    func start(show: @escaping (String?) -> Void) {
        self.show = show
        check()
        Timer.scheduledTimer(withTimeInterval:3600,repeats:true) { [weak self] _ in self?.check() }
    }
    func later() {
        defaults.set(Date().addingTimeInterval(86400),forKey:"update-reminder")
        show(nil)
    }
    func check(manual: Bool = false) {
        guard !checking, !installing, manual || (enabled && !snoozed) else { return }
        checking = true
        Task { @MainActor in
            defer { checking = false }
            do {
                let data: Data
                if !manual, let date = defaults.object(forKey:"signed-update-checked") as? Date,
                   (0..<86400).contains(Date().timeIntervalSince(date)), let cached = defaults.data(forKey:"signed-update-feed") {
                    data = cached
                } else {
                    let url = URL(string:"https://deskpond.app/api/releases")!
                    let (body,response) = try await session.data(for:URLRequest(url:url,timeoutInterval:14))
                    guard (response as? HTTPURLResponse)?.statusCode == 200, body.count <= 16384 else { throw URLError(.badServerResponse) }
                    _ = try Self.available(body,current:version)
                    defaults.set(body,forKey:"signed-update-feed")
                    defaults.set(Date(),forKey:"signed-update-checked")
                    data = body
                }
                guard manual || (enabled && !snoozed) else { return }
                pending = try Self.available(data,current:version)
                show(pending?.version)
                if manual {
                    if let pending { download(pending.version) }
                    else { message("Deskpond is up to date","Deskpond \(version)") }
                }
            } catch {
                if manual { message("Couldn’t verify an update","Check your connection and try again.") }
            }
        }
    }
    private var snoozed: Bool {
        (defaults.object(forKey:"update-reminder") as? Date ?? .distantPast) > Date()
    }
    private func message(_ title: String, _ info: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = info
        alert.runModal()
    }
    func download(_ next: String) {
        guard !installing, let item = pending, next == item.version else { return }
        guard canRestart() else { message("Finish your cast first","Return to the lake to update."); return }
        let alert = NSAlert()
        alert.messageText = "Update Deskpond to \(next)?"
        alert.informativeText = "Download \(ByteCountFormatter.string(fromByteCount:Int64(item.size),countStyle:.file)), verify the app and restart. Your catches and settings stay on this Mac."
        alert.addButton(withTitle:"Update & Restart")
        alert.addButton(withTitle:"Remind Me Later")
        guard alert.runModal() == .alertFirstButtonReturn else { later(); return }
        installing = true
        show(nil)
        Task { @MainActor in
            defer { installing = false }
            do {
                let fm = FileManager.default
                let current = Bundle.main.bundleURL
                guard !current.path.contains("/AppTranslocation/"),fm.isWritableFile(atPath:current.deletingLastPathComponent().path) else {
                    message("Move Deskpond to Applications","Quit, move the app into your own Applications folder and reopen it before updating.")
                    show(next)
                    return
                }
                let url = URL(string:"https://github.com/sants2001/deskpond/releases/download/v\(item.version)/\(item.filename)")!
                let (file,response) = try await session.download(from:url)
                defer { try? fm.removeItem(at:file) }
                guard (response as? HTTPURLResponse)?.statusCode == 200,
                      try file.resourceValues(forKeys:[.fileSizeKey]).fileSize == item.size else { throw URLError(.badServerResponse) }
                let bytes = try Data(contentsOf:file)
                let folder = try fm.url(for:.itemReplacementDirectory,in:.userDomainMask,appropriateFor:current,create:true)
                defer { try? fm.removeItem(at:folder) }
                let staged = try await Task.detached { [bytes] in try item.unpack(bytes,in:folder) }.value
                guard canRestart() else { message("Finish your cast first","Update again from the lake."); show(next); return }
                let backup = "Deskpond Previous \(UUID().uuidString).app"
                let old = current.deletingLastPathComponent().appendingPathComponent(backup)
                _ = try fm.replaceItemAt(current,withItemAt:staged,backupItemName:backup,options:[.usingNewMetadataOnly,.withoutDeletingBackupItem])
                do {
                    let launch = NSWorkspace.OpenConfiguration()
                    launch.createsNewApplicationInstance = true
                    _ = try await NSWorkspace.shared.openApplication(at:current,configuration:launch)
                    try? fm.removeItem(at:old)
                    NSApp.terminate(nil)
                } catch {
                    _ = try fm.replaceItemAt(current,withItemAt:old,options:.usingNewMetadataOnly)
                    throw error
                }
            } catch {
                show(next)
                message("Update couldn’t finish","Your save is untouched. Check your connection and available space, then retry.")
            }
        }
    }
}
