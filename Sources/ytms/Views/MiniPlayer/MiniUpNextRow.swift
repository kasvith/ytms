import SwiftUI

/// One song in the mini player's Up Next: a small cover, title over artist, its length on the right;
/// Autoplay's picks dimmed.
struct MiniUpNextRow: View {
    let item: QueueItem

    var body: some View {
        HStack(spacing: 8) {
            ArtworkView(url: item.artworkURL)
                .frame(width: 28, height: 28)
                .clipShape(.rect(cornerRadius: 5))
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title).font(.system(size: 12.5, weight: .medium))
                Text(item.artist).font(.system(size: 11.5)).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            Spacer(minLength: 4)
            if let duration = item.duration {
                Text(timeText(duration))
                    .font(.system(size: 11.5).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 6)
        .frame(height: 36)
        .opacity(item.isAutoplay ? 0.6 : 1)   // Autoplay's picks, softer than the listener's
        .contentShape(.rect)
        .modifier(RowHighlight())
    }
}
