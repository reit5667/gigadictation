import Foundation

/// What the first-launch screens leave behind: when the user finished the first-launch screens.
/// It has its own key in UserDefaults, apart from `AppSettings`.
///
/// `UserDefaults` can be used from any thread but is not marked `Sendable`, hence `@unchecked`.
struct OnboardingState: @unchecked Sendable {
    /// The app's own state. A DEBUG launch with `-resetOnboarding` forgets the agreement first,
    /// so the screens show again for screenshots.
    static let standard: OnboardingState = {
        let state = OnboardingState(defaults: .standard)
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-resetOnboarding") { state.reset() }
        #endif
        return state
    }()

    /// The dictation entry points check that the first-launch screens are complete.
    static var hasCompletedOnboarding: Bool { standard.hasCompletedOnboarding }

    private static let completionKey = "onboarding.completionDate"
    private static let legacyKey = "onboarding.cloudConsentDate"

    let defaults: UserDefaults

    var completionDate: Date? {
        (defaults.object(forKey: Self.completionKey) ?? defaults.object(forKey: Self.legacyKey)) as? Date
    }

    var hasCompletedOnboarding: Bool { completionDate != nil }

    /// The screens show until the user has agreed: that tap is also what ends them.
    var needsOnboarding: Bool { !hasCompletedOnboarding }

    func finishOnboarding(on date: Date = Date()) {
        defaults.set(date, forKey: Self.completionKey)
    }

    func reset() {
        defaults.removeObject(forKey: Self.completionKey)
        defaults.removeObject(forKey: Self.legacyKey)
    }
}
