import AppKit
import WebKit

struct DailyCatch: Codable, Equatable {
    let id: UUID
    let day: String
    let sprite: Int
    let mm: Int
    var mg: Int?

    init(_ fish: Catch, date: Date) {
        id = UUID()
        day = String(ISO8601DateFormatter().string(from: date).prefix(10))
        sprite = fish.species.sprite
        mm = fish.mm
    }
}

struct DailyProfile: Codable {
    var key = (UUID().uuidString + UUID().uuidString).replacingOccurrences(of:"-",with:"").lowercased()
    var waiting = [DailyCatch]()
    var leaving = false
    var weights: Bool?

    mutating func accept(_ batch: [DailyCatch]) {
        if waiting.starts(with:batch) { waiting.removeFirst(batch.count) }
    }
}

final class DailyClient: NSObject, URLSessionTaskDelegate {
    private lazy var session = URLSession(configuration:.ephemeral, delegate:self, delegateQueue:nil)
    weak var app: Deskpond?
    weak var web: WKWebView?
    private var busy = false
    private var scope = "global"
    private var day = ""
    private var metric = "points", species = ""
    private var joining = DailyProfile()
    private var last = [String:Any]()
    private var timer: Timer?

    func start(_ owner: Deskpond) {
        app = owner
        timer = Timer.scheduledTimer(withTimeInterval:45,repeats:true) { [weak self] _ in self?.flush() }
        flush()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }

    private func show(_ error:String = "") {
        let profile = app?.board.save.daily
        var data = last
        data["waiting"] = profile?.waiting.count ?? 0
        data["joined"] = profile != nil
        data["leaving"] = profile?.leaving == true
        data["weights"] = profile?.weights == true
        data["busy"] = busy
        data["error"] = error
        if let bytes = try? JSONSerialization.data(withJSONObject:data) {
            web?.evaluateJavaScript("window.receive?.(\(String(decoding:bytes,as:UTF8.self)))")
        }
    }

    func flush() {
        guard let profile = app?.board.save.daily else { return }
        if profile.leaving { send("leave") }
        else if !profile.waiting.isEmpty { send("sync") }
        else if web != nil { send("refresh") }
    }

    func handle(_ data:[String:String]) {
        guard let op = data["op"], ["refresh","join","leave","add","remove","equip","decline","weights","share","unshare","visit"].contains(op) else { return }
        if busy { show(); return }
        scope = data["scope"] ?? "global"
        day = data["day"] ?? ""
        metric = data["metric"] ?? "points"
        species = data["species"] ?? ""
        if op == "join" { joining.weights = true }
        if op == "weights" {
            app?.board.save.daily?.weights = true
            app?.board.save.persist()
            show()
            return
        }
        if op == "leave" {
            app?.board.save.daily?.leaving = true
            app?.board.save.persist()
        }
        if op == "refresh" { if app?.board.save.daily == nil { show() } else { flush() } }
        else { send(op, data["value"] ?? "") }
    }

    private func send(_ op:String, _ value:String = "") {
        guard !busy, let app, (app.board.save.daily == nil) == (op == "join") else { return }
        let profile = app.board.save.daily ?? joining
        let batch = op == "sync" ? Array(profile.waiting.prefix(100)) : []
        var packet:[String:Any] = ["op":op,"value":value,"key":profile.key,"scope":scope]
        if op == "share" {
            guard let data = try? app.boardSnapshot().displayData(),
                  let card = try? JSONSerialization.jsonObject(with:data) else { show("tank"); return }
            packet["tank"] = card
        }
        packet["metric"] = metric
        if !species.isEmpty { packet["species"] = species }
        if !day.isEmpty { packet["day"] = day }
        packet["batch"] = try! JSONSerialization.jsonObject(with: JSONEncoder().encode(batch))
        var request = URLRequest(url:URL(string:"https://deskpond.app/api/daily")!, timeoutInterval:12)
        request.httpMethod = "POST"
        request.setValue("application/json",forHTTPHeaderField:"Content-Type")
        request.httpBody = try! JSONSerialization.data(withJSONObject:packet)
        busy = true
        show()
        session.dataTask(with:request) { [weak origin = web] bytes,res,_ in
            DispatchQueue.main.async {
                self.busy = false
                guard (res as? HTTPURLResponse)?.statusCode == 200, let bytes,
                      var result = try? JSONSerialization.jsonObject(with:bytes) as? [String:Any] else {
                    self.show("offline"); return
                }
                if let error = result["error"] as? String { self.show(error); return }
                if op == "sync" {
                    guard result["accepted"] as? Int == batch.count else { self.show("offline"); return }
                    app.board.save.daily?.accept(batch)
                    app.board.save.persist()
                    self.show()
                    self.flush()
                    return
                }
                var guest: TankPostcard?
                if op == "visit" {
                    guard let card = result.removeValue(forKey:"tank") as? [String:Any],
                          let data = try? JSONSerialization.data(withJSONObject:card), data.count <= 4096,
                          let parsed = try? JSONDecoder().decode(TankPostcard.self,from:data),
                          parsed.week == 0, parsed.expedition.isEmpty, parsed.valid else { self.show("tank"); return }
                    guest = parsed
                }
                if op == "leave" {
                    guard result["left"] as? Bool == true else { self.show("offline"); return }
                    app.board.save.daily = nil
                    self.joining = DailyProfile()
                    self.last = [:]
                } else {
                    guard result["alias"] is String else { self.show("offline"); return }
                    if op == "join" { app.board.save.daily = profile }
                    self.last = result
                }
                if op == "join" || op == "leave" { app.board.save.persist() }
                self.show()
                if let guest, let origin, self.web === origin, origin.window?.isVisible == true {
                    app.presentTank(guest,own:app.boardSnapshot(),friend:value)
                }
            }
        }.resume()
    }
}
