import Testing
@testable import YTMKit

struct DownloadFormatTests {
    private static func player(itags: [Int]) -> JSON {
        ["streamingData": ["adaptiveFormats": .array(itags.map { ["itag": .number(Double($0))] })]]
    }

    @Test func bestTakesPremiumsFileAndStandardTakes128() {
        let both = Self.player(itags: [140, 141, 251])
        #expect(YTMClient.audioFormat(both, quality: .best)?["itag"].int == 141)
        #expect(YTMClient.audioFormat(both, quality: .standard)?["itag"].int == 140)

        let plain = Self.player(itags: [140, 251])
        #expect(YTMClient.audioFormat(plain, quality: .best)?["itag"].int == 140, "no Premium: 128 kbps")
        #expect(YTMClient.audioFormat(Self.player(itags: [251]), quality: .best) == nil, "Opus only: nothing to keep")
    }

    @Test func chunksCoverTheFileInOrder() {
        #expect(YTMClient.chunks(length: 10, size: 4) == [0...3, 4...7, 8...9])
        #expect(YTMClient.chunks(length: 8, size: 4) == [0...3, 4...7])
        #expect(YTMClient.chunks(length: 3, size: 4) == [0...2])
        #expect(YTMClient.chunks(length: 0, size: 4).isEmpty)

        let length: Int64 = 5_729_313   // a 6 min song at 128 kbps
        let chunks = YTMClient.chunks(length: length)
        #expect(chunks.count == 2)
        #expect(chunks.first?.lowerBound == 0 && chunks.last?.upperBound == length - 1)
        #expect(zip(chunks, chunks.dropFirst()).allSatisfy { $0.upperBound + 1 == $1.lowerBound })
    }
}
