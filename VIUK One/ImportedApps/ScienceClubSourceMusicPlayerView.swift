/*
仕様:
- 役割: `Science Club One2` 原本の `MusicPlayerView.swift` を元にした source-derived の音楽プレイヤー。
- 主な型: `ScienceClubSourceMusicPlayerView`, `ScienceClubSourceMusicPlayerManager`, `ScienceClubSourceSong`.
- 編集ポイント: プレイリスト、再生制御、macOS/iOS 分岐を調整するときに触る。
*/

import SwiftUI
import AVFoundation
import Combine
#if canImport(MediaPlayer)
import MediaPlayer
#endif
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

struct ScienceClubSourceSong: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let artist: String
    let artworkName: String
    let fileName: String
    let fileExtension: String
}

final class ScienceClubSourceMusicPlayerManager: ObservableObject {
    @Published var currentSong: ScienceClubSourceSong?
    @Published var isPlaying = false
    @Published var playbackProgress: Double = 0.0
    @Published var currentTime: TimeInterval = 0.0
    @Published var songDuration: TimeInterval = 0.0

    private let playlist: [ScienceClubSourceSong]
    var songs: [ScienceClubSourceSong] { playlist }
    private var audioPlayer: AVAudioPlayer?
    private var currentIndex = 0
    private var progressTimer: AnyCancellable?

    init() {
        self.playlist = [
            .init(title: "Shining Star", artist: "魔王魂", artworkName: "artwork1", fileName: "maou_14_shining_star", fileExtension: "mp3"),
            .init(title: "Tetris Theme", artist: "Hirokazu Tanaka", artworkName: "artwork2", fileName: "tetris", fileExtension: "mp3"),
            .init(title: "起動音", artist: "Unknown", artworkName: "artwork3", fileName: "起動音", fileExtension: "mp3")
        ]

        setupAudioSession()
        setupRemoteTransportControls()

        if let firstSong = playlist.first {
            prepareToPlay(song: firstSong)
        }
    }

    deinit {
        progressTimer?.cancel()
    }

    func playPause() {
        isPlaying ? pause() : play()
    }

    func nextSong() {
        guard !playlist.isEmpty else { return }
        currentIndex = (currentIndex + 1) % playlist.count
        prepareToPlay(song: playlist[currentIndex])
        play()
    }

    func previousSong() {
        guard !playlist.isEmpty else { return }
        currentIndex = (currentIndex - 1 + playlist.count) % playlist.count
        prepareToPlay(song: playlist[currentIndex])
        play()
    }

    func selectSong(_ song: ScienceClubSourceSong, autoplay: Bool = true) {
        guard let idx = playlist.firstIndex(of: song) else { return }
        currentIndex = idx
        prepareToPlay(song: song)
        if autoplay { play() }
    }

    func seek(to progress: Double) {
        let newTime = songDuration * progress
        audioPlayer?.currentTime = newTime
        currentTime = newTime
        updateNowPlayingInfo()
    }

    private func prepareToPlay(song: ScienceClubSourceSong) {
        guard let url = Bundle.main.url(forResource: song.fileName, withExtension: song.fileExtension) else {
            return
        }

        do {
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.prepareToPlay()
            currentSong = song
            songDuration = audioPlayer?.duration ?? 0.0
            currentTime = 0.0
            playbackProgress = 0.0
            updateNowPlayingInfo()
        } catch {
            isPlaying = false
        }
    }

    private func play() {
        if audioPlayer?.play() == true {
            isPlaying = true
            startProgressTimer()
            updateNowPlayingInfo(isPlaying: true)
        }
    }

    private func pause() {
        audioPlayer?.pause()
        isPlaying = false
        stopProgressTimer()
        updateNowPlayingInfo(isPlaying: false)
    }

    private func startProgressTimer() {
        progressTimer?.cancel()
        progressTimer = Timer.publish(every: 0.1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self, self.isPlaying else { return }
                self.currentTime = self.audioPlayer?.currentTime ?? 0.0
                if self.songDuration > 0 {
                    self.playbackProgress = self.currentTime / self.songDuration
                }
                if self.currentTime >= self.songDuration - 0.1 {
                    self.stopProgressTimer()
                    self.nextSong()
                }
            }
    }

    private func stopProgressTimer() {
        progressTimer?.cancel()
    }

    private func setupAudioSession() {
        #if os(iOS)
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch { }
        #endif
    }

    private func setupRemoteTransportControls() {
        #if canImport(MediaPlayer)
        let commandCenter = MPRemoteCommandCenter.shared()
        commandCenter.playCommand.addTarget { [weak self] _ in
            self?.play()
            return .success
        }
        commandCenter.pauseCommand.addTarget { [weak self] _ in
            self?.pause()
            return .success
        }
        commandCenter.nextTrackCommand.addTarget { [weak self] _ in
            self?.nextSong()
            return .success
        }
        commandCenter.previousTrackCommand.addTarget { [weak self] _ in
            self?.previousSong()
            return .success
        }
        commandCenter.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let self, let event = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            self.seek(to: event.positionTime / max(self.songDuration, 1))
            return .success
        }
        #endif
    }

    private func updateNowPlayingInfo(isPlaying: Bool? = nil) {
        #if canImport(MediaPlayer)
        var nowPlayingInfo = [String: Any]()

        if let song = currentSong {
            nowPlayingInfo[MPMediaItemPropertyTitle] = song.title
            nowPlayingInfo[MPMediaItemPropertyArtist] = song.artist
            #if canImport(UIKit)
            if let image = UIImage(named: song.artworkName) {
                nowPlayingInfo[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
            }
            #endif
        }

        nowPlayingInfo[MPMediaItemPropertyPlaybackDuration] = songDuration
        nowPlayingInfo[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
        if let isPlaying {
            nowPlayingInfo[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nowPlayingInfo
        #endif
    }
}

struct ScienceClubSourceMusicPlayerView: View {
    @StateObject private var playerManager = ScienceClubSourceMusicPlayerManager()
    @State private var showingSongPicker = false

    var body: some View {
        ZStack {
            artworkImage(for: playerManager.currentSong)
                .resizable()
                .scaledToFill()
                .blur(radius: 20)
                .overlay(.ultraThinMaterial)
                .ignoresSafeArea()

            VStack(spacing: 32) {
                Spacer()
                albumArt
                songInfo
                progressControl
                playerControls
                Spacer()
                Spacer()
            }
            .padding(32)
        }
        .navigationTitle(playerManager.currentSong?.title ?? "Music Player")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingSongPicker = true
                } label: {
                    Image(systemName: "music.note.list")
                }
                .accessibilityLabel("曲を選択")
            }
        }
        .sheet(isPresented: $showingSongPicker) {
            NavigationStack {
                List(playerManager.songs) { song in
                    HStack(spacing: 12) {
                        artworkImage(for: song)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 44, height: 44)
                            .clipShape(RoundedRectangle(cornerRadius: 6))

                        VStack(alignment: .leading, spacing: 2) {
                            Text(song.title)
                                .font(.headline)
                            Text(song.artist)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        if song == playerManager.currentSong {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.accentColor)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        playerManager.selectSong(song)
                        showingSongPicker = false
                    }
                }
                .navigationTitle("曲を選択")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("閉じる") { showingSongPicker = false }
                    }
                }
            }
        }
    }

    private var albumArt: some View {
        artworkImage(for: playerManager.currentSong)
            .resizable()
            .background(Color.secondary.opacity(0.5))
            .scaledToFit()
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .shadow(color: .black.opacity(0.3), radius: 15, x: 0, y: 5)
            .padding(.horizontal)
            .aspectRatio(1.0, contentMode: .fit)
    }

    private var songInfo: some View {
        VStack {
            Text(playerManager.currentSong?.title ?? "Not Playing")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)
            Text(playerManager.currentSong?.artist ?? "-")
                .font(.system(size: 18, weight: .medium, design: .rounded))
                .foregroundColor(.secondary)
        }
    }

    private var progressControl: some View {
        VStack(spacing: 8) {
            Slider(value: $playerManager.playbackProgress, in: 0...1) { editing in
                if !editing {
                    playerManager.seek(to: playerManager.playbackProgress)
                }
            }
            .tint(.primary)

            HStack {
                Text(formatTime(playerManager.currentTime))
                Spacer()
                Text(formatTime(playerManager.songDuration))
            }
            .font(.caption.monospacedDigit())
            .foregroundColor(.secondary)
        }
    }

    private var playerControls: some View {
        HStack(spacing: 40) {
            Button(action: playerManager.previousSong) {
                Image(systemName: "backward.fill")
                    .font(.system(size: 32))
            }

            Button(action: playerManager.playPause) {
                Image(systemName: playerManager.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 50))
                    .frame(width: 70, height: 70)
                    .background(.primary.opacity(0.1))
                    .clipShape(Circle())
            }

            Button(action: playerManager.nextSong) {
                Image(systemName: "forward.fill")
                    .font(.system(size: 32))
            }
        }
        .foregroundColor(.primary)
    }

    private func artworkImage(for song: ScienceClubSourceSong?) -> Image {
        guard let song else { return Image(systemName: "music.note") }
        #if canImport(UIKit)
        if let image = UIImage(named: song.artworkName) {
            return Image(uiImage: image)
        }
        #elseif canImport(AppKit)
        if let image = NSImage(named: song.artworkName) {
            return Image(nsImage: image)
        }
        #endif
        return Image(systemName: "music.note")
    }

    private func formatTime(_ time: TimeInterval) -> String {
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}
