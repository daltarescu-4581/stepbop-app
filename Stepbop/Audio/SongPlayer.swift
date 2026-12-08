import AVFoundation
import MediaPlayer
import UIKit
import StepbopCore

/// Plays one song at a time. `.playback` session, so it plays with the silent switch on and keeps going on the
/// lock screen; resumes after an interruption when iOS says it should; lock-screen and remote controls.
@MainActor
final class SongPlayer: NSObject, ObservableObject {
    enum State: Equatable {
        case idle
        case playing
        case paused
        case finished
        case failed(String)
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var routine: RoutineKey = .bath
    @Published private(set) var title: String = ""
    @Published private(set) var duration: TimeInterval = 0

    private var player: AVAudioPlayer?
    private var wasPlayingBeforeInterruption = false
    private var observers: [NSObjectProtocol] = []
    private var remoteCommandsReady = false

    /// Song position, read every frame by the player view so Hummi moves on the beat of the actual audio.
    var currentTime: TimeInterval { player?.currentTime ?? 0 }
    var progress: Double { duration > 0 ? min(1, currentTime / duration) : 0 }

    override init() {
        super.init()
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let info = note.userInfo
            MainActor.assumeIsolated { self?.handleInterruption(info) }
        })
        observers.append(center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
            let info = note.userInfo
            MainActor.assumeIsolated { self?.handleRouteChange(info) }
        })
    }

    /// Starts `choice` right away. Returns false if there is nothing to play.
    @discardableResult
    func play(_ choice: AudioChoice, routine: RoutineKey, title: String, startAt: TimeInterval = 0) -> Bool {
        stop()
        self.routine = routine
        self.title = title
        let url: URL?
        switch choice {
        case .bundledNameFree(let resource):
            url = Bundle.main.url(forResource: resource, withExtension: "mp3")
        case .nameSong(let file):
            url = file
        case .devSilentStub:
            url = SilentStub.url(seconds: 20)
        case .unavailable:
            url = nil
        }
        guard let url else {
            state = .failed(Copy.songNotOnPhone)
            return false
        }
        do {
            try activateSession()
            let p = try AVAudioPlayer(contentsOf: url)
            p.delegate = self
            p.prepareToPlay()
            if startAt > 0 { p.currentTime = min(startAt, max(0, p.duration - 0.5)) }
            player = p
            duration = p.duration
            p.play()
            state = .playing
            setUpRemoteCommands()
            updateNowPlaying()
            return true
        } catch {
            state = .failed(Copy.songNotOnPhone)
            return false
        }
    }

    func togglePlayPause() {
        state == .playing ? pause() : resume()
    }

    func pause() {
        guard let player, state == .playing else { return }
        player.pause()
        state = .paused
        updateNowPlaying()
    }

    func resume() {
        guard let player, state == .paused || state == .finished else { return }
        try? activateSession()
        if state == .finished { player.currentTime = 0 }
        player.play()
        state = .playing
        updateNowPlaying()
    }

    func stop() {
        player?.stop()
        player = nil
        state = .idle
        duration = 0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // MARK: Session

    private func activateSession() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default, options: [])
        try session.setActive(true)
    }

    private func handleInterruption(_ info: [AnyHashable: Any]?) {
        guard let raw = info?[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        switch type {
        case .began:
            wasPlayingBeforeInterruption = (state == .playing)
            if state == .playing { state = .paused }
            updateNowPlaying()
        case .ended:
            let optionsRaw = info?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            let shouldResume = AVAudioSession.InterruptionOptions(rawValue: optionsRaw).contains(.shouldResume)
            if wasPlayingBeforeInterruption && shouldResume { resume() }
            wasPlayingBeforeInterruption = false
        @unknown default:
            break
        }
    }

    private func handleRouteChange(_ info: [AnyHashable: Any]?) {
        guard let raw = info?[AVAudioSessionRouteChangeReasonKey] as? UInt,
              AVAudioSession.RouteChangeReason(rawValue: raw) == .oldDeviceUnavailable else { return }
        pause() // headphones came out: don't suddenly play out loud
    }

    // MARK: Lock screen and remote controls

    private func setUpRemoteCommands() {
        guard !remoteCommandsReady else { return }
        remoteCommandsReady = true
        let rc = MPRemoteCommandCenter.shared()
        rc.playCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.resume() }
            return .success
        }
        rc.pauseCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.pause() }
            return .success
        }
        rc.togglePlayPauseCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.togglePlayPause() }
            return .success
        }
        rc.nextTrackCommand.isEnabled = false
        rc.previousTrackCommand.isEnabled = false
        rc.changePlaybackPositionCommand.isEnabled = false
    }

    private func updateNowPlaying() {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyArtist: Copy.appName,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: state == .playing ? 1.0 : 0.0,
        ]
        if let image = UIImage(named: "NowPlayingArt") {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}

extension SongPlayer: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.state = .finished
            self.updateNowPlaying()
        }
    }
}

/// Developer builds only: a silent WAV for routines whose real song hasn't been delivered.
enum SilentStub {
    static func url(seconds: Int) -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("stepbop-silent-\(seconds)s.wav")
        if FileManager.default.fileExists(atPath: url.path) { return url }
        let sampleRate = 8000
        let samples = sampleRate * seconds
        var data = Data()
        func append<T: FixedWidthInteger>(_ v: T) { var le = v.littleEndian; data.append(Data(bytes: &le, count: MemoryLayout<T>.size)) }
        data.append(contentsOf: Array("RIFF".utf8)); append(UInt32(36 + samples * 2))
        data.append(contentsOf: Array("WAVEfmt ".utf8)); append(UInt32(16)); append(UInt16(1)); append(UInt16(1))
        append(UInt32(sampleRate)); append(UInt32(sampleRate * 2)); append(UInt16(2)); append(UInt16(16))
        data.append(contentsOf: Array("data".utf8)); append(UInt32(samples * 2))
        data.append(Data(count: samples * 2))
        do { try data.write(to: url); return url } catch { return nil }
    }
}
