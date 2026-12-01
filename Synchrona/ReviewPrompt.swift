import Foundation

/// Decides when to ask for an App Store rating.
///
/// The app never asked, so ratings were left to people who went looking for
/// the store page. The rules are ai-Memo's, deliberately conservative: only
/// after the app has been used for what it is for a few times, not in the
/// first days after it is first seen, and once per version.
///
/// "Used" here is a scrub that ends with Now: the player looked something up
/// and came back. That is also the one moment nothing is in motion, so the
/// system's sheet interrupts nothing.
enum ReviewPrompt {
    private static let countKey = "reviewPromptReturnsToNow"
    private static let lastVersionKey = "reviewPromptLastVersion"
    private static let firstSeenKey = "reviewPromptFirstSeen"

    /// Returns to Now before the first ask.
    static let usesBeforeAsking = 5
    /// Days since this code first ran. For someone updating from 1.3 that is
    /// the day of the update: there is no install date to read.
    static let minimumDays = 3

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
    }

    /// Screenshot and UI-test runs never ask: a Debug build shows the sheet
    /// every time it is requested.
    static let isSuppressed = ProcessInfo.processInfo.arguments.contains { $0.hasPrefix("-uitest") }

    /// Call at launch, so the clock starts before any counting.
    static func registerLaunch(now: Date = .now, defaults: UserDefaults = .synchrona) {
        if defaults.object(forKey: firstSeenKey) == nil {
            defaults.set(now, forKey: firstSeenKey)
        }
    }

    /// Records one return to Now and reports whether to ask.
    static func recordUse(now: Date = .now, version: String = currentVersion,
                          defaults: UserDefaults = .synchrona) -> Bool {
        defaults.set(defaults.integer(forKey: countKey) + 1, forKey: countKey)
        return shouldAsk(now: now, version: version, defaults: defaults)
    }

    static func shouldAsk(now: Date = .now, version: String = currentVersion,
                          defaults: UserDefaults = .synchrona) -> Bool {
        guard defaults.integer(forKey: countKey) >= usesBeforeAsking else { return false }
        // Apple throttles anyway; asking someone who already declined on
        // this version is only noise.
        guard defaults.string(forKey: lastVersionKey) != version else { return false }
        guard let firstSeen = defaults.object(forKey: firstSeenKey) as? Date else { return false }
        return now.timeIntervalSince(firstSeen) >= Double(minimumDays) * 86_400
    }

    static func markAsked(version: String = currentVersion, defaults: UserDefaults = .synchrona) {
        defaults.set(version, forKey: lastVersionKey)
    }
}
