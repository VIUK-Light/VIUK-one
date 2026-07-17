/*
仕様:
- 役割: `e next (第1世代).swiftpm` の旧 UserDefaults キーと、VIUK One 側の `enext.*` 保存値を相互互換にする橋。
- 主な型: `ENextLegacyCompatibility`, `ENextLegacyCompatibility.Snapshot`.
- 編集ポイント: 元アプリ側の保存キーやプロフィール項目が増減したときに更新する。
*/

import Foundation

enum ENextLegacyCompatibility {
    struct Snapshot: Equatable {
        var studentName: String
        var points: Int
        var drill10Best: Int
        var drill20Best: Int
        var drill3Best: Int
        var legacyFourthBest: Int
        var drill10Attempts: Int
        var drill20Attempts: Int
        var drill3Attempts: Int
        var legacyFourthAttempts: Int
        var exchangeTickets: Int
        var lessonMode: Int
        var lessonStarted: Int
        var homeworkA: Int
        var homeworkB: Int
        var homeworkC: Int
        var homeworkD: Int
        var homeworkScoreA: Int
        var homeworkScoreB: Int
        var homeworkScoreC: Int
        var homeworkScoreD: Int
        var selfIntroduction: String
        var teacherName: String
        var memo: String
        var lessonMemo: String
        var distribution: String
        var age: Int
    }

    static func importLegacySnapshot(defaults: UserDefaults = .standard) -> Snapshot? {
        let snapshot = Snapshot(
            studentName: defaults.string(forKey: "なまえ") ?? "",
            points: defaults.integer(forKey: "ポイント"),
            drill10Best: defaults.integer(forKey: "10"),
            drill20Best: defaults.integer(forKey: "20"),
            drill3Best: defaults.integer(forKey: "20+"),
            legacyFourthBest: defaults.integer(forKey: "20++"),
            drill10Attempts: defaults.integer(forKey: "いちa"),
            drill20Attempts: defaults.integer(forKey: "にa"),
            drill3Attempts: defaults.integer(forKey: "さんa"),
            legacyFourthAttempts: defaults.integer(forKey: "よんa"),
            exchangeTickets: defaults.integer(forKey: "t"),
            lessonMode: defaults.integer(forKey: "一斉学習"),
            lessonStarted: defaults.integer(forKey: "授業を開始"),
            homeworkA: defaults.integer(forKey: "課題いち"),
            homeworkB: defaults.integer(forKey: "課題に"),
            homeworkC: defaults.integer(forKey: "課題さん"),
            homeworkD: defaults.integer(forKey: "課題よん"),
            homeworkScoreA: defaults.integer(forKey: "宿題成績a"),
            homeworkScoreB: defaults.integer(forKey: "宿題成績b"),
            homeworkScoreC: defaults.integer(forKey: "宿題成績c"),
            homeworkScoreD: defaults.integer(forKey: "宿題成績d"),
            selfIntroduction: defaults.string(forKey: "自分") ?? "",
            teacherName: defaults.string(forKey: "先生") ?? "",
            memo: defaults.string(forKey: "メモ") ?? "",
            lessonMemo: defaults.string(forKey: "授業メモ") ?? "",
            distribution: defaults.string(forKey: "配布") ?? "",
            age: defaults.integer(forKey: "年齢")
        )

        let hasAnyLegacyValue =
            !snapshot.studentName.isEmpty ||
            snapshot.points > 0 ||
            snapshot.drill10Best > 0 ||
            snapshot.drill20Best > 0 ||
            snapshot.drill3Best > 0 ||
            snapshot.legacyFourthBest > 0 ||
            snapshot.drill10Attempts > 0 ||
            snapshot.drill20Attempts > 0 ||
            snapshot.drill3Attempts > 0 ||
            snapshot.legacyFourthAttempts > 0 ||
            snapshot.exchangeTickets > 0 ||
            snapshot.lessonMode > 0 ||
            snapshot.lessonStarted > 0 ||
            !snapshot.selfIntroduction.isEmpty ||
            !snapshot.teacherName.isEmpty ||
            !snapshot.memo.isEmpty ||
            !snapshot.lessonMemo.isEmpty ||
            !snapshot.distribution.isEmpty ||
            snapshot.age > 0

        return hasAnyLegacyValue ? snapshot : nil
    }

    static func export(snapshot: Snapshot, defaults: UserDefaults = .standard) {
        defaults.set(snapshot.studentName, forKey: "なまえ")
        defaults.set(snapshot.points, forKey: "ポイント")
        defaults.set(snapshot.drill10Best, forKey: "10")
        defaults.set(snapshot.drill20Best, forKey: "20")
        defaults.set(snapshot.drill3Best, forKey: "20+")
        defaults.set(snapshot.legacyFourthBest, forKey: "20++")
        defaults.set(snapshot.drill10Attempts, forKey: "いちa")
        defaults.set(snapshot.drill20Attempts, forKey: "にa")
        defaults.set(snapshot.drill3Attempts, forKey: "さんa")
        defaults.set(snapshot.legacyFourthAttempts, forKey: "よんa")
        defaults.set(snapshot.exchangeTickets, forKey: "t")
        defaults.set(snapshot.lessonMode, forKey: "一斉学習")
        defaults.set(snapshot.lessonStarted, forKey: "授業を開始")
        defaults.set(snapshot.homeworkA, forKey: "課題いち")
        defaults.set(snapshot.homeworkB, forKey: "課題に")
        defaults.set(snapshot.homeworkC, forKey: "課題さん")
        defaults.set(snapshot.homeworkD, forKey: "課題よん")
        defaults.set(snapshot.homeworkScoreA, forKey: "宿題成績a")
        defaults.set(snapshot.homeworkScoreB, forKey: "宿題成績b")
        defaults.set(snapshot.homeworkScoreC, forKey: "宿題成績c")
        defaults.set(snapshot.homeworkScoreD, forKey: "宿題成績d")
        defaults.set(snapshot.selfIntroduction, forKey: "自分")
        defaults.set(snapshot.teacherName, forKey: "先生")
        defaults.set(snapshot.memo, forKey: "メモ")
        defaults.set(snapshot.lessonMemo, forKey: "授業メモ")
        defaults.set(snapshot.distribution, forKey: "配布")
        defaults.set(snapshot.age, forKey: "年齢")
    }
}
