extension YTMClient {
    /// Public YouTube watch metadata for this upload. The WEB response can supply metadata
    /// even when it declines to return playable streams.
    public func videoLikeCount(_ videoID: String) async throws -> Int? {
        let response = try await call("player", ["videoId": .string(videoID)], as: .web)
        guard response["videoDetails"]["videoId"].string == videoID else { return nil }
        let value = response["microformat"]["playerMicroformatRenderer"]["likeCount"]
        guard let number = value.double, let count = Int(exactly: number), count >= 0 else { return nil }
        return count
    }
}
