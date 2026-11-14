import Foundation

let origin = Date(timeIntervalSince1970: 1_800_000_000)
var passed = 0
func test(_ name: String, _ body: () -> Void) {
    body()
    passed += 1
    print("PASS: \(name)")
}
func scheduler(_ reading: Date? = origin, interval: TimeInterval? = 300) -> CGMHeartbeatScheduler {
    let result = CGMHeartbeatScheduler()
    result.update(required: true, lastReading: reading, interval: interval)
    return result
}
func at(_ seconds: Double) -> Date { origin.addingTimeInterval(seconds) }

test("observation preserves legacy event throttle, not a periodic timer") {
    let s = scheduler()
    assert(s.evaluate(at: origin, mode: .observe).shouldFire)
    assert(!s.evaluate(at: at(120), mode: .observe).shouldFire)
    let d = s.evaluate(at: at(121), mode: .observe)
    assert(d.shouldFire && d.wouldDefer && d.reason == "observe")
}
test("aligned first event bootstraps even with a future CGM target") {
    let d = scheduler().evaluate(at: origin, mode: .aligned)
    assert(d.shouldFire && d.reason == "bootstrap" && d.targetDate == at(320))
}
test("aligned existing event waits for target and then fires") {
    let s = scheduler()
    _ = s.evaluate(at: origin, mode: .aligned)
    assert(!s.evaluate(at: at(121), mode: .aligned).shouldFire)
    assert(!s.evaluate(at: at(319), mode: .aligned).shouldFire)
    let d = s.evaluate(at: at(320), mode: .aligned)
    assert(d.shouldFire && d.reason == "target-due")
}
test("late upload keeps retrying instead of moving the target forward") {
    let s = scheduler()
    _ = s.evaluate(at: origin, mode: .aligned)
    _ = s.evaluate(at: at(320), mode: .aligned)
    assert(!s.evaluate(at: at(440), mode: .aligned).shouldFire)
    assert(s.evaluate(at: at(441), mode: .aligned).shouldFire)
}
test("new reading shifts the target; repeated request does not reset throttle") {
    let s = scheduler()
    _ = s.evaluate(at: origin, mode: .aligned)
    s.update(required: true, lastReading: at(300), interval: 300)
    assert(!s.evaluate(at: at(320), mode: .aligned).shouldFire)
    s.update(required: true, lastReading: at(300), interval: 300)
    assert(!s.evaluate(at: at(619), mode: .aligned).shouldFire)
    assert(s.evaluate(at: at(620), mode: .aligned).shouldFire)
}
test("one-minute CGM cadence respects minimum notification interval") {
    let s = scheduler(interval: 60)
    _ = s.evaluate(at: origin, mode: .aligned)
    assert(!s.evaluate(at: at(80), mode: .aligned).shouldFire)
    assert(s.evaluate(at: at(121), mode: .aligned).shouldFire)
}
test("no reading falls back to legacy cadence") {
    let s = scheduler(nil)
    _ = s.evaluate(at: origin, mode: .aligned)
    let d = s.evaluate(at: at(121), mode: .aligned)
    assert(d.shouldFire && d.reason == "fallback" && d.targetDate == nil)
}
test("stale reading falls back without extending a wait") {
    let s = scheduler()
    _ = s.evaluate(at: origin, mode: .aligned)
    let d = s.evaluate(at: at(621), mode: .aligned)
    assert(d.shouldFire && d.reason == "fallback")
}
test("future timestamp falls back") {
    let s = scheduler(at(3600))
    _ = s.evaluate(at: origin, mode: .aligned)
    assert(s.evaluate(at: at(121), mode: .aligned).reason == "fallback")
}
test("invalid intervals never suppress notifications") {
    for interval in [0.0, -1, .nan, .infinity, .greatestFiniteMagnitude, 86400] {
        let s = scheduler(interval: interval)
        _ = s.evaluate(at: origin, mode: .aligned)
        let d = s.evaluate(at: at(121), mode: .aligned)
        assert(d.shouldFire && d.targetDate == nil)
    }
}
test("nil request disables and reenabling preserves the throttle") {
    let s = scheduler()
    _ = s.evaluate(at: origin, mode: .observe)
    s.update(required: false, lastReading: nil, interval: nil)
    assert(s.evaluate(at: at(121), mode: .aligned).reason == "disabled")
    s.update(required: true, lastReading: origin, interval: 300)
    assert(!s.evaluate(at: at(100), mode: .observe).shouldFire)
    assert(s.evaluate(at: at(121), mode: .observe).shouldFire)
}
test("explicit recovery retains legacy throttle but bypasses CGM target") {
    let s = scheduler()
    _ = s.evaluate(at: origin, mode: .aligned)
    assert(!s.evaluate(at: at(60), mode: .aligned, recovery: true).shouldFire)
    let d = s.evaluate(at: at(121), mode: .aligned, recovery: true)
    assert(d.shouldFire && d.reason == "recovery")
}
test("reconnection recovery survives throttling and is consumed once") {
    let s = scheduler()
    _ = s.evaluate(at: origin, mode: .aligned)
    s.noteConnectionRecovery()
    assert(!s.evaluate(at: at(60), mode: .aligned).shouldFire)
    assert(s.evaluate(at: at(121), mode: .aligned).reason == "recovery")
    assert(!s.evaluate(at: at(242), mode: .aligned).shouldFire)
}
test("switching from aligned to observation restores legacy opportunities") {
    let s = scheduler()
    _ = s.evaluate(at: origin, mode: .aligned)
    assert(!s.evaluate(at: at(121), mode: .aligned).shouldFire)
    assert(s.evaluate(at: at(121), mode: .observe).shouldFire)
}
test("backward clock correction does not suppress notifications indefinitely") {
    let s = scheduler()
    _ = s.evaluate(at: origin, mode: .observe)
    assert(s.evaluate(at: at(-300), mode: .observe).shouldFire)
    assert(!s.evaluate(at: at(-299), mode: .observe).shouldFire)
}
final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    func increment() { lock.lock(); value += 1; lock.unlock() }
    func read() -> Int { lock.lock(); defer { lock.unlock() }; return value }
}
test("concurrent events produce one notification") {
    let s = scheduler()
    let count = Counter()
    DispatchQueue.concurrentPerform(iterations: 1000) { _ in
        if s.evaluate(at: origin, mode: .observe).shouldFire { count.increment() }
    }
    assert(count.read() == 1)
}
test("background launch is blocked before protected data and manager readiness") {
    for state in [LoopAppLaunchState.initialize, .checkProtectedDataAvailable, .launchManagers] {
        assert(!state.canRunBackgroundWork(onboardingComplete: true))
    }
}
test("headless managers can refresh only after completed onboarding") {
    assert(LoopAppLaunchState.launchOnboarding.canRunBackgroundWork(onboardingComplete: true))
    assert(!LoopAppLaunchState.launchOnboarding.canRunBackgroundWork(onboardingComplete: false))
    assert(!LoopAppLaunchState.launchOnboarding.shouldLaunchOnboarding(hasWindow: false, alreadyLaunching: false))
}
test("UI attachment can resume once without repeating asynchronous onboarding") {
    assert(LoopAppLaunchState.launchOnboarding.shouldLaunchOnboarding(hasWindow: true, alreadyLaunching: false))
    assert(!LoopAppLaunchState.launchOnboarding.shouldLaunchOnboarding(hasWindow: true, alreadyLaunching: true))
    assert(!LoopAppLaunchState.launchComplete.shouldLaunchOnboarding(hasWindow: true, alreadyLaunching: false))
}
test("expiration wins over late or repeated completion") {
    let count = Counter()
    let completion = BackgroundRefreshCompletion { success in assert(!success); count.increment() }
    completion.finish(false)
    completion.finish(true)
    completion.finish(false)
    assert(count.read() == 1)
}
test("concurrent task completions run exactly once") {
    let count = Counter()
    let completion = BackgroundRefreshCompletion { _ in count.increment() }
    DispatchQueue.concurrentPerform(iterations: 1000) { i in completion.finish(i % 2 == 0) }
    assert(count.read() == 1)
}
print("\(passed)/\(passed) staged heartbeat and launch regression cases passed")
