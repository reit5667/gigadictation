import Foundation
import Testing
@testable import OpenDictation

@MainActor
struct SpeechModelStoreTests {
    /// The remembered choice, standing in for UserDefaults.
    private final class World {
        var remembered: SpeechModel?
    }

    private let world = World()
    private let gigaAM = FakeSpeechEngine()
    private let parakeet = FakeSpeechEngine()
    private let whisper = FakeSpeechEngine()

    private func makeStore(selected: SpeechModel = .gigaAMV3) -> SpeechModelStore {
        SpeechModelStore(
            engines: [.gigaAMV3: gigaAM, .parakeetV3: parakeet, .whisperLargeTurbo: whisper],
            selected: selected,
            save: { [world] in world.remembered = $0 },
            prepared: .scratch(),
            isInFront: { true })
    }

    /// Progress hops threads before it shows, so a test has to give it a moment.
    private func wait(for store: SpeechModelStore, toShow status: SpeechModelStore.Status, of model: SpeechModel) async {
        for _ in 0..<400 where store.status(of: model) != status {
            try? await Task.sleep(for: .milliseconds(5))
        }
    }

    // MARK: - One recording in another model

    /// The shortcut that started the recording picks the language. The saved choice stays.
    @Test func aModelForOneRecordDoesNotChangeTheSavedChoice() {
        let store = SpeechModelStore(
            engines: [.gigaAMV3: FakeSpeechEngine(downloaded: true), .parakeetV3: FakeSpeechEngine(downloaded: true)],
            selected: .gigaAMV3,
            save: { [world] in world.remembered = $0 },
            prepared: .scratch(),
            isInFront: { true })

        store.oneRecordModel = .parakeetV3
        #expect(store.active == .parakeetV3)
        #expect(store.selected == .gigaAMV3)
        #expect(store.engine != nil)
        #expect(world.remembered == nil)

        store.oneRecordModel = nil
        #expect(store.active == .gigaAMV3)
    }

    @Test func aModelThatIsNotSetUpCannotListenEvenWhenTheSavedOneCan() {
        let store = SpeechModelStore(
            engines: [.gigaAMV3: FakeSpeechEngine(downloaded: true), .parakeetV3: FakeSpeechEngine(downloaded: false)],
            selected: .gigaAMV3,
            save: { _ in },
            prepared: .scratch(),
            isInFront: { true })

        store.oneRecordModel = .parakeetV3
        #expect(!store.canListen)
        #expect(store.engine == nil)
    }

    // MARK: - What is set up

    @Test func statusComesFromLocalFiles() {
        let store = SpeechModelStore(
            engines: [.parakeetV3: FakeSpeechEngine(downloaded: true)],
            selected: .openAI,
            save: { _ in },
            prepared: .scratch())

        #expect(store.status(of: .openAI) == .notSetUp)
        #expect(store.status(of: .parakeetV3) == .ready)
        #expect(store.status(of: .gigaAMV3) == .notSetUp)
        #expect(store.selected == .gigaAMV3)
        #expect(store.engine == nil)
    }

    @Test func legacyProviderMigratesUsingTheLanguageAndNeverCreatesACloudEngine() {
        #expect(SpeechModel.selection(saved: "openAI", languageCode: "ru") == .gigaAMV3)
        #expect(SpeechModel.selection(saved: "elevenLabs", languageCode: "en") == .parakeetV3)
        #expect(SpeechModel.selection(saved: "whisperLargeTurbo", languageCode: "en") == .whisperLargeTurbo)
        #expect(SpeechModel.dictationModels.map(\.isOnDevice) == [true, true, true])
    }

    // MARK: - Downloads

    @Test func downloadShowsProgressThenIsReady() async {
        try? await gigaAM.download { _ in }
        let store = makeStore()
        parakeet.plan(steps: [0.25, 0.5], waitsForRelease: true)

        let task = store.download(.parakeetV3)
        await wait(for: store, toShow: .downloading(progress: 0.5), of: .parakeetV3)
        #expect(store.status(of: .parakeetV3) == .downloading(progress: 0.5))

        parakeet.release()
        await task?.value
        #expect(store.status(of: .parakeetV3) == .ready)
        // Finishing a download never switches by itself.
        #expect(store.selected == .gigaAMV3)
        #expect(store.engine as? FakeSpeechEngine === gigaAM)
    }

    @Test func aFirstDownloadIsPutInUseWhenNothingElseCanListen() async {
        let store = makeStore()
        #expect(!store.canListen)

        await store.download(.whisperLargeTurbo)?.value
        #expect(store.selected == .whisperLargeTurbo)
        #expect(store.canListen)
        #expect(world.remembered == .whisperLargeTurbo)
    }

    @Test func progressNeverGoesBackwards() async {
        let store = makeStore()
        parakeet.plan(steps: [0.6, 0.2], waitsForRelease: true)

        let task = store.download(.parakeetV3)
        await wait(for: store, toShow: .downloading(progress: 0.6), of: .parakeetV3)
        try? await Task.sleep(for: .milliseconds(50))
        #expect(store.status(of: .parakeetV3) == .downloading(progress: 0.6))

        parakeet.release()
        await task?.value
    }

    @Test func failedDownloadShowsWhyAndCanBeTriedAgain() async {
        let store = makeStore()
        parakeet.plan(steps: [0.3], failure: .failed("The download did not finish."))

        await store.download(.parakeetV3)?.value
        #expect(store.status(of: .parakeetV3) == .failed("The download did not finish."))

        parakeet.plan(steps: [1])
        await store.download(.parakeetV3)?.value
        #expect(store.status(of: .parakeetV3) == .ready)
    }

    @Test func cancelledDownloadGoesBackToNotSetUp() async {
        let store = makeStore()
        parakeet.plan(steps: [0.4], waitsForRelease: true)

        let task = store.download(.parakeetV3)
        await wait(for: store, toShow: .downloading(progress: 0.4), of: .parakeetV3)
        store.cancelDownload(.parakeetV3)
        parakeet.release()
        await task?.value

        #expect(store.status(of: .parakeetV3) == .notSetUp)
        #expect(!parakeet.isDownloaded)
    }

    // MARK: - Which one is in use

    @Test func onlyAReadyModelCanBePicked() async {
        let store = makeStore()
        store.select(.parakeetV3)
        store.select(.elevenLabs)
        #expect(store.selected == .gigaAMV3)

        parakeet.plan(steps: [1])
        await store.download(.parakeetV3)?.value
        store.select(.parakeetV3)

        #expect(store.selected == .parakeetV3)
        #expect(world.remembered == .parakeetV3)
        #expect(store.engine as? FakeSpeechEngine === parakeet)
    }

    @Test func deletingTheModelInUseKeepsTheSelectedLanguage() async throws {
        try await parakeet.download { _ in }
        let store = makeStore(selected: .parakeetV3)
        store.delete(.parakeetV3)

        #expect(store.status(of: .parakeetV3) == .notSetUp)
        #expect(store.selected == .parakeetV3)
        #expect(world.remembered == nil)
        #expect(store.engine == nil)
        #expect(!store.canListen)
    }

    @Test func aPreparationFailureCanBeRetriedFromLocalFiles() async throws {
        try await gigaAM.download { _ in }
        gigaAM.planPreparing(failure: .failed("No space."))
        let store = makeStore()
        await store.prepareIfNeeded(.dictationStarted)?.value
        #expect(store.status(of: .gigaAMV3) == .failed("Could not prepare GigaAM v3. No space."))
        #expect(store.engine == nil)
        #expect(store.selected == .gigaAMV3)

        gigaAM.plan(steps: [], failure: .failed("Offline"))
        gigaAM.planPreparing()
        await store.download(.gigaAMV3)?.value
        #expect(store.status(of: .gigaAMV3) == .ready)
        #expect(store.engine as? FakeSpeechEngine === gigaAM)
        #expect(gigaAM.preparations == 2)
    }

    @Test func aRestoredModelWithoutFilesStaysSelected() {
        let store = makeStore(selected: .whisperLargeTurbo)
        #expect(store.selected == .whisperLargeTurbo)
        #expect(store.unavailableError == .notDownloaded)
        #expect(world.remembered == nil)
    }
}

/// The words Settings shows next to each status.
struct SpeechModelDisplayTests {
    @Test func statusReadsAsWords() {
        #expect(SpeechModel.openAI.statusText(.ready) == "Connected")
        #expect(SpeechModel.elevenLabs.statusText(.notSetUp) == "Not connected")
        #expect(SpeechModel.parakeetV3.statusText(.ready) == "Downloaded")
        #expect(SpeechModel.whisperLargeTurbo.statusText(.notSetUp) == "Not downloaded")
        #expect(SpeechModel.parakeetV3.statusText(.downloading(progress: 0.429)) == "Downloading 42%")
        #expect(SpeechModel.whisperLargeTurbo.statusText(.preparing) == "Preparing")
        #expect(SpeechModel.parakeetV3.statusText(.failed("No space left.")) == "No space left.")
    }

    @Test func cloudAndOnDeviceAreToldApart() {
        #expect(SpeechModel.allCases.map(\.isOnDevice) == [false, false, true, true, true])
        #expect(SpeechModel.elevenLabs.kind == "Cloud")
        #expect(SpeechModel.parakeetV3.kind == "English · 494 MB")
        #expect(SpeechModel.openAI.makeEngine() == nil)
        #expect(SpeechModel.elevenLabs.makeEngine() == nil)
        // Wrapped, so that it waits its turn with the other model.
        #expect(SpeechModel.gigaAMV3.makeEngine() is OneAtATime<GigaAMV3Engine>)
        #expect(SpeechModel.parakeetV3.makeEngine() is OneAtATime<ParakeetEngine>)
        #expect(SpeechModel.whisperLargeTurbo.makeEngine() is OneAtATime<WhisperEngine>)
    }

}
