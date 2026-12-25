import Foundation
import Testing
@testable import DiveCore

/// A screen that changes at fixed times after an action, and a clock that only moves when something waits.
private final class FakeScreen {
    var clock = 0.0, reads = 0
    let scan: Double, changes: [Double]
    init(scan: Double, changes: [Double]) { self.scan = scan; self.changes = changes }
    /// 0 is the screen before the action.
    func look() -> Int { reads += 1; let seen = changes.filter { $0 <= clock }.count; clock += scan; return seen }

    struct Run { let end: Int, settled: Double, early: Int?, asked: Double, reads: Int }
    func run(early: Bool) async throws -> Run {
        var first: Int?, at = 0.0
        let end = try await Settle.wait(readMS: scan, look: { self.look() }, same: { $0 == $1 }, changed: { $0 != 0 },
                                        sleep: { self.clock += Double($0) }, now: { self.clock }, early: early ? { first = $0; at = self.clock } : nil)
        return Run(end: end, settled: clock, early: first, asked: at, reads: reads)
    }
}

@Test func settleWithoutAnEarlyTurnWaitsAsBefore() async throws {
    // 100 ms, a read, 70 ms, a read.
    let quick = try await FakeScreen(scan: 40, changes: [10]).run(early: false)
    #expect(quick.settled == 250 && quick.reads == 2 && quick.end == 1)
    // A screen that never stops changing still ends after nine reads.
    let busy = try await FakeScreen(scan: 40, changes: Array(stride(from: 0.0, to: 5000, by: 30))).run(early: false)
    #expect(busy.reads == 9)
}

@Test func theFirstReadOfAChangedScreenGoesOutEarly() async throws {
    let r = try await FakeScreen(scan: 40, changes: [10]).run(early: true)
    #expect(r.early == 1 && r.asked == 80)
    // The check is as long as before, so an early turn never makes a screen count as still sooner.
    #expect(r.settled == 250 && r.end == 1)
}

@Test func aScreenThatHasNotChangedYetWaitsForTheNormalRead() async throws {
    let late = try await FakeScreen(scan: 40, changes: [90]).run(early: true)
    #expect(late.early == 1 && late.asked == 140 && late.settled == 250)
    // Nothing changed: no early turn, so nothing is wasted.
    let still = try await FakeScreen(scan: 40, changes: []).run(early: true)
    #expect(still.early == nil && still.settled == 250 && still.end == 0)
    // A slow window goes out on the first read that shows it.
    let slow = try await FakeScreen(scan: 40, changes: [200]).run(early: true)
    #expect(slow.early == 1 && slow.asked == 250 && slow.settled == 360)
}

@Test func aPageThatGoesOnLoadingGivesAnotherResult() async throws {
    let r = try await FakeScreen(scan: 40, changes: [10, 170]).run(early: true)
    #expect(r.early == 1 && r.end == 2)
}

@Test func slowReadsAreNotDoneTwice() async throws {
    let old = try await FakeScreen(scan: 150, changes: [10]).run(early: false), new = try await FakeScreen(scan: 150, changes: [10]).run(early: true)
    #expect(new.reads == old.reads && new.settled == old.settled && new.asked == 250)
}

@Test func theEarlyTurnGoesOutOnce() async throws {
    var sent = 0, n = 0
    _ = try await Settle.wait(readMS: 1, look: { n += 1; return min(n, 5) }, same: { $0 == $1 }, changed: { _ in true }, sleep: { _ in }, now: { 0 }, early: { _ in sent += 1 })
    #expect(sent == 1)
}

@Test func droppedTurnsAreLimited() {
    var t = NextTurn(allowed: 2)
    #expect(t.ready)
    t.took(); #expect(t.ready)
    t.drop(); #expect(!t.ready)
    t.round(); #expect(t.ready)
    t.drop(); t.round()
    #expect(!t.ready && t.used == 1 && t.dropped == 2)
    #expect(!NextTurn(allowed: ModelChoice(.local).earlyTurns).ready)
    #expect(ModelChoice(.api).earlyTurns == 0 && ModelChoice(.claude).earlyTurns == 0 && ModelChoice(.claude).earlyPlans == 0)
}

/// Prints how long a follow-up round waits, before and after. Simulated screens with the reading time measured on a real Mac.
@Test func followUpRoundsStartSooner() async throws {
    let model = 1175.0
    for (name, scan, changes) in [("menu opens at 20 ms", 39.0, [20.0]), ("window opens at 90 ms", 39, [90]), ("page in two parts, 20 and 150 ms", 39, [20, 150]), ("slow list, 152 ms a read", 152, [20])] {
        let old = try await FakeScreen(scan: scan, changes: changes).run(early: false), new = try await FakeScreen(scan: scan, changes: changes).run(early: true)
        let before = old.settled + model, after = new.early == new.end ? max(new.settled, new.asked + model) : new.settled + model
        print("\(name): first step of the next round \(Int(before)) ms before, \(Int(after)) ms after")
        #expect(after <= before)
    }
}

// MARK: opening the connection

private final class FakeDoor: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var seen: [URLRequest] = []
    static let lock = NSLock()
    override class func canInit(with _: URLRequest) -> Bool { true }
    override class func canonicalRequest(for r: URLRequest) -> URLRequest { r }
    override func startLoading() {
        Self.lock.withLock { Self.seen.append(request) }
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: 404, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
    static func hosts(_ host: String) -> [URLRequest] { lock.withLock { seen.filter { $0.url?.host == host } } }
    static var config: URLSessionConfiguration { let c = URLSessionConfiguration.ephemeral; c.protocolClasses = [FakeDoor.self]; return c }
}

@Test func talkingOpensTheConnectionOnceAndCarriesNothing() async throws {
    let paid = ServerSession(URL(string: "https://door-paid.test/api/v1")!, model: "m", key: "sk-secret", local: false, configuration: FakeDoor.config)
    for _ in 0..<5 { paid.wake() }
    for _ in 0..<100 where FakeDoor.hosts("door-paid.test").isEmpty { try await Task.sleep(nanoseconds: 10_000_000) }
    try await Task.sleep(nanoseconds: 100_000_000)
    let sent = FakeDoor.hosts("door-paid.test")
    #expect(sent.count == 1)
    let r = try #require(sent.first)
    #expect(r.httpMethod == "HEAD" && r.url?.absoluteString == "https://door-paid.test/" && r.httpBody == nil)
    #expect(r.allHTTPHeaderFields?.values.contains { $0.contains("sk-secret") } != true)
}

@Test func localServersAreNeverPinged() async throws {
    let local = ServerSession(URL(string: "http://door-local.test:11434/v1")!, model: "m", key: nil, local: true, configuration: FakeDoor.config)
    let plain = ServerSession(URL(string: "http://door-plain.test/v1")!, model: "m", key: nil, local: false, configuration: FakeDoor.config)
    local.wake(); plain.wake()
    try await Task.sleep(nanoseconds: 200_000_000)
    #expect(FakeDoor.hosts("door-local.test").isEmpty && FakeDoor.hosts("door-plain.test").isEmpty)
}

/// Real servers, no key and no cost: each answers "no key". `DIVE_NET=1 swift test --filter realConnection`
@Test(.enabled(if: ProcessInfo.processInfo.environment["DIVE_NET"] != nil), arguments: ["https://openrouter.ai/api/v1", "https://api.openai.com/v1"])
func realConnection(_ address: String) async throws {
    func ask(wake: Bool) async -> Double {
        let s = ServerSession(URL(string: address)!, model: "none", key: nil, local: false)
        if wake { s.wake(); try? await Task.sleep(nanoseconds: 1_500_000_000) }
        let began = ContinuousClock.now
        do { for try await _ in s.lines(for: "hi", picture: nil) {} } catch {}
        return began.duration(to: .now) / .milliseconds(1)
    }
    var cold: [Double] = [], ready: [Double] = []
    for _ in 0..<5 { cold.append(await ask(wake: false)); ready.append(await ask(wake: true)) }
    print("\(address): \(Int(cold.sorted()[2])) ms with a new connection, \(Int(ready.sorted()[2])) ms after wake()")
    #expect(ready.sorted()[2] < cold.sorted()[2])
}

/// Uses the real Claude plan, about 20 short turns: DIVE_LIVE_NEXT=1 swift test --filter liveNextTurn
@Test(.enabled(if: ProcessInfo.processInfo.environment["DIVE_LIVE_NEXT"] != nil)) func liveNextTurn() async throws {
    let main = ClaudeSession(model: ClaudeSession.quickModel, quick: true, folder: FileManager.default.temporaryDirectory, apps: ["Notes"])
    let other = ClaudeSession(model: ClaudeSession.quickModel, quick: true, folder: FileManager.default.temporaryDirectory, apps: ["Notes"])
    defer { main.stop(); other.stop() }
    func turn(_ label: String) -> String {
        Prompt.turn(app: "Canvas", targets: [Target(role: "window button", label: "close"), Target(role: "button", label: label)], request: "click \(label)", history: [])
    }
    func first(_ s: AsyncThrowingStream<String, Error>, since t: ContinuousClock.Instant) async throws -> (Double, String) {
        var ms = 0.0, line = ""
        for try await l in s where line.isEmpty { ms = t.duration(to: .now) / .milliseconds(1); line = l }
        return (ms, line)
    }
    for s in [main, other] { _ = try await first(s.lines(for: turn("Start")), since: .now) }
    var plain: [Double] = [], early: [Double] = [], dropped: [Double] = []
    for i in 0..<5 {
        // The settled screen comes 170 ms after the first good read.
        var t = ContinuousClock.now
        try await Task.sleep(nanoseconds: 170_000_000)
        var got = try await first(main.lines(for: turn("Save \(i)")), since: t)
        plain.append(got.0); #expect(got.1.hasPrefix("click 2"))
        t = .now
        let begun = main.lines(for: turn("Open \(i)"))
        try await Task.sleep(nanoseconds: 170_000_000)
        got = try await first(begun, since: t)
        early.append(got.0); #expect(got.1.hasPrefix("click 2"))
        // The screen changed: the early answer is dropped and the other session takes the real turn.
        t = .now
        var wrong: AsyncThrowingStream<String, Error>? = main.lines(for: turn("Old \(i)"))
        try await Task.sleep(nanoseconds: 170_000_000)
        _ = wrong; wrong = nil
        got = try await first(other.lines(for: turn("New \(i)")), since: t)
        dropped.append(got.0); #expect(got.1.hasPrefix("click 2"))
    }
    // A dropped turn that still waits in line is never sent.
    let sent = main.turns, running = main.lines(for: turn("One"))
    var queued: AsyncThrowingStream<String, Error>? = main.lines(for: turn("Two"))
    _ = queued; queued = nil
    let last = main.lines(for: turn("Three"))
    let one = try await first(running, since: .now).1, three = try await first(last, since: .now).1
    #expect(one.hasPrefix("click 2") && three.hasPrefix("click 2"))
    #expect(main.turns == sent + 2)
    func mid(_ a: [Double]) -> Int { Int(a.sorted()[a.count / 2]) }
    print("LIVE first step after the first good read, median of 5: plain \(mid(plain)) ms, early \(mid(early)) ms, dropped \(mid(dropped)) ms | \(plain.map(Int.init)) \(early.map(Int.init)) \(dropped.map(Int.init))")
}
