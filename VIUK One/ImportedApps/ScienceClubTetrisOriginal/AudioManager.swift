import AVFoundation
import SwiftUI
import Combine

/// アプリケーション全体のサウンド効果とバックグラウンドミュージックを管理するクラス。
///
/// このクラスはシングルトンパターンで実装されており、`AudioManager.shared`を通じてアクセスします。
/// `SettingsManager`と連携し、サウンドの有効/無効設定や音量調整を自動的に反映させます。
final class AudioManager: ObservableObject {
    
    // MARK: - Singleton
    
    /// `AudioManager`の共有インスタンス。
    static let shared = AudioManager()
    
    // MARK: - Sound Effect Enum
    
    /// 再生可能なサウンドエフェクトの種類を定義する列挙型。
    /// 文字列リテラルによるタイプミスを防ぎ、コードの安全性を高めます。
    enum SoundEffect: String, CaseIterable {
        case move = "move"
        case rotate = "rotate"
        case drop = "drop"
        case lineClear = "line_clear"
        case tetris = "tetris"
        case hold = "hold"
        case levelUp = "level_up"
        case gameOver = "game_over"
        case tspin = "tspin"
        // 必要に応じて他のサウンドエフェクトもここに追加
    }
    
    // MARK: - Properties
    
    /// サウンドエフェクト用の`AVAudioPlayer`インスタンスを保持する辞書。
    /// キーには`SoundEffect`列挙型を使用します。
    private var sfxPlayers: [SoundEffect: AVAudioPlayer] = [:]
    
    /// バックグラウンドミュージック用の`AVAudioPlayer`インスタンス。
    private var backgroundMusicPlayer: AVAudioPlayer?
    
    /// Combineの購読を管理するためのセット。
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - Initialization
    
    /// `AudioManager`を初期化します。
    /// シングルトンとして設計されているため、このイニシャライザはプライベートです。
    private init() {
        setupAudioSession()
        preloadSounds()
        observeSettings() // 設定監視メソッドを呼び出す
    }
    
    // MARK: - Setup Methods
    
    /// オーディオセッションを設定します。
    private func setupAudioSession() {
        #if os(macOS)
        return
        #else
        do {
            // .ambientカテゴリは、サイレントスイッチがオンの場合にサウンドが消音されることを意味します。
            // 以前のバージョンで動作していた設定に戻します。
            try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            print("Audio session setup successful.") // 成功時のログを追加
        } catch {
            print("Failed to initialize audio session: \(error.localizedDescription)")
        }
        #endif
    }
    
    /// すべてのサウンドエフェクトを事前に読み込み、メモリに保持します。
    /// これにより、再生時の遅延がなくなります。
    private func preloadSounds() {
        for sound in SoundEffect.allCases {
            let soundName = sound.rawValue
            // MARK: - 変更点: Bundle.main から urlForResource(named:ext:) へ変更
            guard let url = urlForResource(named: soundName, ext: "mp3") else {
                print("Sound file not found in bundle (root/Resources/scan): \(soundName).mp3")
                continue
            }
            
            do {
                let player = try AVAudioPlayer(contentsOf: url)
                player.prepareToPlay()
                print("Successfully preloaded sound: \(soundName). Path: \(url.path)")
                sfxPlayers[sound] = player
            } catch {
                print("Failed to load sound file: \(soundName), error: \(error.localizedDescription)")
            }
        }
    }
    
    /// `SettingsManager`の変更を監視し、オーディオ設定に反映させます。
    private func observeSettings() {
        SettingsManager.shared.$isSoundEnabled
            .sink { [weak self] enabled in
                self?.updateSoundStatus(enabled: enabled)
                print("Sound enabled status changed to: \(enabled)") // ログ追加
            }
            .store(in: &cancellables)
        
        SettingsManager.shared.$musicVolume
            .sink { [weak self] volume in
                self?.updateMusicVolume(volume: volume)
                print("Music volume changed to: \(volume)") // ログ追加
            }
            .store(in: &cancellables)
        
        // 効果音の音量も監視し、リアルタイムで反映させる
        SettingsManager.shared.$soundVolume
            .sink { [weak self] volume in
                self?.updateSoundEffectsVolume(volume: volume)
                print("Sound effects volume changed to: \(volume)") // ログ追加
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Public Methods
    
    /// 指定されたサウンドエフェクトを再生します。
    /// - Parameter sound: 再生するサウンドエフェクトの種類 (`SoundEffect`)。
    func playSound(_ sound: SoundEffect) {
        print("Attempting to play sound: \(sound.rawValue)")
        // サウンド設定が有効でない場合は何もしない
        guard SettingsManager.shared.isSoundEnabled, let player = sfxPlayers[sound] else {
            print("Sound playback prevented for \(sound.rawValue). isSoundEnabled: \(SettingsManager.shared.isSoundEnabled)")
            return
        }
        
        // 再生するたびに最新の音量設定を適用
        player.volume = SettingsManager.shared.soundVolume
        
        // 再生位置を最初に戻す
        player.currentTime = 0
        player.play()
        print("Playing sound: \(sound.rawValue) with volume: \(player.volume)")
    }
    
    /// バックグラウンドミュージックの再生を開始します。
    /// すでに再生中の場合は何もしません。
    func startBackgroundMusic() {
        print("Attempting to start background music.")
        // サウンド設定が有効でない場合は何もしない
        guard SettingsManager.shared.isSoundEnabled else {
            print("Background music prevented. isSoundEnabled: \(SettingsManager.shared.isSoundEnabled)")
            return
        }
        
        // すでに再生中の場合は何もしない
        if backgroundMusicPlayer?.isPlaying == true {
            print("Background music already playing.")
            return
        }
        
        // MARK: - 変更点: Bundle.main から urlForResource(named:ext:) へ変更
        guard let url = urlForResource(named: "tetris", ext: "mp3") else {
            print("Background music file not found in bundle (root/Resources/scan).")
            return
        }
        
        do {
            backgroundMusicPlayer = try AVAudioPlayer(contentsOf: url)
            backgroundMusicPlayer?.numberOfLoops = -1 // 無限ループ
            backgroundMusicPlayer?.volume = SettingsManager.shared.musicVolume
            backgroundMusicPlayer?.play()
            print("Started background music with volume: \(SettingsManager.shared.musicVolume). URL: \(url.path)")
        } catch {
            print("Failed to play background music: \(error.localizedDescription)")
        }
    }
    
    /// バックグラウンドミュージックを停止し、プレイヤーを解放します。
    func stopBackgroundMusic() {
        backgroundMusicPlayer?.stop()
        backgroundMusicPlayer = nil
        print("Background music stopped.")
    }
    
    // MARK: - Private Helper Methods
    
    /// サウンドの有効/無効設定に応じて、すべてのオーディオ再生を管理します。
    /// - Parameter enabled: サウンドが有効かどうか。
    private func updateSoundStatus(enabled: Bool) {
        if enabled {
            // サウンドが有効になった場合、必要に応じてBGMを再開するロジックをここに追加できます。
            // 例えば、ゲームがポーズ中でなければBGMを再生するなど。
            // 現状では、startBackgroundMusicが明示的に呼ばれることを想定しています。
            print("Sound enabled. Consider restarting BGM if appropriate.")
        } else {
            // サウンドが無効になった場合、BGMとすべての効果音を停止します。
            stopBackgroundMusic()
            sfxPlayers.values.forEach { player in
                player.stop()
            }
            print("Sound disabled. All audio stopped.")
        }
    }
    
    /// バックグラウンドミュージックの音量を更新します。
    /// - Parameter volume: 新しい音量 (0.0 〜 1.0)。
    private func updateMusicVolume(volume: Float) {
        backgroundMusicPlayer?.volume = volume
        print("Updated BGM volume to: \(volume)")
    }
    
    /// すべてのサウンドエフェクトの音量を更新します。
    /// - Parameter volume: 新しい音量 (0.0 〜 1.0)。
    private func updateSoundEffectsVolume(volume: Float) {
        // このメソッドは、設定画面でスライダーを動かしたときに
        // 再生中の効果音（もしあれば）の音量をリアルタイムで変更するために使用できます。
        // ただし、効果音は一瞬で終わることが多いため、効果は限定的です。
        // `playSound`内で都度音量を設定する方が確実です。
        sfxPlayers.values.forEach { player in
            // 再生中のプレイヤーの音量のみ更新する
            if player.isPlaying {
                player.volume = volume
            }
        }
        print("Updated SFX volume for playing sounds to: \(volume)")
    }
    
    /// 指定名のリソースURLをバンドル内から探索（直下→Resources→総当たり→全バンドル走査）
    private func urlForResource(named name: String, ext: String) -> URL? {
        print("Searching for resource: \(name).\(ext)")

        // デバッグ用にメインバンドルのリソースパスにあるすべてのファイルをリストアップ
        if let resourcePath = Bundle.main.resourceURL?.path {
            print("--- Listing files in main bundle resource path: \(resourcePath) ---")
            do {
                let items = try FileManager.default.contentsOfDirectory(atPath: resourcePath)
                for item in items {
                    print("  - \(item)")
                }
            } catch {
                print("Could not list files in resource path: \(error)")
            }
            print("---------------------------------------------------------")
        }

        // 1) バンドル直下（メイン）
        if let url = Bundle.main.url(forResource: name, withExtension: ext) {
            print("Found in Bundle.main root: \(url.path)")
            return url
        }
        // 2) メインバンドルの "Resources" サブディレクトリ
        if let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Resources") {
            print("Found in Bundle.main/Resources: \(url.path)")
            return url
        }
        // 3) メインバンドル内を総当たりで探索
        if let base = Bundle.main.resourceURL,
           let enumerator = FileManager.default.enumerator(at: base, includingPropertiesForKeys: nil) {
            for case let fileURL as URL in enumerator {
                if fileURL.lastPathComponent == "\(name).\(ext)" {
                    print("Found via deep scan of Bundle.main: \(fileURL.path)")
                    return fileURL
                }
            }
        }
        // 4) 最終手段: すべてのバンドル/フレームワークを走査（SwiftPMのリソースバンドル対応）
        let candidateBundles = Bundle.allBundles + Bundle.allFrameworks
        for bundle in candidateBundles {
            if bundle == Bundle.main { continue } // メインバンドルは検索済み
            if let url = bundle.url(forResource: name, withExtension: ext) {
                print("Found in another bundle (\(bundle.bundleIdentifier ?? "N/A")) root: \(url.path)")
                return url
            }
            if let url = bundle.url(forResource: name, withExtension: ext, subdirectory: "Resources") {
                print("Found in another bundle (\(bundle.bundleIdentifier ?? "N/A"))/Resources: \(url.path)")
                return url
            }
            if let base = bundle.resourceURL,
               let enumerator = FileManager.default.enumerator(at: base, includingPropertiesForKeys: nil) {
                for case let fileURL as URL in enumerator {
                    if fileURL.lastPathComponent == "\(name).\(ext)" {
                        print("Found via deep scan of another bundle (\(bundle.bundleIdentifier ?? "N/A")): \(fileURL.path)")
                        return fileURL
                    }
                }
            }
        }
        
        print("Resource '\(name).\(ext)' not found after extensive search.")
        return nil
    }
}
