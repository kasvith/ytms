import SwiftUI

/// The Settings scene: toolbar tabs, each a grouped Form of stock controls.
struct SettingsView: View {
    enum Pane: String { case general, appearance, playback }

    @AppStorage("settingsTab") private var tab = Pane.appearance

    var body: some View {
        TabView(selection: $tab) {
            Tab("General", systemImage: "gearshape", value: .general) { GeneralPane() }
            Tab("Appearance", systemImage: "circle.lefthalf.filled", value: .appearance) { AppearancePane() }
            Tab("Playback", systemImage: "waveform", value: .playback) { PlaybackPane() }
        }
        .frame(width: 540)
    }
}

private struct GeneralPane: View {
    @AppStorage("menuBarExtra") private var showsMenuBarExtra = true

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $showsMenuBarExtra) {
                    Text("Show ytms in the menu bar")
                    Text("The song, the controls and what's next, one click away.")
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct AppearancePane: View {
    @AppStorage("playerStyle") private var style = PlayerStyle.toolbar
    @AppStorage("appearance") private var appearance = AppearanceMode.automatic
    @AppStorage("accent") private var accent = AccentChoice.system
    @AppStorage("liquidGlass") private var liquidGlass = true

    var body: some View {
        Form {
            Section {
                LabeledContent("Style") {
                    HStack(spacing: 14) {
                        ForEach(PlayerStyle.allCases) { option in
                            StyleTile(style: option, isSelected: style == option) { style = option }
                        }
                    }
                }
                Picker("Appearance", selection: $appearance) {
                    Text("Automatic").tag(AppearanceMode.automatic)
                    Text("Light").tag(AppearanceMode.light)
                    Text("Dark").tag(AppearanceMode.dark)
                }
                LabeledContent("Accent color") { AccentSwatches(selection: $accent) }
            }
            Section {
                Toggle(isOn: $liquidGlass) {
                    Text("Liquid Glass")
                    Text("Translucent player surfaces that pick up what's behind them. Off: solid surfaces.")
                }
            } footer: {
                Text("ytms also follows Reduce Transparency in System Settings › Accessibility › Display.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

private struct PlaybackPane: View {
    @Environment(Player.self) private var player

    var body: some View {
        @Bindable var player = player
        Form {
            Section("Crossfade") {
                Toggle("Crossfade between songs", isOn: $player.settings.enabled)
                LabeledContent("Length") {
                    HStack {
                        Slider(value: $player.settings.length, in: 1...12, step: 1)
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
                    Text("Next fades over 0.8 s instead of cutting.")
                }
            }
            .disabled(!player.settings.enabled)
        }
        .formStyle(.grouped)
    }
}

/// A small picture of the window with the player where this style puts it, like the tiles in
/// System Settings › Appearance.
private struct StyleTile: View {
    let style: PlayerStyle
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                ZStack(alignment: .topLeading) {
                    LinearGradient(colors: [.orange, .pink, .indigo],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    Rectangle().fill(.white.opacity(0.38)).frame(width: 17)
                    Rectangle().fill(.white.opacity(0.18)).frame(height: 10).padding(.leading, 17)
                    RoundedRectangle(cornerRadius: 2).fill(.white).shadow(radius: 1, y: 1)
                        .frame(width: marker.width, height: marker.height)
                        .offset(x: marker.minX, y: marker.minY)
                }
                .frame(width: 66, height: 44)
                .clipShape(.rect(cornerRadius: 7))
                .overlay {
                    RoundedRectangle(cornerRadius: 7)
                        .strokeBorder(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.separator),
                                      lineWidth: isSelected ? 2.5 : 1)
                }
                Text(style.title)
                    .font(.caption)
                    .foregroundStyle(isSelected ? .primary : .secondary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(style.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var marker: CGRect {
        switch style {
        case .toolbar: CGRect(x: 31, y: 2, width: 24, height: 6)
        case .bar: CGRect(x: 21, y: 34, width: 42, height: 7)
        case .sidebar: CGRect(x: 2, y: 29, width: 13, height: 13)
        }
    }
}

private struct AccentSwatches: View {
    @Binding var selection: AccentChoice

    var body: some View {
        HStack(spacing: 8) {
            ForEach(AccentChoice.allCases) { choice in
                Button { selection = choice } label: {
                    Circle()
                        .fill(choice.color.map { AnyShapeStyle($0) } ?? AnyShapeStyle(AngularGradient(
                            colors: [.red, .orange, .yellow, .green, .blue, .purple, .red], center: .center)))
                        .frame(width: 16, height: 16)
                        .overlay {
                            if selection == choice { Circle().fill(.white).frame(width: 6, height: 6) }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(choice.rawValue.capitalized)
                .accessibilityAddTraits(selection == choice ? .isSelected : [])
            }
        }
    }
}
