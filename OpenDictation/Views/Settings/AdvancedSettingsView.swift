import SwiftUI
import UniformTypeIdentifiers

/// The testing aid and the one clean-up action.
struct AdvancedSettingsView: View {
    @State private var keepsRecordings = AppSettings.keepsRecordings
    @State private var notesFolder = NoteInbox.folderName
    @State private var notesFileName = NoteInbox.fileName
    @State private var choosingFolder = false
    @State private var folderError: String?

    var body: some View {
        List {
            Section {
                Toggle("Keep recordings", isOn: $keepsRecordings)
            } footer: {
                Text("Keeps your last 20 recordings on this phone, so the same audio can be tried with other on-device models. Turning it off deletes them.")
            }

            Section {
                if let folder = notesFolder {
                    LabeledContent("Folder", value: folder)
                    TextField("File name", text: $notesFileName)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Choose another folder") { choosingFolder = true }
                    Button("Stop adding to notes", role: .destructive) {
                        NoteInbox.turnOff()
                        notesFolder = nil
                    }
                } else {
                    Button("Choose notes folder") { choosingFolder = true }
                }
            } header: {
                Text("Notes file")
            } footer: {
                Text("A dictation is added as a new line at the end of one file in this folder, for example your Obsidian vault, when its Shortcut turns on \"Add to Notes File\". The file is created if it is missing.")
            }

            Section {
                Button("Clear recent dictations", role: .destructive) {
                    DictationController.shared.history.clear()
                    #if DICTATION_KEYBOARD
                    try? LatestDictation.shared?.clear()
                    #endif
                }
            } footer: {
                Text("Removes the Recent list from the main screen.")
            }
        }
        .navigationTitle("Advanced")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { result in
            switch result {
            case .success(let url):
                do {
                    try NoteInbox.setFolder(url)
                    notesFolder = NoteInbox.folderName
                } catch {
                    folderError = error.localizedDescription
                }
            case .failure(let error):
                folderError = error.localizedDescription
            }
        }
        .alert("Could not use this folder", isPresented: Binding(
            get: { folderError != nil }, set: { if !$0 { folderError = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(folderError ?? "")
        }
        .onChange(of: notesFileName) { NoteInbox.fileName = notesFileName }
        .onChange(of: keepsRecordings) {
            AppSettings.keepsRecordings = keepsRecordings
            if !keepsRecordings { RecordingArchive.shared.clear() }
        }
    }
}
