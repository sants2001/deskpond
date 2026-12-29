#if !MAC_APP_STORE
import AppKit

struct Relocation {
    enum Origin { case downloads, mounted }
    enum Action { case move, install, update, open }

    let source: URL
    let destination: URL
    let origin: Origin
    let action: Action
    let build: Int

    static func origin(of app: URL, downloads: URL) -> Origin? {
        let path = app.standardizedFileURL.path
        if path.hasPrefix(downloads.standardizedFileURL.path + "/") { return .downloads }
        if path.contains("/AppTranslocation/") ||
            path.wholeMatch(of: #/\/Volumes\/Deskpond(?: [0-9]+)?\/Deskpond\.app/#) != nil { return .mounted }
        return nil
    }

    static func verifiedBuild(_ app: URL) throws -> Int {
        let info = app.appendingPathComponent("Contents/Info.plist")
        guard try app.resourceValues(forKeys:[.isSymbolicLinkKey]).isSymbolicLink != true,
              let metadata = try PropertyListSerialization.propertyList(from:Data(contentsOf:info),format:nil) as? [String:Any],
              let version = metadata["CFBundleShortVersionString"] as? String,
              let number = metadata["CFBundleVersion"] as? String, let build = Int(number)
        else { throw CocoaError(.fileReadCorruptFile) }
        try SignedUpdate.verifyApp(app,version:version,team:"S48RKAX9K8")
        return build
    }

    static func plan(source: URL, downloads: URL, folders: [URL]) throws -> Relocation? {
        guard let origin = origin(of:source, downloads:downloads) else { return nil }
        let fm = FileManager.default
        let build = try verifiedBuild(source)
        let candidates = folders.map { $0.appendingPathComponent("Deskpond.app", isDirectory:true) }
        let existing = try candidates.filter { fm.fileExists(atPath:$0.path) }.map {
            (url:$0, build:try verifiedBuild($0))
        }
        if let installed = existing.max(by: { $0.build < $1.build }) {
            return Relocation(source:source,destination:installed.url,origin:origin,
                              action:installed.build < build ? .update : .open,build:build)
        }
        guard let target = candidates.first(where: { fm.isWritableFile(atPath:$0.deletingLastPathComponent().path) }) ?? candidates.last
        else { throw CocoaError(.fileWriteNoPermission) }
        return Relocation(source:source,destination:target,origin:origin,action:origin == .downloads ? .move : .install,build:build)
    }

    @MainActor func perform(retire: (URL) throws -> Void, launch: (URL) async throws -> Void) async throws {
        let fm = FileManager.default
        if action == .open {
            guard try Self.verifiedBuild(destination) >= build else { throw CocoaError(.fileReadCorruptFile) }
            try await launch(destination)
            return
        }
        let folder = destination.deletingLastPathComponent()
        try fm.createDirectory(at:folder,withIntermediateDirectories:true)
        let stage = try fm.url(for:.itemReplacementDirectory,in:.userDomainMask,appropriateFor:folder,create:true)
        defer { try? fm.removeItem(at:stage) }
        let copy = stage.appendingPathComponent("Deskpond.app")
        try fm.copyItem(at:source,to:copy)
        guard try Self.verifiedBuild(copy) == build else { throw CocoaError(.fileReadCorruptFile) }
        let backup = ".Deskpond-\(UUID().uuidString).backup"
        let old = folder.appendingPathComponent(backup)
        if action == .update {
            guard try Self.verifiedBuild(destination) < build else { throw CocoaError(.fileWriteFileExists) }
            _ = try fm.replaceItemAt(destination,withItemAt:copy,backupItemName:backup,options:[.usingNewMetadataOnly,.withoutDeletingBackupItem])
        } else {
            try fm.moveItem(at:copy,to:destination)
        }
        do {
            try await launch(destination)
        } catch {
            if action == .update {
                _ = try fm.replaceItemAt(destination,withItemAt:old)
            } else if (try? Self.verifiedBuild(destination)) == build {
                try fm.moveItem(at:destination,to:copy)
            }
            throw error
        }
        if action == .update { try? fm.removeItem(at:old) }
        if origin == .downloads, (try? Self.verifiedBuild(source)) == build {
            try? retire(source)
        }
    }

    @MainActor static func offer() async -> Bool {
        let source = Bundle.main.bundleURL
        let fm = FileManager.default
        guard !CommandLine.arguments.contains("--deskpond-relocated"),
              let downloads = fm.urls(for:.downloadsDirectory,in:.userDomainMask).first,
              origin(of:source,downloads:downloads) != nil else { return false }
        let folders = [URL(fileURLWithPath:"/Applications"),fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications")]
        do {
            guard let move = try plan(source:source,downloads:downloads,folders:folders) else { return false }
            let alert = NSAlert()
            let label: String
            switch move.action {
            case .move: label = "Move to Applications"
            case .install: label = "Install in Applications"
            case .update: label = "Update in Applications"
            case .open: label = "Open Installed Copy"
            }
            alert.messageText = move.action == .open ? "Deskpond is already installed" :
                move.action == .update ? "Replace the older Deskpond in Applications?" : "Keep Deskpond in Applications?"
            alert.informativeText = "Deskpond will reopen from \(move.destination.deletingLastPathComponent().path) so it can update in place. Your catches and settings stay on this Mac."
            alert.addButton(withTitle:label)
            alert.addButton(withTitle:"Not Now").keyEquivalent = "\u{1b}"
            NSApp.activate(ignoringOtherApps:true)
            guard alert.runModal() == .alertFirstButtonReturn else { return false }
            if let running = NSRunningApplication.runningApplications(withBundleIdentifier:"app.deskpond.game").first(where: {
                $0.processIdentifier != ProcessInfo.processInfo.processIdentifier &&
                $0.bundleURL?.standardizedFileURL.path == move.destination.standardizedFileURL.path
            }) {
                if move.action == .open { return running.activate(options:[]) }
                throw CocoaError(.fileWriteFileExists)
            }
            try await move.perform(retire:{ try fm.trashItem(at:$0,resultingItemURL:nil) }) { url in
                let config = NSWorkspace.OpenConfiguration()
                config.createsNewApplicationInstance = true
                config.arguments = ["--deskpond-relocated"]
                _ = try await NSWorkspace.shared.openApplication(at:url,configuration:config)
            }
            return true
        } catch {
            let alert = NSAlert()
            alert.messageText = "Deskpond couldn’t move to Applications"
            alert.informativeText = "Your original copy is still here. Check for another Deskpond in Applications or try a folder you can write to."
            alert.addButton(withTitle:"Keep Playing")
            alert.runModal()
            return false
        }
    }
}
#endif
