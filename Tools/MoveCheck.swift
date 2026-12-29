import Foundation

@main
struct MoveCheck {
    @MainActor static func main() async throws {
        let fm = FileManager.default
        let root = URL(fileURLWithPath:"build/\(UUID().uuidString).noindex",isDirectory:true)
        let downloads = root.appendingPathComponent("Downloads")
        let source = downloads.appendingPathComponent("Deskpond.app")
        let applications = root.appendingPathComponent("Applications")
        let target = applications.appendingPathComponent("Deskpond.app")
        let fixture = URL(fileURLWithPath:CommandLine.arguments[1])
        try fm.createDirectory(at:downloads,withIntermediateDirectories:true)
        defer { try? fm.removeItem(at:root) }
        func plan() throws -> Relocation {
            guard let result = try Relocation.plan(source:source,downloads:downloads,folders:[applications]) else {
                throw CocoaError(.fileNoSuchFile)
            }
            return result
        }
        precondition(Relocation.origin(of:target,downloads:downloads) == nil)
        precondition(Relocation.origin(of:root.appendingPathComponent("Downloads-old/Deskpond.app"),downloads:downloads) == nil)
        precondition(Relocation.origin(of:URL(fileURLWithPath:"/Volumes/Deskpond/Deskpond.app"),downloads:downloads) == .mounted)
        precondition(Relocation.origin(of:URL(fileURLWithPath:"/private/tmp/AppTranslocation/ABC/d/Deskpond.app"),downloads:downloads) == .mounted)
        try fm.copyItem(at:fixture,to:source)
        let move = try plan()
        precondition(move.action == .move)
        var retired = false
        do {
            try await move.perform(retire:{ _ in retired = true }) { _ in throw CocoaError(.userCancelled) }
            fatalError("Expected a failed launch")
        } catch CocoaError.userCancelled {}
        precondition(!retired && fm.fileExists(atPath:source.path) && !fm.fileExists(atPath:target.path))
        var opened = false
        try await move.perform(retire:{ url in
            precondition(opened && url == source)
            try fm.moveItem(at:url,to:root.appendingPathComponent("Trash"))
        }) { url in
            let build = try Relocation.verifiedBuild(url)
            precondition(build == move.build && url.path == target.path)
            opened = true
        }
        precondition(opened && !fm.fileExists(atPath:source.path))
        try fm.copyItem(at:fixture,to:source)
        let same = try plan()
        precondition(same.action == .open)
        if CommandLine.arguments.count > 2 {
            let newer = URL(fileURLWithPath:CommandLine.arguments[2])
            try fm.removeItem(at:source)
            try fm.copyItem(at:newer,to:source)
            let update = try plan()
            precondition(update.action == .update)
            do {
                try await update.perform(retire:{ _ in fatalError() }) { _ in throw CocoaError(.userCancelled) }
                fatalError("Expected a failed update")
            } catch CocoaError.userCancelled {}
            let restored = try Relocation.verifiedBuild(target)
            precondition(restored == move.build)
            try await update.perform(retire:{ _ in }) { _ in }
            let installed = try Relocation.verifiedBuild(target)
            precondition(installed == update.build)
            try fm.removeItem(at:source)
            try fm.copyItem(at:fixture,to:source)
            let older = try plan()
            precondition(older.action == .open)
            let second = root.appendingPathComponent("Other Applications")
            try fm.createDirectory(at:second,withIntermediateDirectories:true)
            try fm.copyItem(at:fixture,to:second.appendingPathComponent("Deskpond.app"))
            for folders in [[second,applications],[applications,second]] {
                let newest = try Relocation.plan(source:source,downloads:downloads,folders:folders)
                precondition(newest?.action == .open && newest?.destination.path == target.path)
            }
            print("Verified replacement, rollback, downgrade protection and both installed folder orders")
        }
        try fm.removeItem(at:target)
        try fm.createSymbolicLink(at:target,withDestinationURL:source)
        do { _ = try plan(); fatalError("Accepted symlink") } catch {}
        try fm.removeItem(at:target)
        try Data("unrelated".utf8).write(to:target)
        do { _ = try plan(); fatalError("Accepted unrelated copy") } catch {}
        let preserved = try Data(contentsOf:target)
        precondition(preserved == Data("unrelated".utf8))
        print("Verified Downloads and mounted detection, launch failure, move order, duplicate, symlink and collision")
    }
}
