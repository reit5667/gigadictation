import SwiftUI

/// Opens the steps for creating the local Shortcut.
struct GetShortcutButton<Label: View>: View {
    @ViewBuilder let label: () -> Label

    @State private var showsHowToMakeIt = false

    var body: some View {
        Button { showsHowToMakeIt = true } label: { label() }
            .navigationDestination(isPresented: $showsHowToMakeIt) {
                TutorialView(tutorial: .makeShortcut)
            }
    }
}

/// The filled, pill-shaped button. Its height is a minimum, so larger text makes it taller.
struct PillButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: HomeStyle.pillHeight / 2, style: .continuous)
        configuration.label
            .font(HomeStyle.rowFont)
            .foregroundStyle(HomeStyle.onTint)
            .multilineTextAlignment(.center)
            .padding(.horizontal, HomeStyle.pillSidePadding)
            .padding(.vertical, 8)
            .frame(minHeight: HomeStyle.pillHeight)
            .background(HomeStyle.tint, in: shape)
            .contentShape(shape)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// The small pill that sits beside a step's words.
struct SmallPillButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(HomeStyle.rowFont)
            .foregroundStyle(HomeStyle.onTint)
            .lineLimit(1)
            .padding(.horizontal, HomeStyle.smallPillSidePadding)
            .frame(minHeight: HomeStyle.smallPillHeight)
            .background(HomeStyle.tint, in: Capsule())
            // The pill is small; what can be tapped is not.
            .frame(minHeight: HomeStyle.touchTarget)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

#Preview {
    NavigationStack {
        GetShortcutButton { Text("Make the shortcut") }
            .buttonStyle(PillButtonStyle())
    }
}
