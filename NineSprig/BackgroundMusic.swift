import AVFoundation
import Combine
import SwiftUI

/// Lives above navigation so moving between the lobby and a game keeps the beat.
struct BackgroundMusic: ViewModifier {
    let enabled: Bool
    @Environment(\.scenePhase) private var phase
    @State private var player: AVAudioPlayer?
    private var active: Bool { enabled && phase == .active }

    func body(content: Content) -> some View {
        content
            .onChange(of: active, initial: true) { _, _ in updatePlayback() }
            .onDisappear { player?.pause() }
            .onReceive(events(AVAudioSession.interruptionNotification)) { event in
                guard let raw = event.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                      let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
                if type == .began {
                    player?.pause()
                } else if let options = event.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt,
                          AVAudioSession.InterruptionOptions(rawValue: options).contains(.shouldResume) {
                    updatePlayback()
                }
            }
            .onReceive(events(AVAudioSession.silenceSecondaryAudioHintNotification)) { _ in
                updatePlayback()
            }
            .onReceive(events(AVAudioSession.mediaServicesWereResetNotification)) { _ in
                player = nil
                updatePlayback()
            }
    }

    private func events(_ name: Notification.Name) -> some Publisher<Notification, Never> {
        NotificationCenter.default.publisher(for: name).receive(on: RunLoop.main)
    }

    private func updatePlayback() {
        guard active else { player?.pause(); return }
        let session = AVAudioSession.sharedInstance()
        do {
            // Respect the silent switch and yield the soundtrack to other audio.
            if session.category != .ambient { try session.setCategory(.ambient) }
            try session.setActive(true)
            guard !session.secondaryAudioShouldBeSilencedHint else {
                player?.pause()
                return
            }
            if player == nil {
                guard let url = Bundle.main.url(forResource: "Sunlit-Cove", withExtension: "m4a") else {
                    throw CocoaError(.fileNoSuchFile)
                }
                let track = try AVAudioPlayer(contentsOf: url)
                track.numberOfLoops = -1
                player = track
            }
            guard let player, !player.isPlaying else { return }
            player.volume = 0
            if player.play() {
                player.setVolume(0.28, fadeDuration: 0.55)
            }
        } catch {
            // Audio unavailability must never prevent a game from starting.
            #if DEBUG
            print("[NineSprig] Music unavailable: \(error)")
            #endif
        }
    }
}
