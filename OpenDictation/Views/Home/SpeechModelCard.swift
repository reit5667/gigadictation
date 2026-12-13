import SwiftUI

/// Shows how to install or prepare the selected speech model.
struct SpeechModelCard: View {
    let store: SpeechModelStore
    let openSettings: () -> Void

    private var model: SpeechModel { store.selected }

    var body: some View {
        VStack(alignment: .leading, spacing: HomeStyle.rowSpacing) {
            HStack(spacing: HomeStyle.rowSpacing) {
                Image(systemName: "iphone")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(HomeStyle.tint)
                    .frame(width: HomeStyle.roundButtonSize, height: HomeStyle.roundButtonSize)
                    .background(HomeStyle.softTint, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.name)
                        .font(HomeStyle.rowFont)
                        .foregroundStyle(HomeStyle.text)
                    Text(detail)
                        .font(HomeStyle.detailFont)
                        .monospacedDigit()
                        .foregroundStyle(HomeStyle.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                action
            }
            if case .downloading(let progress) = status {
                ProgressView(value: progress)
            } else {
                Button(action: openSettings) {
                    Text("Choose dictation language")
                        .font(HomeStyle.captionFont)
                        .foregroundStyle(HomeStyle.tint)
                        .frame(minHeight: HomeStyle.touchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressedDimStyle())
                .accessibilityIdentifier("home.chooseLanguage")
            }
        }
        .padding(HomeStyle.rowPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(HomeStyle.card, in: RoundedRectangle(cornerRadius: HomeStyle.rowCornerRadius, style: .continuous))
    }

    private var status: SpeechModelStore.Status { store.status(of: model) }

    private var size: String { model.sizeLabel ?? "" }

    private var detail: String {
        switch status {
        case .notSetUp, .ready, .preparing: "On this iPhone, \(size)"
        case .downloading(let progress): "\(SpeechModel.percent(progress)) of \(size)"
        case .failed(let why): why
        }
    }

    @ViewBuilder private var action: some View {
        switch status {
        case .notSetUp:
            Button("Download") { store.download(model) }
                .buttonStyle(PillButtonStyle())
                .accessibilityIdentifier("home.downloadModel")
        case .failed:
            Button(store.hasFiles(model) ? "Retry preparation" : "Retry download") { store.download(model) }
                .buttonStyle(PillButtonStyle())
        case .downloading:
            Button("Cancel") { store.cancelDownload(model) }
                .font(HomeStyle.rowFont)
                .frame(minHeight: HomeStyle.touchTarget)
        case .ready, .preparing:
            EmptyView()
        }
    }
}

#Preview {
    SpeechModelCard(store: .shared) {}
        .padding()
        .frame(maxHeight: .infinity)
        .background(HomeStyle.background)
}
