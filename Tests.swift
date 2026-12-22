import AVFoundation
@main struct Test {
    static func main() async throws {
        let scene = Scene("ocean sunset waves")
        precondition(scene.kind == .coast && predict("night mountains") == .alpine && predict("sand dunes") == .desert)
        let url = URL(fileURLWithPath:CommandLine.arguments[1])
        try portable(scene,url,960,24,5) { _ in }
        let asset = AVURLAsset(url:url)
        let duration = try await asset.load(.duration)
        print("Duration",duration.seconds)
        let track = try await asset.loadTracks(withMediaType:.video)[0]
        print(try await track.load(.naturalSize),try await track.load(.nominalFrameRate))
        precondition(duration.seconds == 5)
    }
}
