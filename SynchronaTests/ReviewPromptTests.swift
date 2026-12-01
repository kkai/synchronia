import Foundation
import Testing
@testable import Synchrona

@Suite("Review prompt")
struct ReviewPromptTests {
    private let defaults: UserDefaults
    private let day: TimeInterval = 86_400
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    init() {
        let suite = "SynchronaTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
    }

    private func use(_ times: Int, at date: Date, version: String = "1.4") -> Bool {
        var asked = false
        for _ in 0..<times { asked = ReviewPrompt.recordUse(now: date, version: version, defaults: defaults) }
        return asked
    }

    @Test("not before enough uses")
    func needsUses() {
        ReviewPrompt.registerLaunch(now: start, defaults: defaults)
        #expect(!use(ReviewPrompt.usesBeforeAsking - 1, at: start + 10 * day))
        #expect(use(1, at: start + 10 * day))
    }

    @Test("not in the first days, however much it is used")
    func needsDays() {
        ReviewPrompt.registerLaunch(now: start, defaults: defaults)
        #expect(!use(20, at: start + 2 * day))
        #expect(use(1, at: start + 3 * day))
    }

    @Test("once per version, again on the next")
    func oncePerVersion() {
        ReviewPrompt.registerLaunch(now: start, defaults: defaults)
        #expect(use(5, at: start + 5 * day))
        ReviewPrompt.markAsked(version: "1.4", defaults: defaults)
        #expect(!use(5, at: start + 30 * day))
        #expect(use(1, at: start + 30 * day, version: "1.5"))
    }

    @Test("a later launch does not restart the clock")
    func firstSeenIsKept() {
        ReviewPrompt.registerLaunch(now: start, defaults: defaults)
        ReviewPrompt.registerLaunch(now: start + 4 * day, defaults: defaults)
        #expect(use(5, at: start + 4 * day))
    }

    @Test("never without a recorded first launch")
    func needsFirstSeen() {
        #expect(!use(10, at: start))
    }
}
