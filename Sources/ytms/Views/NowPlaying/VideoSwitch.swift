import SwiftUI

/// Audio | Video: listen or watch. One choice for everything that plays; it only shows for what has a video.
struct VideoSwitch: View {
    nonisolated static let height: CGFloat = 34
    let picture: VideoPicture
    @AppStorage(VideoPicture.key) private var isWanted = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let failed = picture.state == .failed, shows = picture.isAvailable == true || failed
        HStack(spacing: 0) {
            side("Audio", isOn: !isWanted || failed) { isWanted = false }
            side("Video", isOn: isWanted && !failed) {
                if failed { picture.tryAgain() }
                isWanted = true
            }
            .overlay(alignment: .trailing) {
                if picture.state == .loading { ProgressView().controlSize(.mini).padding(.trailing, 8) }
            }
            .accessibilityValue(picture.state == .loading ? Text("Loading") : Text(verbatim: ""))
        }
        .padding(3)
        .background(.white.opacity(0.12), in: .capsule)
        .frame(height: Self.height)
        .opacity(shows ? 1 : 0)
        .allowsHitTesting(shows)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Show")
        .accessibilityHidden(!shows)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: shows)
    }

    private func side(_ title: LocalizedStringKey, isOn: Bool, choose: @escaping () -> Void) -> some View {
        Button(action: choose) {
            Text(title)
                .font(.system(size: 13, weight: isOn ? .semibold : .medium))
                .foregroundStyle(isOn ? .white : .white.opacity(0.8))
                .frame(width: 84, height: 28)
                .background(.white.opacity(isOn ? 0.24 : 0), in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
