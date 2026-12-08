import SwiftUI
import StepbopCore

/// Screen 5, the player. Hummi moves on the beat of the song actually playing. When the song ends:
/// "The song ends. The step is done." and Hummi hops once, with one sparkle, in under a second.
struct PlayerView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var player: SongPlayer
    @Environment(\.palette) private var palette
    @Environment(\.stepbopReduceMotion) private var reduceMotion

    private var kind: SongKind { model.nowPlaying?.kind ?? .nameFreeSignedOut }
    private var preparing: Bool { model.nowPlaying?.preparing == true }
    private var routineKey: RoutineKey { model.nowPlaying?.key ?? player.routine }

    private var finished: Bool { player.state == .finished }
    private var asleep: Bool { routineKey == .bedtime && palette.isNight }

    var body: some View {
        let label = Copy.songLabel(for: kind)
        VStack(spacing: 0) {
            topBar
            #if DEBUG
            if model.account.simulated && model.family.isSignedIn {
                DevBadge(text: "SIMULATED BACKEND · STAND-IN AUDIO").padding(.top, 4)
            }
            #endif

            // Hummi stays in the same place from the first beat to the end-card hop.
            hummi
                .frame(width: 250, height: 250)
                .frame(maxHeight: .infinity)

            ZStack(alignment: .top) {
                if finished {
                    endCard
                        .transition(.opacity)
                } else {
                    VStack(spacing: 0) {
                        VStack(spacing: 10) {
                            Text(preparing ? Copy.gettingReady : label.title)
                                .font(BrandFont.display(28))
                                .foregroundStyle(palette.ink)
                                .multilineTextAlignment(.center)
                            if !preparing, let line = label.line {
                                Text(line)
                                    .font(BrandFont.body(16))
                                    .foregroundStyle(palette.inkSoft)
                                    .multilineTextAlignment(.center)
                            }
                            if case .failed(let message) = player.state {
                                Text(message)
                                    .font(BrandFont.body(16))
                                    .foregroundStyle(palette.inkSoft)
                                    .multilineTextAlignment(.center)
                            }
                        }
                        .padding(.horizontal, 12)

                        Spacer(minLength: 24)

                        ProgressLine()
                            .padding(.horizontal, 8)

                        playPauseButton
                            .padding(.top, 28)
                            .padding(.bottom, 8)
                            .opacity(preparing ? 0.4 : 1)
                            .disabled(preparing)
                    }
                    .transition(.opacity)
                }
            }
            .frame(height: 300)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
        .animation(.easeInOut(duration: 0.35), value: finished)
    }

    private var topBar: some View {
        ZStack {
            Text(routineKey.label)
                .font(BrandFont.body(17, weight: .semibold))
                .foregroundStyle(palette.ink)
            HStack {
                Button {
                    model.closePlayer()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(palette.ink)
                        .frame(width: 44, height: 44)
                        .background(palette.surface, in: Circle())
                }
                .accessibilityLabel(Copy.close)
                .accessibilityIdentifier("player.close")
                Spacer()
            }
        }
        .padding(.top, 8)
    }

    @ViewBuilder
    private var hummi: some View {
        if finished {
            EndCardHummi(night: palette.isNight, eyesClosed: asleep, reduceMotion: reduceMotion)
        } else {
            TimelineView(.animation(minimumInterval: nil, paused: player.state != .playing)) { _ in
                HummiView(
                    pose: HummiMotion.songPose(routine: player.routine, time: player.currentTime, night: palette.isNight, reducedMotion: reduceMotion),
                    night: palette.isNight,
                    eyesClosed: asleep
                )
            }
        }
    }

    private var playPauseButton: some View {
        let playing = player.state == .playing
        return Button {
            player.togglePlayPause()
        } label: {
            Image(systemName: playing ? "pause.fill" : "play.fill")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(palette.playText)
                .frame(width: 76, height: 76)
                .background(palette.play, in: Circle())
        }
        .accessibilityLabel(playing ? Copy.pause : Copy.play)
        .accessibilityIdentifier("player.playPause")
    }

    private var endCard: some View {
        VStack(spacing: 14) {
            Text(Copy.songEndsStepDoneTwoLines)
                .font(BrandFont.display(30))
                .foregroundStyle(palette.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("player.endCard")
                .accessibilityLabel(Copy.songEndsStepDone)
            if let id = model.lastEarnedSticker, let r = model.family.routine(id) {
                HStack(spacing: 10) {
                    Image("Sticker-\(r.key.artKey)")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 40, height: 40)
                        .accessibilityHidden(true)
                    Text(Copy.Today.stickerEarned)
                        .font(BrandFont.body(15, weight: .medium))
                        .foregroundStyle(palette.inkSoft)
                }
                .transition(.opacity)
            }
            Spacer(minLength: 12)
            if model.family.kids.isEmpty {
                Button(Copy.setUpRoutine) { model.startSetup() }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("player.setup")
            } else {
                Button(Copy.Today.backToToday) { model.closePlayer() }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("player.backToToday")
            }
            Button(Copy.playOnceMore) { model.playOnceMore() }
                .buttonStyle(QuietButtonStyle())
        }
    }
}

/// One hop and one sparkle, under one second, then still.
struct EndCardHummi: View {
    let night: Bool
    let eyesClosed: Bool
    let reduceMotion: Bool
    @State private var start = Date()
    /// Developer screenshots only: hold the end card at a fixed moment.
    private let frozenAt = LaunchOptions.current.endCardFreeze

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: frozenAt != nil)) { context in
            let elapsed = frozenAt ?? context.date.timeIntervalSince(start)
            HummiView(
                pose: HummiMotion.endCardPose(elapsed: elapsed, night: night, reducedMotion: reduceMotion),
                night: night,
                eyesClosed: eyesClosed
            )
        }
        .onAppear { start = Date() }
    }
}

/// A slim line that fills as the song plays. No numbers, no counts.
struct ProgressLine: View {
    @EnvironmentObject private var player: SongPlayer
    @Environment(\.palette) private var palette

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { _ in
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(palette.line)
                    Capsule().fill(palette.accent)
                        .frame(width: max(6, geo.size.width * player.progress))
                }
            }
            .frame(height: 6)
        }
        .accessibilityElement()
        .accessibilityLabel("Song progress")
        .accessibilityValue(Text("\(Int((player.progress * 100).rounded())) percent"))
    }
}
