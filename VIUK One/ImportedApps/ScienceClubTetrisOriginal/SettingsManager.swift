import SwiftUI
import Combine

// アプリケーション全体の設定を一元管理するクラス
class SettingsManager: ObservableObject {
    
    // シングルトンインスタンス
    static let shared = SettingsManager()
    
    // --- グラフィック設定 ---
    @Published var isAdvancedGraphicsEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isAdvancedGraphicsEnabled, forKey: "advancedGraphicsEnabled")
        }
    }
    
    // --- 音声設定 ---
    @Published var isSoundEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isSoundEnabled, forKey: "soundEnabled")
        }
    }
    
    @Published var musicVolume: Float {
        didSet {
            UserDefaults.standard.set(musicVolume, forKey: "musicVolume")
        }
    }
    
    @Published var soundVolume: Float {
        didSet {
            UserDefaults.standard.set(soundVolume, forKey: "soundVolume")
        }
    }
    
    private init() {
        // UserDefaultsから保存された値を読み込む
        self.isAdvancedGraphicsEnabled = UserDefaults.standard.object(forKey: "advancedGraphicsEnabled") as? Bool ?? false
        self.isSoundEnabled = UserDefaults.standard.object(forKey: "soundEnabled") as? Bool ?? true
        self.musicVolume = UserDefaults.standard.object(forKey: "musicVolume") as? Float ?? 0.5
        self.soundVolume = UserDefaults.standard.object(forKey: "soundVolume") as? Float ?? 0.7
    }
}
