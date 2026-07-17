/*
仕様:
- 役割: `Science Club One2.swiftpm` の旧保存形式との互換を持たせる橋。旧 `backupUserProfileData` や `hasCompletedOnboarding` を今の `Science Club` 状態へ同期する。
- 主な型: `ScienceClubLegacyCompatibility`, `ScienceClubLegacyCompatibility.Snapshot`.
- 編集ポイント: 原本側の保存キーや `UserProfile` 構造が増減したときに更新する。
*/

import Foundation

enum ScienceClubLegacyCompatibility {
    static let legacyOnboardingKey = "hasCompletedOnboarding"
    static let legacyBackupProfileKey = "backupUserProfileData"
    static let legacyGraphicsEnabledKey = "advancedGraphicsEnabled"
    static let legacyNotificationsKey = "allowNotifications"
    static let legacyLanguageKey = "selectedLanguage"
    static let legacyFieldOfInterestKey = "fieldOfInterest"

    struct Snapshot: Equatable {
        var userName: String
        var birthDateText: String
        var gender: String
        var interestsStorage: String
        var onboardingCompleted: Bool
        var notificationsEnabled: Bool
        var graphicsEnabled: Bool
        var language: String
    }

    static func importLegacySnapshot(defaults: UserDefaults = .standard) -> Snapshot? {
        let legacyCompleted = defaults.bool(forKey: legacyOnboardingKey)
        let legacyProfileData = defaults.data(forKey: legacyBackupProfileKey)

        var snapshot = Snapshot(
            userName: "",
            birthDateText: "",
            gender: "答えない",
            interestsStorage: "",
            onboardingCompleted: legacyCompleted,
            notificationsEnabled: defaults.object(forKey: legacyNotificationsKey) as? Bool ?? true,
            graphicsEnabled: defaults.object(forKey: legacyGraphicsEnabledKey) as? Bool ?? true,
            language: defaults.string(forKey: legacyLanguageKey) ?? "日本語"
        )

        if let legacyProfileData,
           let profile = try? JSONDecoder().decode(LegacyUserProfile.self, from: legacyProfileData) {
            snapshot.userName = profile.name
            snapshot.birthDateText = isoFormatter.string(from: profile.birthday)
            snapshot.gender = profile.gender.rawValue
            snapshot.interestsStorage = profile.interests
                .map(\.rawValue)
                .sorted()
                .joined(separator: ",")
            snapshot.notificationsEnabled = profile.notificationSettings.allowNotifications
            snapshot.graphicsEnabled = profile.graphicsSettings.isEnabled
            snapshot.language = profile.languageSettings.selectedLanguage
            snapshot.onboardingCompleted = true
        } else if let fallbackInterest = defaults.string(forKey: legacyFieldOfInterestKey),
                  !fallbackInterest.isEmpty {
            snapshot.interestsStorage = fallbackInterest
        }

        let hasAnyLegacyValue =
            snapshot.onboardingCompleted ||
            !snapshot.userName.isEmpty ||
            !snapshot.birthDateText.isEmpty ||
            !snapshot.interestsStorage.isEmpty

        return hasAnyLegacyValue ? snapshot : nil
    }

    static func export(snapshot: Snapshot, defaults: UserDefaults = .standard) {
        defaults.set(snapshot.onboardingCompleted, forKey: legacyOnboardingKey)
        defaults.set(snapshot.graphicsEnabled, forKey: legacyGraphicsEnabledKey)
        defaults.set(snapshot.notificationsEnabled, forKey: legacyNotificationsKey)
        defaults.set(snapshot.language, forKey: legacyLanguageKey)

        let profile = LegacyUserProfile(
            name: snapshot.userName,
            birthday: isoFormatter.date(from: snapshot.birthDateText) ?? Date(),
            gender: LegacyGender(rawValue: snapshot.gender) ?? .preferNotToAnswer,
            interests: Set(
                snapshot.interestsStorage
                    .split(separator: ",")
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .compactMap(LegacyInterest.init(rawValue:))
            ),
            graphicsSettings: .init(isEnabled: snapshot.graphicsEnabled),
            appearanceSettings: .init(),
            accessibilitySettings: .init(),
            notificationSettings: .init(allowNotifications: snapshot.notificationsEnabled),
            soundSettings: .init(),
            privacySettings: .init(),
            languageSettings: .init(selectedLanguage: snapshot.language)
        )

        if let data = try? JSONEncoder().encode(profile) {
            defaults.set(data, forKey: legacyBackupProfileKey)
        }
    }

    private static let isoFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
}

private enum LegacyGender: String, Codable {
    case male = "男性"
    case female = "女性"
    case other = "その他"
    case preferNotToAnswer = "答えない"
}

private enum LegacyInterest: String, Codable, CaseIterable, Hashable {
    case physics = "物理学"
    case chemistry = "化学"
    case biology = "生物学"
    case astronomy = "天文学"
    case geology = "地学"
    case engineering = "工学"
    case programming = "プログラミング"
    case mathematics = "数学"
}

private struct LegacyGraphicsSettings: Codable, Equatable {
    var isEnabled: Bool = true
    var showParticles: Bool = true
    var animateBlobs: Bool = true
    var showWeatherEffects: Bool = true
}

private struct LegacyAppearanceSettings: Codable, Equatable {
    var appTheme: String = "システムのデフォルト"
}

private struct LegacyAccessibilitySettings: Codable, Equatable {
    var largerText: Bool = false
    var highContrast: Bool = false
    var reduceMotion: Bool = false
}

private struct LegacyNotificationSettings: Codable, Equatable {
    var allowNotifications: Bool = true
    var showBadges: Bool = true
    var playSound: Bool = true
}

private struct LegacySoundSettings: Codable, Equatable {
    var hapticsEnabled: Bool = true
    var soundEffectsEnabled: Bool = true
    var effectsVolume: Double = 0.7
}

private struct LegacyPrivacySettings: Codable, Equatable {
    var analyticsSharing: Bool = false
    var personalizedAds: Bool = false
}

private struct LegacyLanguageSettings: Codable, Equatable {
    var selectedLanguage: String = "日本語"
}

private struct LegacyUserProfile: Codable, Equatable {
    var name: String
    var birthday: Date
    var gender: LegacyGender
    var interests: Set<LegacyInterest>
    var graphicsSettings: LegacyGraphicsSettings
    var appearanceSettings: LegacyAppearanceSettings
    var accessibilitySettings: LegacyAccessibilitySettings
    var notificationSettings: LegacyNotificationSettings
    var soundSettings: LegacySoundSettings
    var privacySettings: LegacyPrivacySettings
    var languageSettings: LegacyLanguageSettings
}
