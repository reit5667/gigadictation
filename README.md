# GigaDictation

A personal iPhone dictation app that runs entirely on the device. One tap on the
Action Button (or a Shortcut) starts recording, the next one stops it and puts
the text on the clipboard.

This is a fork of [Open Dictation](https://github.com/yadaniyil/open-dictation)
(MIT). What it adds:

- **GigaAM v3** (Core ML) as the Russian speech model, with Parakeet v3 for English.
  Whisper stays available as an extra local model.
- **Fully local dictation**: the cloud transcription and text-rewriting paths are removed.
- **Notes file**: every dictation is also appended as one line to a single file in a
  folder you pick, such as an Obsidian vault in iCloud Drive.
- **Keyboard extension** that inserts the latest dictation directly.

Models and code keep their original licenses; see ACKNOWLEDGEMENTS.md.
