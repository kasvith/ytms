import SwiftUI

/// Settings › Playback: the crossfade, when it steps aside, and what plays once the queue runs out.
struct PlaybackPane: View {
    @Environment(Player.self) private var player

    var body: some View {
        @Bindable var player = player
        Form {
            Section("Crossfade") {
                Toggle("Crossfade between songs", isOn: $player.settings.enabled)
                LabeledContent("Length") {
                    HStack {
                        Slider(value: $player.settings.length, in: 1...12, step: 1) { Text("Length") }
                            .labelsHidden()
                            .accessibilityValue("\(Int(player.settings.length)) seconds")
                        Text("\(Int(player.settings.length)) s")
                            .monospacedDigit()
                            .frame(width: 34, alignment: .trailing)
                    }
                    .frame(width: 240)
                }
                .disabled(!player.settings.enabled)
                Picker("Curve", selection: $player.settings.curve) {
                    Text("Equal power").tag(FadeCurve.equalPower)
                    Text("Linear").tag(FadeCurve.linear)
                    Text("S-curve").tag(FadeCurve.sCurve)
                }
                .disabled(!player.settings.enabled)
            }
            Section("Exceptions") {
                Toggle(isOn: $player.settings.gaplessAlbums) {
                    Text("Albums in order play gapless")
                    Text("No crossfade between consecutive tracks of an album.")
                }
                Toggle(isOn: $player.settings.quickFadeOnSkip) {
                    Text("Quick fade when you skip")
                    Text("Next and Previous fade over 0.8 s instead of cutting.")
                }
            }
            .disabled(!player.settings.enabled)
            Section("Queue") {
                Toggle(isOn: $player.autoplay) {
                    Text("Autoplay similar songs")
                    Text("Keeps playing radio when the queue ends.")
                }
            }
        }
        .formStyle(.grouped)
    }
}
