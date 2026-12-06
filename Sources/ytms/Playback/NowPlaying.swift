import MediaPlayer

/// Media keys, Control Center and the lock screen: `MPRemoteCommandCenter` in, `MPNowPlayingInfoCenter` out.
extension Player {
    func registerRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        func on(_ command: MPRemoteCommand, _ action: @escaping @MainActor (Player) -> Void) {
            command.addTarget { [weak self] _ in
                Task { @MainActor in self.map(action) }
                return .success
            }
        }
        on(center.togglePlayPauseCommand) { $0.togglePlay() }
        on(center.playCommand) { if !$0.isPlaying { $0.togglePlay() } }
        on(center.pauseCommand) { if $0.isPlaying { $0.togglePlay() } }
        on(center.nextTrackCommand) { $0.next() }
        on(center.previousTrackCommand) { $0.previous() }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let time = event.positionTime
            Task { @MainActor in self?.seek(to: time) }
            return .success
        }
    }

    func publishNowPlaying() {
        let center = MPNowPlayingInfoCenter.default()
        guard let item = current else {
            center.nowPlayingInfo = nil
            center.playbackState = .stopped
            return
        }
        center.nowPlayingInfo = [
            MPMediaItemPropertyTitle: item.title,
            MPMediaItemPropertyArtist: item.artist,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: position,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(sound.speed) : 0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: Double(sound.speed)
        ]
        center.playbackState = isPlaying ? .playing : .paused
    }
}
