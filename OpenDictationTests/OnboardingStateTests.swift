import Foundation
import Testing
@testable import OpenDictation

struct OnboardingStateTests {
    /// A private store per test, so the app's own first-launch state is never touched.
    private func makeState() -> OnboardingState {
        OnboardingState(defaults: UserDefaults(suiteName: "onboarding-\(UUID().uuidString)")!)
    }

    @Test func aFreshInstallNeedsOnboardingAndHasNotAgreed() {
        let state = makeState()
        #expect(state.needsOnboarding)
        #expect(!state.hasCompletedOnboarding)
        #expect(state.completionDate == nil)
    }

    @Test func agreeingStoresTheDateAndEndsOnboarding() {
        let state = makeState()
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        state.finishOnboarding(on: date)

        #expect(state.hasCompletedOnboarding)
        #expect(!state.needsOnboarding)
        #expect(state.completionDate == date)
    }

    @Test func theAgreementIsStillThereOnTheNextLaunch() {
        let state = makeState()
        state.finishOnboarding()

        let nextLaunch = OnboardingState(defaults: state.defaults)
        #expect(nextLaunch.hasCompletedOnboarding)
    }

    @Test func resetBringsOnboardingBack() {
        let state = makeState()
        state.finishOnboarding()
        state.reset()

        #expect(state.needsOnboarding)
        #expect(state.completionDate == nil)
    }

    @Test func thePrivacyPageIsLastAndNamesBothLanguages() {
        #expect(OnboardingPage.all.last?.id == OnboardingPage.consent.id)
        let words = OnboardingPage.consent.tiles.compactMap(\.caption).map { String(localized: $0) }.joined(separator: " ")
        #expect(words.contains("Russian"))
        #expect(words.contains("English"))
    }
}
