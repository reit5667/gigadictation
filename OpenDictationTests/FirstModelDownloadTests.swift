import Foundation
import Testing
@testable import OpenDictation

@MainActor
struct FirstModelDownloadTests {
    private let gigaAM = FakeSpeechEngine()
    private let defaults: UserDefaults

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "FirstModelDownloadTests.\(UUID().uuidString)"))
    }

    /// Models are installed independently.
    private func makeStore(modelInstalled: Bool = false) -> SpeechModelStore {
        SpeechModelStore(
            engines: [.gigaAMV3: modelInstalled ? FakeSpeechEngine(downloaded: true) : gigaAM],
            selected: .gigaAMV3,
            save: { _ in },
            prepared: .scratch())
    }

    private func start(
        _ store: SpeechModelStore, agreed: Bool = true,
        freeBytes: Int64 = FirstModelDownload.neededBytes, onWiFi: Bool = true
    ) async {
        await FirstModelDownload.startIfSensible(
            store: store, defaults: defaults,
            hasAgreed: { agreed }, freeBytes: { freeBytes }, isOnCheapNetwork: { onWiFi })
    }

    private func waitUntilReady(_ store: SpeechModelStore) async {
        for _ in 0..<400 where store.status(of: .gigaAMV3) != .ready {
            try? await Task.sleep(for: .milliseconds(5))
        }
    }

    @Test func aNewPhoneOnWiFiGetsTheModelByItselfAndUsesIt() async {
        let store = makeStore()
        await start(store)
        await waitUntilReady(store)
        #expect(store.status(of: .gigaAMV3) == .ready)
        #expect(store.selected == .gigaAMV3)
        #expect(store.canListen)
    }

    @Test func nothingStartsBeforeTheWelcomePagesAreAgreedTo() async {
        let store = makeStore()
        await start(store, agreed: false)
        #expect(store.status(of: .gigaAMV3) == .notSetUp)
    }

    @Test func nothingStartsOnMobileData() async {
        let store = makeStore()
        await start(store, onWiFi: false)
        #expect(store.status(of: .gigaAMV3) == .notSetUp)
        // Later, on Wi-Fi, it does.
        await start(store)
        await waitUntilReady(store)
        #expect(store.status(of: .gigaAMV3) == .ready)
    }

    @Test func nothingStartsWithoutRoomOnThePhone() async {
        let store = makeStore()
        await start(store, freeBytes: FirstModelDownload.neededBytes - 1)
        #expect(store.status(of: .gigaAMV3) == .notSetUp)
    }

    @Test func aPhoneWithTheModelIsLeftAlone() async {
        let store = makeStore(modelInstalled: true)
        await start(store)
        #expect(store.status(of: .gigaAMV3) == .ready)
        #expect(!defaults.bool(forKey: FirstModelDownload.startedKey))
    }

    @Test func aCancelledDownloadDoesNotStartAgainByItself() async {
        let store = makeStore()
        gigaAM.plan(steps: [0.25], waitsForRelease: true)
        await start(store)
        #expect(store.status(of: .gigaAMV3) != .notSetUp)

        store.cancelDownload(.gigaAMV3)
        gigaAM.release()
        for _ in 0..<400 where store.status(of: .gigaAMV3) != .notSetUp {
            try? await Task.sleep(for: .milliseconds(5))
        }
        #expect(store.status(of: .gigaAMV3) == .notSetUp)

        await start(store)
        #expect(store.status(of: .gigaAMV3) == .notSetUp)
    }

    // MARK: - Carrying on after iOS stopped it

    private static let stopped = SpeechModelStore.Status.failed("The network connection was lost.")

    /// iOS stops a download soon after the app leaves the screen. It keeps its files.
    private func stopHalfway(_ store: SpeechModelStore) async {
        gigaAM.plan(steps: [0.3], failure: .failed("The network connection was lost."))
        await store.download(.gigaAMV3)?.value
        gigaAM.plan(steps: [1])
    }

    private func resume(_ store: SpeechModelStore, onWiFi: Bool) async {
        await FirstModelDownload.resumeIfInterrupted(store: store, isOnCheapNetwork: { onWiFi })
    }

    @Test func aStoppedDownloadCarriesOnByItselfOnWiFi() async {
        let store = makeStore()
        await stopHalfway(store)
        #expect(store.status(of: .gigaAMV3) == Self.stopped)

        await resume(store, onWiFi: true)
        await waitUntilReady(store)

        #expect(store.status(of: .gigaAMV3) == .ready)
        #expect(store.selected == .gigaAMV3)
    }

    /// What is left can still be hundreds of MB. On mobile data the "Try again" button stays.
    @Test func aStoppedDownloadDoesNotCarryOnOverMobileData() async {
        let store = makeStore()
        await stopHalfway(store)

        await resume(store, onWiFi: false)
        #expect(store.status(of: .gigaAMV3) == Self.stopped)

        // Later, on Wi-Fi, it does.
        await resume(store, onWiFi: true)
        await waitUntilReady(store)
        #expect(store.status(of: .gigaAMV3) == .ready)
    }

    @Test func itStartsByItselfOnlyOnWiFiWithRoomToSpare() {
        let room = FirstModelDownload.neededBytes
        #expect(FirstModelDownload.shouldStart(freeBytes: room, isOnCheapNetwork: true))
        #expect(!FirstModelDownload.shouldStart(freeBytes: room, isOnCheapNetwork: false))
        #expect(!FirstModelDownload.shouldStart(freeBytes: room - 1, isOnCheapNetwork: true))
    }

    /// The download starts without a question, so the welcome pages have to name its size first.
    @Test func theWelcomePagesNameTheSizeOfTheDownload() throws {
        let size = try #require(SpeechModel.gigaAMV3.sizeLabel)
        let captions = OnboardingPage.consent.tiles.compactMap(\.caption).map { String(localized: $0) }
        #expect(captions.contains { $0.contains(size) })
    }

    @Test func itAsksForMoreRoomThanTheFilesTake() {
        // 494 MB of files; the phone also keeps a prepared copy of the model.
        #expect(FirstModelDownload.neededBytes > 2 * 494_000_000)
    }
}
