import UIKit

/// Inserts a completed dictation into the active field using the system keyboard API.
final class KeyboardViewController: UIInputViewController {
    private let globe = UIButton(type: .system)
    private let insert = UIButton(type: .system)
    private let backspace = UIButton(type: .system)
    private let status = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()

        globe.configuration = .tinted()
        globe.configuration?.image = UIImage(systemName: "globe")
        globe.accessibilityLabel = String(localized: "Switch keyboard")
        globe.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)

        insert.configuration = .filled()
        insert.configuration?.title = String(localized: "Insert dictation")
        insert.configuration?.image = UIImage(systemName: "waveform")
        insert.configuration?.imagePadding = 8
        insert.titleLabel?.adjustsFontForContentSizeCategory = true
        insert.addAction(UIAction { [weak self] _ in self?.insertLatest() }, for: .touchUpInside)

        backspace.configuration = .tinted()
        backspace.configuration?.image = UIImage(systemName: "delete.left")
        backspace.accessibilityLabel = String(localized: "Delete")
        backspace.addAction(UIAction { [weak self] _ in self?.textDocumentProxy.deleteBackward() }, for: .touchUpInside)

        status.font = .preferredFont(forTextStyle: .footnote)
        status.adjustsFontForContentSizeCategory = true
        status.textColor = .secondaryLabel
        status.textAlignment = .center
        status.numberOfLines = 0
        status.text = String(localized: "Stop a dictation, then insert it here.")

        let keys = UIStackView(arrangedSubviews: [globe, insert, backspace])
        keys.spacing = 8
        let contents = UIStackView(arrangedSubviews: [keys, status])
        contents.axis = .vertical
        contents.spacing = 8
        contents.translatesAutoresizingMaskIntoConstraints = false
        view.backgroundColor = .secondarySystemBackground
        view.addSubview(contents)
        NSLayoutConstraint.activate([
            contents.topAnchor.constraint(equalTo: view.layoutMarginsGuide.topAnchor),
            contents.bottomAnchor.constraint(equalTo: view.layoutMarginsGuide.bottomAnchor),
            contents.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            contents.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            keys.heightAnchor.constraint(greaterThanOrEqualToConstant: 48),
            globe.widthAnchor.constraint(equalToConstant: 48),
            backspace.widthAnchor.constraint(equalToConstant: 48),
        ])
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        globe.isHidden = !needsInputModeSwitchKey
    }

    private func insertLatest() {
        guard let text = LatestDictation.shared?.read() else {
            status.text = String(localized: "No dictation yet. Finish recording in GigaDictation.")
            return
        }
        textDocumentProxy.insertText(text)
        status.text = String(localized: "Dictation inserted")
    }
}
