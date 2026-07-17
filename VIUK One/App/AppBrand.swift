/*
仕様:
- 役割: アプリ名、タグライン、Keychainサービス名などブランド定数を一元管理する。
- 主な型: `AppBrand`.
- 編集ポイント: 表示名やブランド文言、旧ブランドからの移行情報を変えるときに触る。
*/
import Foundation

enum AppBrand {
    static let displayName = "VIUK One"
    static let legacyDisplayName = "SafeKids Search"
    static let tagline = "Web・学習・AIをひとつにまとめたファミリーワークスペース"
    static let shortDescription = "安全ブラウズ、学習ライブラリー、AIアシストを一つの体験として使えます。"
    static let aiCenterTitle = "VIUK One AI Studio"
    static let kizunaCenterTitle = "VIUK Kizuna"
    static let learningCenterTitle = "VIUK One Learning"
    static let mapCenterTitle = "VIUK One Map"
    static let loveCenterTitle = "VIUK One Love"
    static let safeKidsClassicTitle = "VIUK One SafeKids Classic"
    static let eNextTitle = "VIUK One e next"
    static let microwaveTitle = "VIUK One Microwave"
    static let scienceClubTitle = "VIUK One Science Club"
    static let copyrightNotice = "VIUK 2022-2026"
    static let keychainService = "VIUKOne"
    static let legacyKeychainServices = ["SafeKidsSearch"]
}
