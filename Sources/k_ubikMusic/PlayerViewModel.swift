import Foundation
import AVFoundation
import MediaPlayer

struct Track: Identifiable, Hashable {
    let url: URL
    var id: URL { url }
    var title: String {
        url.deletingPathExtension().lastPathComponent
            .replacingOccurrences(of: "_", with: " ")
    }
}

@MainActor
final class PlayerViewModel: NSObject, ObservableObject {
    @Published var tracks: [Track] = []
    @Published var current: Track?
    @Published var isPlaying = false
    @Published var progress: Double = 0
    @Published var duration: Double = 0
    @Published var shuffle = false
    @Published var importing = false
    @Published var message = ""

    private var player: AVAudioPlayer?
    private var timer: Timer?

    private var musicDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("Music", isDirectory: true)
    }

    override init() {
        super.init()
        try? FileManager.default.createDirectory(at: musicDirectory, withIntermediateDirectories: true)
        configureAudio()
        configureRemoteCommands()
        reload()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    func reload() {
        let exts: Set<String> = ["mp3", "m4a", "aac", "wav", "flac", "aiff"]
        let found = (try? FileManager.default.contentsOfDirectory(
            at: musicDirectory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )) ?? []
        tracks = found
            .filter { exts.contains($0.pathExtension.lowercased()) }
            .map(Track.init)
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    func importFolder(_ folder: URL) {
        importing = true
        message = "Importuję muzykę…"
        let destinationDirectory = musicDirectory
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let scoped = folder.startAccessingSecurityScopedResource()
            defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
            let exts: Set<String> = ["mp3", "m4a", "aac", "wav", "flac", "aiff"]
            var copied = 0
            if let enumerator = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil) {
                for case let file as URL in enumerator where exts.contains(file.pathExtension.lowercased()) {
                    var destination = destinationDirectory.appendingPathComponent(file.lastPathComponent)
                    var suffix = 2
                    while FileManager.default.fileExists(atPath: destination.path) {
                        destination = destinationDirectory.appendingPathComponent(
                            "\(file.deletingPathExtension().lastPathComponent) \(suffix).\(file.pathExtension)"
                        )
                        suffix += 1
                    }
                    do {
                        try FileManager.default.copyItem(at: file, to: destination)
                        copied += 1
                    } catch { }
                }
            }
            DispatchQueue.main.async {
                self?.importing = false
                self?.message = "Zaimportowano \(copied) utworów"
                self?.reload()
            }
        }
    }

    func play(_ track: Track) {
        do {
            player = try AVAudioPlayer(contentsOf: track.url)
            player?.delegate = self
            player?.prepareToPlay()
            player?.play()
            current = track
            duration = player?.duration ?? 0
            progress = 0
            isPlaying = true
            updateNowPlaying()
        } catch {
            message = "Nie mogę odtworzyć: \(track.title)"
        }
    }

    func toggle() {
        guard let player else {
            if let first = tracks.first { play(first) }
            return
        }
        if player.isPlaying {
            player.pause()
            isPlaying = false
        } else {
            player.play()
            isPlaying = true
        }
        updateNowPlaying()
    }

    func next() {
        guard !tracks.isEmpty else { return }
        if shuffle {
            if let random = tracks.randomElement() { play(random) }
            return
        }
        guard let current, let index = tracks.firstIndex(of: current) else {
            play(tracks[0]); return
        }
        play(tracks[(index + 1) % tracks.count])
    }

    func previous() {
        guard !tracks.isEmpty else { return }
        if (player?.currentTime ?? 0) > 3 {
            player?.currentTime = 0
            return
        }
        guard let current, let index = tracks.firstIndex(of: current) else {
            play(tracks[0]); return
        }
        play(tracks[(index - 1 + tracks.count) % tracks.count])
    }

    func seek(to seconds: Double) {
        player?.currentTime = seconds
        progress = seconds
        updateNowPlaying()
    }

    private func tick() {
        progress = player?.currentTime ?? 0
        duration = player?.duration ?? duration
        isPlaying = player?.isPlaying ?? false
    }

    private func configureAudio() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.toggle() }; return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.toggle() }; return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.next() }; return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.previous() }; return .success
        }
    }

    private func updateNowPlaying() {
        guard let current else { return }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: current.title,
            MPMediaItemPropertyArtist: "k_ubik Music",
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: progress,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
    }
}

extension PlayerViewModel: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in self.next() }
    }
}
