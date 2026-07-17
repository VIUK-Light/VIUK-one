/*
仕様:
- 役割: 学習センターのモデル、教材パック、問題データ、学習UIをまとめて提供する。
- 主な型: 学習用 `SwiftData` モデル群、教材DTO群、`LearningContentCenterView`.
- 編集ポイント: 教材データ、問題形式、学習センターUI、保存モデルを変えるときに触る。
*/
import SwiftUI
import SwiftData
#if os(macOS)
import AppKit
#endif

enum LearningQuestionKind: String, Codable, CaseIterable {
    case mcqSingle = "mcq_single"
    case mcqMulti = "mcq_multi"
    case fillBlank = "fill_blank"
    case shortAnswer = "short_answer"
    case essay
}

enum LearningPackFormat: String, Codable, CaseIterable, Identifiable {
    case jsonSingle = "json_single"
    case zipBundle = "zip_bundle"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .jsonSingle:
            return "JSON"
        case .zipBundle:
            return "ZIP"
        }
    }
}

struct LearningContentPackDTO: Codable {
    let packId: String
    let version: Int
    let title: String
    let locale: String?
    let createdAt: String?
    let createdBy: String?
    let subjects: [LearningSubjectDTO]
}

struct LearningSubjectDTO: Codable {
    let subjectId: String
    let name: String
    let units: [LearningUnitDTO]
}

struct LearningUnitDTO: Codable {
    let unitId: String
    let name: String
    let grade: String?
    let questions: [LearningQuestionDTO]
}

struct LearningQuestionDTO: Codable {
    let questionId: String
    let type: LearningQuestionKind
    let stem: String?
    let explanation: String?
    let tags: [String]?
    let difficulty: Int?
    let source: LearningQuestionSourceDTO?
    let choices: [String]?
    let answerIndex: Int?
    let answerIndices: [Int]?
    let stemTemplate: String?
    let blanks: [LearningBlankDTO]?
    let accept: [String]?
    let normalize: LearningNormalizeRuleDTO?
    let constraints: LearningEssayConstraintDTO?
    let maxScore: Int?
    let rubric: [LearningRubricDTO]?
    let modelAnswer: String?
}

struct LearningQuestionSourceDTO: Codable {
    let generatedBy: String?
    let model: String?
    let promptHint: String?
}

struct LearningBlankDTO: Codable {
    let blankId: String
    let accept: [String]
    let normalize: LearningNormalizeRuleDTO?
}

struct LearningNormalizeRuleDTO: Codable {
    let ignoreSpaces: Bool?
    let caseInsensitive: Bool?
}

struct LearningEssayConstraintDTO: Codable {
    let minChars: Int?
    let maxChars: Int?
}

struct LearningRubricDTO: Codable, Equatable {
    let key: String
    let points: Int
}

struct LearningPackManifestDTO: Codable, Equatable {
    let packId: String
    let version: Int
    let title: String
    let locale: String?
    let createdAt: String?
    let createdBy: String?
    let subjectFiles: [String]
    let unitFiles: [String]
}

struct LearningSplitSubjectDTO: Codable, Equatable {
    let subjectId: String
    let name: String
    let unitFiles: [String]
}

struct LearningSplitUnitDTO: Codable {
    let unitId: String
    let subjectId: String
    let name: String
    let grade: String?
    let questions: [LearningQuestionDTO]
}

struct LearningImportIssue: Identifiable, Codable, Equatable {
    let id: String
    let path: String
    let reason: String

    init(path: String, reason: String) {
        self.id = "\(path)|\(reason)"
        self.path = path
        self.reason = reason
    }
}

struct LearningImportReport: Equatable {
    let sourceName: String
    let format: LearningPackFormat
    let packTitle: String
    let importedCount: Int
    let updatedCount: Int
    let skippedCount: Int
    let issues: [LearningImportIssue]
    let isReadyForImport: Bool
}

struct LearningImportSummary {
    let packTitle: String
    let subjects: Int
    let units: Int
    let questions: Int
    let updatedQuestions: Int
    let importedQuestions: Int
}

struct LearningPreparedPackDefinition: Identifiable {
    let id: String
    let contentPackId: String
    let title: String
    let subtitle: String
    let format: LearningPackFormat
    let jsonData: Data?
    let manifest: LearningPackManifestDTO?
    let splitSubjectFiles: [String: Data]
    let splitUnitFiles: [String: Data]
}

enum LearningImportError: LocalizedError {
    case invalidUTF8
    case brokenJSON
    case validationFailed(LearningImportReport)
    case zipPreparationOnly

    var errorDescription: String? {
        switch self {
        case .invalidUTF8:
            return "教材をUTF-8として読み込めませんでした。"
        case .brokenJSON:
            return "教材JSONの形式が壊れています。"
        case .validationFailed(let report):
            if report.issues.isEmpty {
                return "教材の検証に失敗しました。"
            }
            return report.issues.map { "\($0.path): \($0.reason)" }.joined(separator: "\n")
        case .zipPreparationOnly:
            return "ZIP教材パックは設計準備まで実装済みです。現時点では組み込み教材のみ読み込みます。"
        }
    }
}

protocol LearningSecureStore {
    func load(key: String) -> String?
    @discardableResult func save(key: String, value: String) -> Bool
    @discardableResult func delete(key: String) -> Bool
}

struct LearningKeychainSecureStore: LearningSecureStore {
    func load(key: String) -> String? {
        KeychainManager.shared.load(key: key)
    }

    @discardableResult
    func save(key: String, value: String) -> Bool {
        KeychainManager.shared.save(key: key, value: value)
    }

    @discardableResult
    func delete(key: String) -> Bool {
        KeychainManager.shared.delete(key: key)
    }
}

struct LearningTeacherAccessController {
    private let pinKey: String
    private let nameKey: String
    private let secureStore: any LearningSecureStore
    private let defaults: UserDefaults

    init(
        pinKey: String = "learningTeacherPIN",
        nameKey: String = "learningTeacherName",
        secureStore: any LearningSecureStore = LearningKeychainSecureStore(),
        defaults: UserDefaults = .standard
    ) {
        self.pinKey = pinKey
        self.nameKey = nameKey
        self.secureStore = secureStore
        self.defaults = defaults
    }

    func currentPIN() -> String? {
        secureStore.load(key: pinKey)
    }

    func hasPIN() -> Bool {
        currentPIN()?.isEmpty == false
    }

    func verify(pin: String) -> Bool {
        currentPIN() == pin
    }

    @discardableResult
    func savePIN(_ pin: String) -> Bool {
        secureStore.save(key: pinKey, value: pin)
    }

    @discardableResult
    func removePIN() -> Bool {
        secureStore.delete(key: pinKey)
    }

    func currentTeacherName() -> String {
        let value = defaults.string(forKey: nameKey)?.trimmingCharacters(in: .whitespacesAndNewlines)
        return (value?.isEmpty == false ? value : nil) ?? "Teacher"
    }

    func saveTeacherName(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        defaults.set(trimmed.isEmpty ? "Teacher" : trimmed, forKey: nameKey)
    }
}

enum LearningImportService {
    static func preparedPacks() -> [LearningPreparedPackDefinition] {
        [
            LearningPreparedPackDefinition(
                id: "builtin-elementary-lower",
                contentPackId: "builtin-elementary-lower",
                title: "小1・小2 ベーシック",
                subtitle: "算数・国語の土台を固める低学年パック",
                format: .jsonSingle,
                jsonData: Data(builtInPackJSON.utf8),
                manifest: nil,
                splitSubjectFiles: [:],
                splitUnitFiles: [:]
            ),
            LearningPreparedPackDefinition(
                id: "builtin-elementary-middle",
                contentPackId: "builtin-elementary-middle",
                title: "小3・小4 スタンダード",
                subtitle: "算数・国語・理科・社会を学べる中学年パック",
                format: .jsonSingle,
                jsonData: Data(builtInMiddleElementaryPackJSON.utf8),
                manifest: nil,
                splitSubjectFiles: [:],
                splitUnitFiles: [:]
            ),
            LearningPreparedPackDefinition(
                id: "builtin-elementary-upper",
                contentPackId: "builtin-elementary-upper",
                title: "小5・小6 チャレンジ",
                subtitle: "発展的な読解と理社を含む高学年パック",
                format: .jsonSingle,
                jsonData: Data(builtInUpperElementaryPackJSON.utf8),
                manifest: nil,
                splitSubjectFiles: [:],
                splitUnitFiles: [:]
            ),
            LearningPreparedPackDefinition(
                id: "builtin-zip-bundle",
                contentPackId: "pack-zip-elementary",
                title: "分割教材パック: 小学生算数",
                subtitle: "たし算・分数の単元を分割データで読み込みます",
                format: .zipBundle,
                jsonData: nil,
                manifest: LearningPackManifestDTO(
                    packId: "pack-zip-elementary",
                    version: 1,
                    title: "小学生算数 分割パック",
                    locale: "ja-JP",
                    createdAt: "2026-03-02T00:00:00Z",
                    createdBy: AppBrand.displayName,
                    subjectFiles: ["subjects/math.json"],
                    unitFiles: ["units/math-add-01.json", "units/math-frac-01.json"]
                ),
                splitSubjectFiles: [
                    "subjects/math.json": Data(builtInZipSubjectJSON.utf8)
                ],
                splitUnitFiles: [
                    "units/math-add-01.json": Data(builtInZipUnitQuadraticJSON.utf8),
                    "units/math-frac-01.json": Data(builtInZipUnitFunctionJSON.utf8)
                ]
            )
        ]
    }

    static func decodePack(from data: Data) throws -> LearningContentPackDTO {
        let sanitizedData = stripUTF8BOM(from: data)
        guard let text = String(data: sanitizedData, encoding: .utf8) else {
            throw LearningImportError.invalidUTF8
        }
        guard let jsonData = text.data(using: .utf8) else {
            throw LearningImportError.invalidUTF8
        }
        do {
            return try JSONDecoder().decode(LearningContentPackDTO.self, from: jsonData)
        } catch {
            throw LearningImportError.brokenJSON
        }
    }

    static func validate(_ pack: LearningContentPackDTO) -> [String] {
        validateReport(pack).issues.map { "\($0.path): \($0.reason)" }
    }

    static func validateReport(
        _ pack: LearningContentPackDTO,
        sourceName: String = "content_pack.json",
        format: LearningPackFormat = .jsonSingle
    ) -> LearningImportReport {
        var issues: [LearningImportIssue] = []
        var seenQuestionIDs = Set<String>()
        var importedCount = 0

        if pack.packId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            issues.append(.init(path: "packId", reason: "空です"))
        }
        if pack.version <= 0 {
            issues.append(.init(path: "version", reason: "1以上が必要です"))
        }
        if pack.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            issues.append(.init(path: "title", reason: "空です"))
        }
        if pack.subjects.isEmpty {
            issues.append(.init(path: "subjects", reason: "1件以上必要です"))
        }

        for (subjectIndex, subject) in pack.subjects.enumerated() {
            let subjectPath = "subjects[\(subjectIndex)]"
            if subject.subjectId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                issues.append(.init(path: "\(subjectPath).subjectId", reason: "空です"))
            }
            if subject.units.isEmpty {
                issues.append(.init(path: "\(subjectPath).units", reason: "1件以上必要です"))
            }

            for (unitIndex, unit) in subject.units.enumerated() {
                let unitPath = "\(subjectPath).units[\(unitIndex)]"
                if unit.unitId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    issues.append(.init(path: "\(unitPath).unitId", reason: "空です"))
                }

                for (questionIndex, question) in unit.questions.enumerated() {
                    let questionPath = "\(unitPath).questions[\(questionIndex)]"
                    if question.questionId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        issues.append(.init(path: "\(questionPath).questionId", reason: "空です"))
                    } else if seenQuestionIDs.contains(question.questionId) {
                        issues.append(.init(path: "\(questionPath).questionId", reason: "questionId が重複しています"))
                    } else {
                        seenQuestionIDs.insert(question.questionId)
                    }

                    issues.append(contentsOf: validateQuestion(question, path: questionPath))
                    importedCount += 1
                }
            }
        }

        return LearningImportReport(
            sourceName: sourceName,
            format: format,
            packTitle: pack.title,
            importedCount: importedCount,
            updatedCount: 0,
            skippedCount: issues.isEmpty ? 0 : importedCount,
            issues: issues,
            isReadyForImport: issues.isEmpty
        )
    }

    static func importPreparedPack(_ pack: LearningPreparedPackDefinition, into context: ModelContext) throws -> LearningImportReport {
        switch pack.format {
        case .jsonSingle:
            guard let jsonData = pack.jsonData else {
                let report = LearningImportReport(
                    sourceName: pack.title,
                    format: .jsonSingle,
                    packTitle: pack.title,
                    importedCount: 0,
                    updatedCount: 0,
                    skippedCount: 0,
                    issues: [.init(path: "jsonData", reason: "教材データがありません")],
                    isReadyForImport: false
                )
                throw LearningImportError.validationFailed(report)
            }
            let dto = try decodePack(from: jsonData)
            let preview = validateReport(dto, sourceName: pack.title, format: .jsonSingle)
            guard preview.isReadyForImport else {
                throw LearningImportError.validationFailed(preview)
            }
            let summary = try importPack(dto, into: context)
            return LearningImportReport(
                sourceName: pack.title,
                format: .jsonSingle,
                packTitle: summary.packTitle,
                importedCount: summary.importedQuestions,
                updatedCount: summary.updatedQuestions,
                skippedCount: 0,
                issues: [],
                isReadyForImport: true
            )
        case .zipBundle:
            guard let manifest = pack.manifest else {
                let report = LearningImportReport(
                    sourceName: pack.title,
                    format: .zipBundle,
                    packTitle: pack.title,
                    importedCount: 0,
                    updatedCount: 0,
                    skippedCount: 0,
                    issues: [.init(path: "manifest.json", reason: "manifest がありません")],
                    isReadyForImport: false
                )
                throw LearningImportError.validationFailed(report)
            }
            let dto = try decodeZipBundle(
                manifest: manifest,
                subjectFiles: pack.splitSubjectFiles,
                unitFiles: pack.splitUnitFiles
            )
            let preview = validateReport(dto, sourceName: pack.title, format: .zipBundle)
            guard preview.isReadyForImport else {
                throw LearningImportError.validationFailed(preview)
            }
            let summary = try importPack(dto, into: context)
            return LearningImportReport(
                sourceName: pack.title,
                format: .zipBundle,
                packTitle: summary.packTitle,
                importedCount: summary.importedQuestions,
                updatedCount: summary.updatedQuestions,
                skippedCount: 0,
                issues: [],
                isReadyForImport: true
            )
        }
    }

    static func decodeZipBundle(
        manifest: LearningPackManifestDTO,
        subjectFiles: [String: Data],
        unitFiles: [String: Data]
    ) throws -> LearningContentPackDTO {
        let decoder = JSONDecoder()
        var issues: [LearningImportIssue] = []
        var splitSubjects: [LearningSplitSubjectDTO] = []

        for path in manifest.subjectFiles {
            guard let data = subjectFiles[path] else {
                issues.append(.init(path: path, reason: "subject ファイルが見つかりません"))
                continue
            }
            do {
                splitSubjects.append(try decoder.decode(LearningSplitSubjectDTO.self, from: stripUTF8BOM(from: data)))
            } catch {
                issues.append(.init(path: path, reason: "subject JSON を読めません"))
            }
        }

        var splitUnits: [String: LearningSplitUnitDTO] = [:]
        for path in manifest.unitFiles {
            guard let data = unitFiles[path] else {
                issues.append(.init(path: path, reason: "unit ファイルが見つかりません"))
                continue
            }
            do {
                let unit = try decoder.decode(LearningSplitUnitDTO.self, from: stripUTF8BOM(from: data))
                splitUnits[path] = unit
            } catch {
                issues.append(.init(path: path, reason: "unit JSON を読めません"))
            }
        }

        if !issues.isEmpty {
            let report = LearningImportReport(
                sourceName: "content_pack.zip",
                format: .zipBundle,
                packTitle: manifest.title,
                importedCount: 0,
                updatedCount: 0,
                skippedCount: 0,
                issues: issues,
                isReadyForImport: false
            )
            throw LearningImportError.validationFailed(report)
        }

        let subjects = splitSubjects.map { subject in
            LearningSubjectDTO(
                subjectId: subject.subjectId,
                name: subject.name,
                units: subject.unitFiles.compactMap { splitUnits[$0] }.map { unit in
                    LearningUnitDTO(
                        unitId: unit.unitId,
                        name: unit.name,
                        grade: unit.grade,
                        questions: unit.questions
                    )
                }
            )
        }

        return LearningContentPackDTO(
            packId: manifest.packId,
            version: manifest.version,
            title: manifest.title,
            locale: manifest.locale,
            createdAt: manifest.createdAt,
            createdBy: manifest.createdBy,
            subjects: subjects
        )
    }

    static func importPack(_ pack: LearningContentPackDTO, into context: ModelContext) throws -> LearningImportSummary {
        let preview = validateReport(pack)
        guard preview.isReadyForImport else {
            throw LearningImportError.validationFailed(preview)
        }

        let packModel = fetchPack(pack.packId, context: context) ?? LearningContentPackModel(
            packId: pack.packId,
            version: pack.version,
            title: pack.title,
            locale: pack.locale ?? "ja-JP",
            importedAt: Date(),
            createdAt: parseDate(pack.createdAt),
            createdBy: pack.createdBy
        )
        packModel.version = pack.version
        packModel.title = pack.title
        packModel.locale = pack.locale ?? "ja-JP"
        packModel.importedAt = Date()
        packModel.createdAt = parseDate(pack.createdAt)
        packModel.createdBy = pack.createdBy
        context.insert(packModel)

        var subjectCount = 0
        var unitCount = 0
        var questionCount = 0
        var updatedQuestions = 0
        var importedQuestions = 0

        for subject in pack.subjects {
            subjectCount += 1
            let subjectModel = fetchSubject(subject.subjectId, packId: pack.packId, context: context) ?? LearningSubjectModel(
                subjectId: subject.subjectId,
                packId: pack.packId,
                name: subject.name
            )
            subjectModel.name = subject.name
            context.insert(subjectModel)

            for unit in subject.units {
                unitCount += 1
                let unitModel = fetchUnit(unit.unitId, subjectId: subject.subjectId, context: context) ?? LearningUnitModel(
                    unitId: unit.unitId,
                    subjectId: subject.subjectId,
                    name: unit.name,
                    grade: unit.grade
                )
                unitModel.name = unit.name
                unitModel.grade = unit.grade
                context.insert(unitModel)

                for (index, question) in unit.questions.enumerated() {
                    questionCount += 1
                    let payload = try JSONEncoder().encode(question)
                    let existing = fetchQuestion(question.questionId, context: context)
                    let model = existing ?? LearningQuestionModel(
                        questionId: question.questionId,
                        unitId: unit.unitId,
                        type: question.type.rawValue,
                        stem: question.stem ?? question.stemTemplate ?? "",
                        tagsJoined: (question.tags ?? []).joined(separator: "|"),
                        difficulty: question.difficulty,
                        payloadJSON: payload,
                        sortIndex: index
                    )
                    if existing == nil {
                        importedQuestions += 1
                    } else {
                        updatedQuestions += 1
                    }
                    model.unitId = unit.unitId
                    model.type = question.type.rawValue
                    model.stem = question.stem ?? question.stemTemplate ?? ""
                    model.tagsJoined = (question.tags ?? []).joined(separator: "|")
                    model.difficulty = question.difficulty
                    model.payloadJSON = payload
                    model.sortIndex = index
                    context.insert(model)
                }
            }
        }

        try context.save()
        return LearningImportSummary(
            packTitle: pack.title,
            subjects: subjectCount,
            units: unitCount,
            questions: questionCount,
            updatedQuestions: updatedQuestions,
            importedQuestions: importedQuestions
        )
    }

    private static func validateQuestion(_ question: LearningQuestionDTO, path: String) -> [LearningImportIssue] {
        var issues: [LearningImportIssue] = []

        switch question.type {
        case .mcqSingle:
            guard let choices = question.choices, choices.count >= 2 else {
                return [.init(path: "\(path).choices", reason: "mcq_single は2件以上必要です")]
            }
            guard let answerIndex = question.answerIndex, choices.indices.contains(answerIndex) else {
                return [.init(path: "\(path).answerIndex", reason: "範囲外です")]
            }
        case .mcqMulti:
            guard let choices = question.choices, choices.count >= 2 else {
                return [.init(path: "\(path).choices", reason: "mcq_multi は2件以上必要です")]
            }
            guard let answerIndices = question.answerIndices, !answerIndices.isEmpty else {
                return [.init(path: "\(path).answerIndices", reason: "1件以上必要です")]
            }
            if answerIndices.contains(where: { !choices.indices.contains($0) }) {
                issues.append(.init(path: "\(path).answerIndices", reason: "範囲外の値があります"))
            }
        case .fillBlank:
            guard let stemTemplate = question.stemTemplate, let blanks = question.blanks, !blanks.isEmpty else {
                return [.init(path: path, reason: "fill_blank の stemTemplate または blanks が不足しています")]
            }
            let placeholders = Set(matches(for: #"\{([^\}]+)\}"#, in: stemTemplate))
            let blankIDs = Set(blanks.map(\.blankId))
            if placeholders != blankIDs {
                issues.append(.init(path: "\(path).blanks", reason: "blankId が stemTemplate と一致しません"))
            }
            if blanks.contains(where: { $0.accept.isEmpty }) {
                issues.append(.init(path: "\(path).blanks.accept", reason: "1件以上必要です"))
            }
        case .shortAnswer:
            if (question.accept ?? []).isEmpty {
                issues.append(.init(path: "\(path).accept", reason: "1件以上必要です"))
            }
        case .essay:
            let minChars = question.constraints?.minChars ?? 0
            let maxChars = question.constraints?.maxChars ?? Int.max
            if minChars > maxChars {
                issues.append(.init(path: "\(path).constraints", reason: "minChars が maxChars を超えています"))
            }
            let rubricTotal = (question.rubric ?? []).reduce(0) { $0 + $1.points }
            if let maxScore = question.maxScore, rubricTotal != maxScore {
                issues.append(.init(path: "\(path).rubric", reason: "rubric 合計と maxScore が一致しません"))
            }
        }

        return issues
    }

    private static func stripUTF8BOM(from data: Data) -> Data {
        let bom = Data([0xEF, 0xBB, 0xBF])
        if data.starts(with: bom) {
            return data.dropFirst(3)
        }
        return data
    }

    private static func parseDate(_ text: String?) -> Date? {
        guard let text, !text.isEmpty else { return nil }
        return ISO8601DateFormatter().date(from: text)
    }

    private static func matches(for pattern: String, in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, range: range).compactMap { match in
            guard match.numberOfRanges > 1, let capture = Range(match.range(at: 1), in: text) else { return nil }
            return String(text[capture])
        }
    }

    private static func fetchPack(_ packId: String, context: ModelContext) -> LearningContentPackModel? {
        let descriptor = FetchDescriptor<LearningContentPackModel>(predicate: #Predicate { $0.packId == packId })
        return try? context.fetch(descriptor).first
    }

    private static func fetchSubject(_ subjectId: String, packId: String, context: ModelContext) -> LearningSubjectModel? {
        let descriptor = FetchDescriptor<LearningSubjectModel>(predicate: #Predicate { $0.subjectId == subjectId && $0.packId == packId })
        return try? context.fetch(descriptor).first
    }

    private static func fetchUnit(_ unitId: String, subjectId: String, context: ModelContext) -> LearningUnitModel? {
        let descriptor = FetchDescriptor<LearningUnitModel>(predicate: #Predicate { $0.unitId == unitId && $0.subjectId == subjectId })
        return try? context.fetch(descriptor).first
    }

    private static func fetchQuestion(_ questionId: String, context: ModelContext) -> LearningQuestionModel? {
        let descriptor = FetchDescriptor<LearningQuestionModel>(predicate: #Predicate { $0.questionId == questionId })
        return try? context.fetch(descriptor).first
    }
}

@Model
final class LearningContentPackModel {
    @Attribute(.unique) var packId: String
    var version: Int
    var title: String
    var locale: String
    var importedAt: Date
    var createdAt: Date?
    var createdBy: String?

    init(packId: String, version: Int, title: String, locale: String, importedAt: Date, createdAt: Date?, createdBy: String?) {
        self.packId = packId
        self.version = version
        self.title = title
        self.locale = locale
        self.importedAt = importedAt
        self.createdAt = createdAt
        self.createdBy = createdBy
    }
}

@Model
final class LearningSubjectModel {
    var subjectId: String
    var packId: String
    var name: String

    init(subjectId: String, packId: String, name: String) {
        self.subjectId = subjectId
        self.packId = packId
        self.name = name
    }
}

@Model
final class LearningUnitModel {
    var unitId: String
    var subjectId: String
    var name: String
    var grade: String?

    init(unitId: String, subjectId: String, name: String, grade: String?) {
        self.unitId = unitId
        self.subjectId = subjectId
        self.name = name
        self.grade = grade
    }
}

@Model
final class LearningQuestionModel {
    @Attribute(.unique) var questionId: String
    var unitId: String
    var type: String
    var stem: String
    var tagsJoined: String
    var difficulty: Int?
    var payloadJSON: Data
    var sortIndex: Int

    init(questionId: String, unitId: String, type: String, stem: String, tagsJoined: String, difficulty: Int?, payloadJSON: Data, sortIndex: Int) {
        self.questionId = questionId
        self.unitId = unitId
        self.type = type
        self.stem = stem
        self.tagsJoined = tagsJoined
        self.difficulty = difficulty
        self.payloadJSON = payloadJSON
        self.sortIndex = sortIndex
    }
}

@Model
final class LearningAttemptModel {
    @Attribute(.unique) var attemptId: String
    var questionId: String
    var mode: String
    var answerText: String?
    var selectedIndicesBlob: Data?
    var isAutoCorrect: Bool
    var isCorrect: Bool?
    var selfScore: Int?
    var timeSpentMs: Int
    var createdAt: Date
    var status: String
    var submittedAt: Date?
    var studentId: String
    var teacherScore: Int?
    var teacherMaxScore: Int?
    var teacherComment: String?
    var gradedAt: Date?
    var gradedBy: String?

    init(
        attemptId: String = UUID().uuidString,
        questionId: String,
        mode: String,
        answerText: String?,
        selectedIndicesBlob: Data?,
        isAutoCorrect: Bool,
        isCorrect: Bool?,
        selfScore: Int?,
        timeSpentMs: Int,
        createdAt: Date,
        status: String,
        submittedAt: Date?,
        studentId: String,
        teacherScore: Int?,
        teacherMaxScore: Int?,
        teacherComment: String?,
        gradedAt: Date?,
        gradedBy: String?
    ) {
        self.attemptId = attemptId
        self.questionId = questionId
        self.mode = mode
        self.answerText = answerText
        self.selectedIndicesBlob = selectedIndicesBlob
        self.isAutoCorrect = isAutoCorrect
        self.isCorrect = isCorrect
        self.selfScore = selfScore
        self.timeSpentMs = timeSpentMs
        self.createdAt = createdAt
        self.status = status
        self.submittedAt = submittedAt
        self.studentId = studentId
        self.teacherScore = teacherScore
        self.teacherMaxScore = teacherMaxScore
        self.teacherComment = teacherComment
        self.gradedAt = gradedAt
        self.gradedBy = gradedBy
    }
}

@Model
final class LearningRubricScoreModel {
    var attemptId: String
    var rubricKey: String
    var score: Int
    var maxScore: Int
    var comment: String?

    init(attemptId: String, rubricKey: String, score: Int, maxScore: Int, comment: String?) {
        self.attemptId = attemptId
        self.rubricKey = rubricKey
        self.score = score
        self.maxScore = maxScore
        self.comment = comment
    }
}

@Model
final class LearningReviewItemModel {
    var questionId: String
    var dueAt: Date
    var intervalDays: Int
    var ease: Double
    var lapseCount: Int
    var lastResult: Bool?

    init(questionId: String, dueAt: Date, intervalDays: Int, ease: Double, lapseCount: Int, lastResult: Bool?) {
        self.questionId = questionId
        self.dueAt = dueAt
        self.intervalDays = intervalDays
        self.ease = ease
        self.lapseCount = lapseCount
        self.lastResult = lastResult
    }
}

struct LearningTeacherSettingsSection: View {
    private let accessController: LearningTeacherAccessController
    private let showsInboxButton: Bool
    private let onOpenInbox: (() -> Void)?
    @State private var teacherName: String
    @State private var currentPIN = ""
    @State private var newPIN = ""
    @State private var statusMessage: String?

    init(
        accessController: LearningTeacherAccessController = LearningTeacherAccessController(),
        showsInboxButton: Bool = true,
        onOpenInbox: (() -> Void)? = nil
    ) {
        self.accessController = accessController
        self.showsInboxButton = showsInboxButton
        self.onOpenInbox = onOpenInbox
        _teacherName = State(initialValue: accessController.currentTeacherName())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("先生モード")
                        .font(.system(size: 20, weight: .bold))
                    Text("PINはKeychain優先で保持し、採点導線をここにまとめます。")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                Spacer()
                if showsInboxButton {
                    Button("提出一覧を開く") {
                        onOpenInbox?()
                    }
                    .buttonStyle(.borderedProminent)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("先生名")
                    .font(.system(size: 14, weight: .semibold))
                TextField("Teacher", text: $teacherName)
                    .textFieldStyle(.roundedBorder)
                Button("先生名を保存") {
                    accessController.saveTeacherName(teacherName)
                    teacherName = accessController.currentTeacherName()
                    statusMessage = "先生名を保存しました。"
                }
                .buttonStyle(.bordered)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(accessController.hasPIN() ? "PIN変更" : "PIN設定")
                    .font(.system(size: 14, weight: .semibold))
                if accessController.hasPIN() {
                    SecureField("現在のPIN", text: $currentPIN)
                        .textFieldStyle(.roundedBorder)
                }
                SecureField("新しい4桁PIN", text: $newPIN)
                    .textFieldStyle(.roundedBorder)

                HStack(spacing: 10) {
                    Button(accessController.hasPIN() ? "PINを変更" : "PINを設定") {
                        savePIN()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(newPIN.count < 4)

                    if accessController.hasPIN() {
                        Button("PINを解除", role: .destructive) {
                            removePIN()
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }

            if let statusMessage {
                Text(statusMessage)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
            }
        }
    }

    private func savePIN() {
        if accessController.hasPIN(), !accessController.verify(pin: currentPIN) {
            statusMessage = "現在のPINが一致しません。"
            return
        }
        guard accessController.savePIN(newPIN) else {
            statusMessage = "PINの保存に失敗しました。"
            return
        }
        currentPIN = ""
        newPIN = ""
        statusMessage = "PINを保存しました。"
    }

    private func removePIN() {
        if !currentPIN.isEmpty, !accessController.verify(pin: currentPIN) {
            statusMessage = "現在のPINが一致しません。"
            return
        }
        if accessController.removePIN() {
            currentPIN = ""
            newPIN = ""
            statusMessage = "PINを解除しました。"
        } else {
            statusMessage = "PIN解除に失敗しました。"
        }
    }
}

struct LearningTeacherModeView: View {
    @State private var selectedPane: TeacherPane = .inbox
    @State private var isAuthenticated = false
    @State private var pinInput = ""
    @State private var accessError: String?

    private let accessController = LearningTeacherAccessController()

    private enum TeacherPane: String, CaseIterable, Identifiable {
        case inbox = "提出一覧"
        case analytics = "分析"
        case settings = "設定"

        var id: String { rawValue }
    }

    var body: some View {
        Group {
            #if os(macOS)
            HSplitView {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("先生モード")
                            .font(.system(size: 26, weight: .bold))
                        Text("採点・分析・設定をこの画面で管理します。")
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)

                        Picker("表示", selection: $selectedPane) {
                            ForEach(TeacherPane.allCases) { pane in
                                Text(pane.rawValue).tag(pane)
                            }
                        }
                        .pickerStyle(.segmented)

                        LearningTeacherSettingsSection(
                            showsInboxButton: selectedPane != .inbox,
                            onOpenInbox: { selectedPane = .inbox }
                        )
                    }
                    .padding(20)
                }
                .frame(minWidth: 300, idealWidth: 320)
                .background(Color.appCardBackground)

                Group {
                    if isAuthenticated || !accessController.hasPIN() {
                        if selectedPane == .inbox {
                            NavigationStack {
                                LearningTeacherInboxView(teacherName: accessController.currentTeacherName())
                            }
                        } else if selectedPane == .analytics {
                            LearningTeacherAnalyticsView()
                        } else {
                            teacherModeGuide
                        }
                    } else {
                        teacherLockScreen
                    }
                }
                .frame(minWidth: 620, idealWidth: 760)
            }
            #else
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("先生モード")
                        .font(.system(size: 26, weight: .bold))
                    Text("採点・分析・設定をこの画面で管理します。")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)

                    Picker("表示", selection: $selectedPane) {
                        ForEach(TeacherPane.allCases) { pane in
                            Text(pane.rawValue).tag(pane)
                        }
                    }
                    .pickerStyle(.segmented)

                    LearningTeacherSettingsSection(
                        showsInboxButton: selectedPane != .inbox,
                        onOpenInbox: { selectedPane = .inbox }
                    )
                    .padding(.bottom, 8)

                    Group {
                        if isAuthenticated || !accessController.hasPIN() {
                            if selectedPane == .inbox {
                                NavigationStack {
                                    LearningTeacherInboxView(teacherName: accessController.currentTeacherName())
                                }
                            } else if selectedPane == .analytics {
                                LearningTeacherAnalyticsView()
                            } else {
                                teacherModeGuide
                            }
                        } else {
                            teacherLockScreen
                        }
                    }
                }
                .padding(16)
            }
            #endif
        }
        .background(
            LinearGradient(
                colors: [Color(red: 0.96, green: 0.98, blue: 1.0), Color(red: 0.95, green: 0.97, blue: 0.94)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }

    private var teacherLockScreen: some View {
        VStack(spacing: 18) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 56))
                .foregroundColor(.blue)
            Text("先生モードを開くにはPINが必要です")
                .font(.system(size: 22, weight: .bold))
            SecureField("PINを入力", text: $pinInput)
                .textFieldStyle(.roundedBorder)
                .frame(width: 220)
            Button("認証する") {
                guard accessController.verify(pin: pinInput) else {
                    accessError = "PINが一致しません。"
                    return
                }
                isAuthenticated = true
                pinInput = ""
                accessError = nil
            }
            .buttonStyle(.borderedProminent)
            if let accessError {
                Text(accessError)
                    .font(.system(size: 12))
                    .foregroundColor(.red)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var teacherModeGuide: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("設定を確認")
                .font(.system(size: 24, weight: .bold))
            Text("左側で先生名やPINを更新できます。提出一覧へ切り替えると採点ワークスペースを開きます。")
                .font(.system(size: 14))
                .foregroundColor(.secondary)
            Spacer()
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct LearningContentCenterView: View {
    private enum UnitScreenMode {
        case overview
        case session
        case result
    }

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \LearningContentPackModel.importedAt, order: .reverse) private var packs: [LearningContentPackModel]
    @Query(sort: \LearningSubjectModel.name) private var subjects: [LearningSubjectModel]
    @Query(sort: \LearningUnitModel.name) private var units: [LearningUnitModel]
    @Query(sort: \LearningQuestionModel.sortIndex) private var questions: [LearningQuestionModel]
    @Query(sort: \LearningAttemptModel.createdAt, order: .reverse) private var attempts: [LearningAttemptModel]
    @Query(sort: \LearningReviewItemModel.dueAt) private var reviewItems: [LearningReviewItemModel]

    @State private var selectedGrade: String?
    @State private var selectedSubjectId: String?
    @State private var selectedUnitId: String?
    @State private var selectedQuestionId: String?
    @State private var unitSearchText = ""
    @State private var selectedTagFilter = "すべて"
    @State private var selectedDifficultyFilter = "すべて"
    @State private var latestReport: LearningImportReport?
    @State private var importMessage: String?
    @State private var challengeQuestionIDs: [String] = []
    @State private var challengeStep = 0
    @State private var unitScreenMode: UnitScreenMode = .overview
    @State private var challengeResults: [String: Bool] = [:]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.95, green: 0.98, blue: 1.0), Color(red: 0.98, green: 0.99, blue: 0.95)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            currentStudentScreen
        }
        .navigationTitle("小学生まなび")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if selectedGrade != nil || selectedSubjectId != nil || selectedUnitId != nil {
                    Button("ホーム") {
                        returnToHome()
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .onAppear {
            if packs.isEmpty {
                prepareBuiltInContentIfNeeded()
            }
        }
        .onChange(of: selectedUnitId) { _, _ in
            selectedQuestionId = filteredQuestions.first?.questionId
        }
        .onChange(of: selectedTagFilter) { _, _ in
            selectedQuestionId = filteredQuestions.first?.questionId
        }
        .onChange(of: selectedDifficultyFilter) { _, _ in
            selectedQuestionId = filteredQuestions.first?.questionId
        }
    }

    @ViewBuilder
    private var currentStudentScreen: some View {
        if selectedGrade == nil {
            studentHomeView
        } else if selectedSubjectId == nil {
            gradeLearningView
        } else if selectedUnitId == nil {
            subjectLearningView
        } else {
            unitLearningDashboardView
        }
    }

    private var studentHomeView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("きょうの まなび")
                        .font(.system(size: 34, weight: .heavy))
                    Text("おすすめから そのまま 学びはじめよう。")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.secondary)

                    if let importMessage {
                        Text(importMessage)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.blue)
                    }
                }

                if let recommendedGrade {
                    Button {
                        openGrade(recommendedGrade)
                    } label: {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Label("いちばんおすすめ", systemImage: "sparkles")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(Color(red: 0.15, green: 0.42, blue: 0.86))
                                Spacer()
                                Image(systemName: "arrow.right.circle.fill")
                                    .font(.system(size: 22, weight: .bold))
                                    .foregroundColor(Color(red: 0.15, green: 0.42, blue: 0.86))
                            }
                            Text(recommendedGrade)
                                .font(.system(size: 28, weight: .heavy))
                                .foregroundColor(.primary)
                            Text(mistakeCount(for: recommendedGrade) > 0
                                 ? "まちがいが あったところから なおしていこう。"
                                 : "まだ といていない問題から すすめやすいよ。")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.secondary)
                            HStack(spacing: 8) {
                                badge(text: "\(subjectCount(for: recommendedGrade))教科", tint: .blue)
                                badge(text: "\(unitCount(for: recommendedGrade))単元", tint: .orange)
                                if mistakeCount(for: recommendedGrade) > 0 {
                                    badge(text: "まちがい \(mistakeCount(for: recommendedGrade))", tint: .pink)
                                }
                            }
                            Text("この学年ではじめる")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(
                                    Capsule()
                                        .fill(Color(red: 0.18, green: 0.47, blue: 0.95))
                                )
                        }
                        .padding(20)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            LinearGradient(
                                colors: [
                                    Color.appCardBackground.opacity(0.96),
                                    Color(red: 0.90, green: 0.95, blue: 1.0)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 24))
                    }
                    .buttonStyle(.plain)
                }

                VStack(alignment: .leading, spacing: 14) {
                    Text("学年を えらぶ")
                        .font(.system(size: 20, weight: .bold))
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                        ForEach(availableGrades, id: \.self) { grade in
                            Button {
                                openGrade(grade)
                            } label: {
                                VStack(alignment: .leading, spacing: 12) {
                                    HStack {
                                        Text(grade)
                                            .font(.system(size: 18, weight: .bold))
                                            .foregroundColor(.primary)
                                        Spacer()
                                        badge(text: "\(subjectCount(for: grade))教科", tint: .blue)
                                    }
                                    Text(gradeSummaryText(for: grade))
                                        .font(.system(size: 13))
                                        .foregroundColor(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    HStack(spacing: 8) {
                                        badge(text: "\(unitCount(for: grade))単元", tint: .orange)
                                        if mistakeCount(for: grade) > 0 {
                                            badge(text: "まちがい \(mistakeCount(for: grade))", tint: .pink)
                                        }
                                    }
                                    Spacer()
                                    HStack {
                                        Spacer()
                                        Text("この学年へ")
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundColor(Color(red: 0.17, green: 0.45, blue: 0.92))
                                    }
                                }
                                .padding(18)
                                .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
                                .background(Color.appCardBackground.opacity(0.94))
                                .clipShape(RoundedRectangle(cornerRadius: 22))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if !gradeAnalytics.isEmpty {
                    DisclosureGroup {
                        VStack(alignment: .leading, spacing: 14) {
                            ForEach(gradeAnalytics.prefix(4), id: \.title) { item in
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(item.title)
                                            .font(.system(size: 16, weight: .bold))
                                        Spacer()
                                        Text("正答率 \(item.accuracyText)")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundColor(.secondary)
                                    }
                                    Text(item.detail)
                                        .font(.system(size: 13))
                                        .foregroundColor(.secondary)
                                }
                                .padding(16)
                                .background(Color.appCardBackground.opacity(0.92))
                                .clipShape(RoundedRectangle(cornerRadius: 20))
                            }
                        }
                        .padding(.top, 8)
                    } label: {
                        Label("くわしい記録をみる", systemImage: "chart.bar")
                            .font(.system(size: 16, weight: .bold))
                    }
                    .padding(18)
                    .background(Color.appSecondaryBackground.opacity(0.9))
                    .clipShape(RoundedRectangle(cornerRadius: 22))
                }
            }
            .padding(28)
        }
    }

    private var gradeLearningView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    Button {
                        returnToHome()
                    } label: {
                        Label("学年にもどる", systemImage: "chevron.backward")
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.blue)

                    Text(selectedGrade ?? "学年")
                        .font(.system(size: 30, weight: .heavy))
                    Text("きょう 学ぶ 教科を えらぼう。")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)
                }

                if let recommendedSubject {
                    Button {
                        openSubject(recommendedSubject.subjectId)
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Label("いちばんおすすめ", systemImage: "sparkles")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(Color(red: 0.15, green: 0.42, blue: 0.86))
                                Spacer()
                                Image(systemName: "arrow.right.circle.fill")
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundColor(Color(red: 0.15, green: 0.42, blue: 0.86))
                            }
                            Text(recommendedSubject.name)
                                .font(.system(size: 24, weight: .heavy))
                                .foregroundColor(.primary)
                            Text(subjectMistakeCount(for: recommendedSubject) > 0
                                 ? "まちがいが あった問題から 先に なおそう。"
                                 : "まだ といていない問題から はじめよう。")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.secondary)
                            HStack(spacing: 8) {
                                badge(text: "\(subjectUnitCount(for: recommendedSubject))単元")
                                badge(text: subjectProgressText(for: recommendedSubject), tint: .green)
                            }
                            Text("この教科ではじめる")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(
                                    Capsule()
                                        .fill(Color(red: 0.18, green: 0.47, blue: 0.95))
                                )
                        }
                        .padding(20)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            LinearGradient(
                                colors: [
                                    Color.appCardBackground.opacity(0.96),
                                    Color(red: 0.90, green: 0.95, blue: 1.0)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 24))
                    }
                    .buttonStyle(.plain)
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                    ForEach(visibleSubjects, id: \.subjectId) { subject in
                        Button {
                            openSubject(subject.subjectId)
                        } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                Text(subject.name)
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundColor(.primary)
                                Text(subjectProgressText(for: subject))
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(.secondary)
                                HStack(spacing: 8) {
                                    badge(text: "\(subjectUnitCount(for: subject))単元")
                                    if subjectMistakeCount(for: subject) > 0 {
                                        badge(text: "まちがい \(subjectMistakeCount(for: subject))", tint: .pink)
                                    }
                                }
                                Spacer()
                                HStack {
                                    Spacer()
                                    Text("この教科へ")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(Color(red: 0.17, green: 0.45, blue: 0.92))
                                }
                            }
                            .padding(18)
                            .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
                            .background(Color.appCardBackground.opacity(0.94))
                            .clipShape(RoundedRectangle(cornerRadius: 22))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(28)
        }
    }

    private var subjectLearningView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    Button {
                        selectedSubjectId = nil
                        selectedUnitId = nil
                        selectedQuestionId = nil
                    } label: {
                        Label("教科にもどる", systemImage: "chevron.backward")
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.blue)

                    Text(selectedSubjectName)
                        .font(.system(size: 30, weight: .heavy))
                    Text("学ぶ単元を えらぼう。")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)
                }

                if let recommendedUnit {
                    Button {
                        openUnit(recommendedUnit.unitId)
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Label("いちばんおすすめ", systemImage: "sparkles")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(Color(red: 0.15, green: 0.42, blue: 0.86))
                                Spacer()
                                Image(systemName: "arrow.right.circle.fill")
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundColor(Color(red: 0.15, green: 0.42, blue: 0.86))
                            }
                            HStack {
                                Text(recommendedUnit.name)
                                    .font(.system(size: 24, weight: .heavy))
                                    .foregroundColor(.primary)
                                Spacer()
                                badge(text: "\(questionCount(for: recommendedUnit))もん", tint: .orange)
                            }
                            Text(unitStatusSummary(for: recommendedUnit))
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.secondary)
                            Text("この単元ではじめる")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(
                                    Capsule()
                                        .fill(Color(red: 0.18, green: 0.47, blue: 0.95))
                                )
                        }
                        .padding(20)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            LinearGradient(
                                colors: [
                                    Color.appCardBackground.opacity(0.96),
                                    Color(red: 0.90, green: 0.95, blue: 1.0)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 24))
                    }
                    .buttonStyle(.plain)
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                    ForEach(visibleUnits, id: \.unitId) { unit in
                        Button {
                            openUnit(unit.unitId)
                        } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text(unit.name)
                                        .font(.system(size: 18, weight: .bold))
                                        .foregroundColor(.primary)
                                    Spacer()
                                    if let grade = unit.grade, !grade.isEmpty {
                                        badge(text: grade, tint: .orange)
                                    }
                                }
                                Text(unitStatusSummary(for: unit))
                                    .font(.system(size: 13))
                                    .foregroundColor(.secondary)
                                HStack(spacing: 8) {
                                    badge(text: "\(questionCount(for: unit))もん")
                                    if unitHasReview(unit) {
                                        badge(text: "ふくしゅう", tint: .green)
                                    }
                                    if unitHasSubmittedEssay(unit) {
                                        badge(text: "さい点まち", tint: .pink)
                                    }
                                }
                                Spacer()
                                HStack {
                                    Spacer()
                                    Text("この単元へ")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(Color(red: 0.17, green: 0.45, blue: 0.92))
                                }
                            }
                            .padding(18)
                            .frame(maxWidth: .infinity, minHeight: 138, alignment: .topLeading)
                            .background(Color.appCardBackground.opacity(0.94))
                            .clipShape(RoundedRectangle(cornerRadius: 22))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(28)
        }
    }

    private var unitLearningDashboardView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Button {
                        selectedUnitId = nil
                        selectedQuestionId = nil
                        resetChallenge()
                    } label: {
                        Label("単元一覧にもどる", systemImage: "chevron.backward")
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.blue)

                    Spacer()

                    if hasActiveChallenge {
                        Text("学習 \(challengeProgressText)")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.blue)
                    } else if let displayedQuestion {
                        Text("えらんだ問題: \(questionOrdinalText(for: displayedQuestion))")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.secondary)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(selectedUnitName)
                        .font(.system(size: 28, weight: .heavy))
                    Text("単元トップから はじめて、この単元を じゅんばんに 学んでいきます。")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)
                }

                unitMainContent
            }
            .padding(24)
        }
    }

    private var visibleSubjects: [LearningSubjectModel] {
        let subjectIDs = Set(unitsForSelectedGrade.map(\.subjectId))
        let sortedIDs = subjectIDs.sorted()
        return sortedIDs.compactMap { subjectID in
            subjects.first(where: { $0.subjectId == subjectID })
        }
    }

    private var recommendedSubject: LearningSubjectModel? {
        visibleSubjects.sorted { lhs, rhs in
            let lhsScore = subjectPriorityScore(for: lhs)
            let rhsScore = subjectPriorityScore(for: rhs)
            if lhsScore == rhsScore {
                return lhs.name < rhs.name
            }
            return lhsScore < rhsScore
        }.first
    }

    private var visibleUnits: [LearningUnitModel] {
        let gradeScoped = unitsForSelectedGrade
        let base = gradeScoped.filter { unit in
            guard let selectedSubjectId else { return true }
            return unit.subjectId == selectedSubjectId
        }
        guard !unitSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return base
        }
        return base.filter { $0.name.localizedCaseInsensitiveContains(unitSearchText) }
    }

    private var unitQuestionsForSelectedUnit: [LearningQuestionModel] {
        questions
            .filter { question in
                guard let selectedUnitId else { return false }
                return question.unitId == selectedUnitId
            }
            .sorted { $0.sortIndex < $1.sortIndex }
    }

    private var recommendedUnit: LearningUnitModel? {
        visibleUnits.sorted { lhs, rhs in
            let lhsScore = unitPriorityScore(for: lhs)
            let rhsScore = unitPriorityScore(for: rhs)
            if lhsScore == rhsScore {
                return lhs.name < rhs.name
            }
            return lhsScore < rhsScore
        }.first
    }

    private var filteredQuestions: [LearningQuestionModel] {
        unitQuestionsForSelectedUnit.filter { question in
            let tagMatch = selectedTagFilter == "すべて" || question.tagList.contains(selectedTagFilter)
            let difficultyMatch = selectedDifficultyFilter == "すべて" || selectedDifficultyFilter == "難易度\(question.difficulty ?? 0)"
            return tagMatch && difficultyMatch
        }
    }

    private var availableTags: [String] {
        let tags = Set(questionsForSelectedSubject.flatMap(\.tagList))
        return ["すべて"] + tags.sorted()
    }

    private var availableDifficultyLabels: [String] {
        let values = Set(questionsForSelectedSubject.compactMap(\.difficulty))
        return ["すべて"] + values.sorted().map { "難易度\($0)" }
    }

    private var questionsForSelectedSubject: [LearningQuestionModel] {
        let unitIDs = Set(visibleUnits.map(\.unitId))
        return questions.filter { unitIDs.contains($0.unitId) }
    }

    private var availableGrades: [String] {
        let grades = Set(units.compactMap(\.grade).filter { !$0.isEmpty })
        return grades.sorted { lhs, rhs in
            gradeSortValue(lhs) < gradeSortValue(rhs)
        }
    }

    private var recommendedGrade: String? {
        availableGrades.sorted { lhs, rhs in
            let lhsScore = gradePriorityScore(for: lhs)
            let rhsScore = gradePriorityScore(for: rhs)
            if lhsScore == rhsScore {
                return gradeSortValue(lhs) < gradeSortValue(rhs)
            }
            return lhsScore < rhsScore
        }.first
    }

    private var unitsForSelectedGrade: [LearningUnitModel] {
        guard let selectedGrade else { return units }
        return units.filter { $0.grade == selectedGrade }
    }

    private var selectedQuestion: LearningQuestionModel? {
        unitQuestionsForSelectedUnit.first { $0.questionId == selectedQuestionId } ?? unitQuestionsForSelectedUnit.first
    }

    private var challengeQuestions: [LearningQuestionModel] {
        challengeQuestionIDs.compactMap { questionID in
            unitQuestionsForSelectedUnit.first(where: { $0.questionId == questionID })
                ?? questions.first(where: { $0.questionId == questionID })
        }
    }

    private var hasActiveChallenge: Bool {
        !challengeQuestionIDs.isEmpty && challengeStep < challengeQuestionIDs.count
    }

    private var challengeCompleted: Bool {
        !challengeQuestionIDs.isEmpty && challengeStep >= challengeQuestionIDs.count
    }

    private var currentChallengeQuestion: LearningQuestionModel? {
        guard hasActiveChallenge, challengeQuestionIDs.indices.contains(challengeStep) else { return nil }
        let currentID = challengeQuestionIDs[challengeStep]
        return unitQuestionsForSelectedUnit.first(where: { $0.questionId == currentID })
            ?? questions.first(where: { $0.questionId == currentID })
    }

    private var displayedQuestion: LearningQuestionModel? {
        currentChallengeQuestion ?? selectedQuestion
    }

    private var recommendedQuestion: LearningQuestionModel? {
        if let reviewFirst = unitQuestionsForSelectedUnit.first(where: { unitQuestionNeedsReview($0.questionId) }) {
            return reviewFirst
        }
        if let unanswered = unitQuestionsForSelectedUnit.first(where: { latestAttempt(for: $0.questionId) == nil }) {
            return unanswered
        }
        if let incorrect = unitQuestionsForSelectedUnit.first(where: { latestAttempt(for: $0.questionId)?.isCorrect == false }) {
            return incorrect
        }
        return unitQuestionsForSelectedUnit.first
    }

    private var selectedQuestionIndex: Int {
        guard let selectedQuestionId,
              let index = challengeQuestions.firstIndex(where: { $0.questionId == selectedQuestionId })
                ?? unitQuestionsForSelectedUnit.firstIndex(where: { $0.questionId == selectedQuestionId }) else {
            return 0
        }
        return index
    }

    private var challengeProgressText: String {
        guard !challengeQuestionIDs.isEmpty else { return "0 / 0" }
        let visibleStep = min(challengeStep + 1, challengeQuestionIDs.count)
        return "\(visibleStep) / \(challengeQuestionIDs.count)"
    }

    private var sessionProgress: Double {
        guard !challengeQuestionIDs.isEmpty else { return 0 }
        if unitScreenMode == .result {
            return 1
        }
        return Double(min(challengeStep + 1, challengeQuestionIDs.count)) / Double(challengeQuestionIDs.count)
    }

    private var sessionCorrectCount: Int {
        challengeResults.values.filter { $0 }.count
    }

    private var sessionAccuracyText: String {
        guard !challengeResults.isEmpty else { return "0%" }
        return "\(Int((Double(sessionCorrectCount) / Double(challengeResults.count)) * 100))%"
    }

    private var sessionIncorrectQuestions: [LearningQuestionModel] {
        challengeQuestions.filter { challengeResults[$0.questionId] == false }
    }

    private var selectedSubjectName: String {
        visibleSubjects.first(where: { $0.subjectId == selectedSubjectId })?.name ?? "教科"
    }

    private var selectedUnitName: String {
        visibleUnits.first(where: { $0.unitId == selectedUnitId })?.name ?? "単元"
    }

    private var progressText: String {
        guard !unitQuestionsForSelectedUnit.isEmpty else { return "0 / 0" }
        return "\(selectedQuestionIndex + 1) / \(unitQuestionsForSelectedUnit.count)"
    }

    private var unitIncorrectCount: Int {
        unitQuestionsForSelectedUnit.reduce(into: 0) { result, question in
            if latestAttempt(for: question.questionId)?.isCorrect == false {
                result += 1
            }
        }
    }

    private var unitReviewCount: Int {
        unitQuestionsForSelectedUnit.reduce(into: 0) { result, question in
            if unitQuestionNeedsReview(question.questionId) {
                result += 1
            }
        }
    }

    private var unitCorrectCount: Int {
        unitQuestionsForSelectedUnit.reduce(into: 0) { result, question in
            if latestAttempt(for: question.questionId)?.isCorrect == true {
                result += 1
            }
        }
    }

    private var unitAccuracyText: String {
        let answered = unitCorrectCount + unitIncorrectCount
        guard answered > 0 else { return "まだ" }
        return "\(Int((Double(unitCorrectCount) / Double(answered)) * 100))%"
    }

    private var unitAccuracyProgress: Double {
        let answered = unitCorrectCount + unitIncorrectCount
        guard answered > 0 else { return 0 }
        return Double(unitCorrectCount) / Double(answered)
    }

    private var unitWeakTags: [String] {
        let incorrectQuestionIDs = Set(unitQuestionsForSelectedUnit.compactMap { question in
            latestAttempt(for: question.questionId)?.isCorrect == false ? question.questionId : nil
        })
        let tags = unitQuestionsForSelectedUnit
            .filter { incorrectQuestionIDs.contains($0.questionId) }
            .flatMap(\.tagList)
        let counts = Dictionary(grouping: tags, by: { $0 }).mapValues(\.count)
        return counts.sorted { $0.value > $1.value }.prefix(3).map(\.key)
    }

    private var gradeAnalytics: [LearningAnalysisItem] {
        availableGrades.compactMap { grade in
            let gradeUnits = units.filter { $0.grade == grade }
            let gradeUnitIDs = Set(gradeUnits.map(\.unitId))
            let gradeQuestions = questions.filter { gradeUnitIDs.contains($0.unitId) }
            let incorrect = gradeQuestions.filter { latestAttempt(for: $0.questionId)?.isCorrect == false }.count
            let correct = gradeQuestions.filter { latestAttempt(for: $0.questionId)?.isCorrect == true }.count
            let answered = correct + incorrect
            guard answered > 0 || incorrect > 0 else { return nil }
            let accuracy = answered == 0 ? 0 : Int((Double(correct) / Double(answered)) * 100)
            return LearningAnalysisItem(
                title: grade,
                detail: incorrect > 0 ? "まちがえた問題が \(incorrect) もんあります。" : "これまでの問題はすべて正解です。",
                accuracyText: "\(accuracy)%"
            )
        }
    }

    private var subjectAnalyticsForSelectedGrade: [LearningProgressMetric] {
        visibleSubjects.compactMap { subject in
            let unitIDs = Set(units.filter { $0.subjectId == subject.subjectId && (selectedGrade == nil || $0.grade == selectedGrade) }.map(\.unitId))
            let subjectQuestions = questions.filter { unitIDs.contains($0.unitId) }
            let correct = subjectQuestions.filter { latestAttempt(for: $0.questionId)?.isCorrect == true }.count
            let incorrect = subjectQuestions.filter { latestAttempt(for: $0.questionId)?.isCorrect == false }.count
            let answered = correct + incorrect
            guard !subjectQuestions.isEmpty else { return nil }
            let progress = answered == 0 ? 0 : Double(correct) / Double(answered)
            let detail = incorrect > 0 ? "まちがい \(incorrect) ・ とけた \(correct)" : "まだ学習前"
            return LearningProgressMetric(
                id: subject.subjectId,
                title: subject.name,
                detail: detail,
                progress: progress,
                highlightTint: incorrect > 0 ? .pink : .blue
            )
        }
        .sorted { $0.progress < $1.progress }
    }

    private var unitRankingForSelectedSubject: [LearningProgressMetric] {
        visibleUnits.compactMap { unit in
            let unitQuestions = questions.filter { $0.unitId == unit.unitId }
            guard !unitQuestions.isEmpty else { return nil }
            let correct = unitQuestions.filter { latestAttempt(for: $0.questionId)?.isCorrect == true }.count
            let incorrect = unitQuestions.filter { latestAttempt(for: $0.questionId)?.isCorrect == false }.count
            let answered = correct + incorrect
            let progress = answered == 0 ? 0 : Double(correct) / Double(answered)
            let detail = incorrect > 0
                ? "まちがい \(incorrect) ・ 復習 \(reviewCount(for: unit.unitId))"
                : "正答率 \(answered == 0 ? 0 : Int(progress * 100))%"
            return LearningProgressMetric(
                id: unit.unitId,
                title: unit.name,
                detail: detail,
                progress: progress,
                highlightTint: incorrect > 0 ? .orange : .green
            )
        }
        .sorted {
            if $0.progress == $1.progress {
                return $0.title < $1.title
            }
            return $0.progress < $1.progress
        }
    }

    private func returnToHome() {
        selectedGrade = nil
        selectedSubjectId = nil
        selectedUnitId = nil
        selectedQuestionId = nil
        unitSearchText = ""
        selectedTagFilter = "すべて"
        selectedDifficultyFilter = "すべて"
        resetChallenge()
    }

    private func openGrade(_ grade: String) {
        selectedGrade = grade
        selectedSubjectId = nil
        selectedUnitId = nil
        selectedQuestionId = nil
        unitSearchText = ""
        selectedTagFilter = "すべて"
        selectedDifficultyFilter = "すべて"
        resetChallenge()
    }

    private func openSubject(_ subjectId: String) {
        selectedSubjectId = subjectId
        selectedUnitId = nil
        selectedQuestionId = nil
        unitSearchText = ""
        selectedTagFilter = "すべて"
        selectedDifficultyFilter = "すべて"
        resetChallenge()
    }

    private func openUnit(_ unitId: String) {
        selectedUnitId = unitId
        selectedTagFilter = "すべて"
        selectedDifficultyFilter = "すべて"
        let sortedQuestions = questions
            .filter { $0.unitId == unitId }
            .sorted(by: { $0.sortIndex < $1.sortIndex })
        selectedQuestionId = sortedQuestions.first?.questionId
        unitScreenMode = .overview
    }

    private func resetChallenge() {
        challengeQuestionIDs = []
        challengeStep = 0
        challengeResults = [:]
        unitScreenMode = .overview
    }

    private func startChallenge() {
        challengeQuestionIDs = prioritizedQuestionsForChallenge().map(\.questionId)
        challengeStep = 0
        selectedQuestionId = challengeQuestionIDs.first ?? unitQuestionsForSelectedUnit.first?.questionId
        challengeResults = [:]
        unitScreenMode = .session
    }

    private func advanceChallengeIfNeeded() {
        guard hasActiveChallenge else { return }
        let nextStep = challengeStep + 1
        if challengeQuestionIDs.indices.contains(nextStep) {
            challengeStep = nextStep
            selectedQuestionId = challengeQuestionIDs[nextStep]
        } else {
            challengeStep = challengeQuestionIDs.count
            unitScreenMode = .result
        }
    }

    private func recordChallengeAnswer(questionId: String, isCorrect: Bool) {
        guard challengeQuestionIDs.contains(questionId) else { return }
        challengeResults[questionId] = isCorrect
    }

    private func prioritizedQuestionsForChallenge() -> [LearningQuestionModel] {
        unitQuestionsForSelectedUnit.sorted { lhs, rhs in
            let lhsRank = challengePriority(for: lhs)
            let rhsRank = challengePriority(for: rhs)
            if lhsRank == rhsRank {
                return lhs.sortIndex < rhs.sortIndex
            }
            return lhsRank < rhsRank
        }
    }

    private func challengePriority(for question: LearningQuestionModel) -> Int {
        if unitQuestionNeedsReview(question.questionId) { return 0 }
        if latestAttempt(for: question.questionId) == nil { return 1 }
        if latestAttempt(for: question.questionId)?.isCorrect == false { return 2 }
        return 3
    }

    private func subjectProgressText(for subject: LearningSubjectModel) -> String {
        let subjectUnitIDs = Set(
            units.filter { $0.subjectId == subject.subjectId && (selectedGrade == nil || $0.grade == selectedGrade) }
                .map(\.unitId)
        )
        let subjectQuestions = questions.filter { subjectUnitIDs.contains($0.unitId) }
        let solvedCount = subjectQuestions.filter { question in
            attempts.contains(where: { $0.questionId == question.questionId })
        }.count
        return "\(solvedCount) / \(subjectQuestions.count) もん"
    }

    private func questionCount(for unit: LearningUnitModel) -> Int {
        questions.filter { $0.unitId == unit.unitId }.count
    }

    private func unitHasReview(_ unit: LearningUnitModel) -> Bool {
        let unitQuestionIDs = Set(questions.filter { $0.unitId == unit.unitId }.map(\.questionId))
        return reviewItems.contains { unitQuestionIDs.contains($0.questionId) }
    }

    private func unitHasSubmittedEssay(_ unit: LearningUnitModel) -> Bool {
        let unitQuestionIDs = Set(questions.filter { $0.unitId == unit.unitId }.map(\.questionId))
        return attempts.contains { unitQuestionIDs.contains($0.questionId) && $0.status == "submitted" }
    }

    private func unitStatusSummary(for unit: LearningUnitModel) -> String {
        if unitHasSubmittedEssay(unit) {
            return "先生のさい点を まっている記述があります。"
        }
        if unitHasReview(unit) {
            return "まちがえた問題があるので、ふくしゅうにおすすめです。"
        }
        return "はじめての問題から じゅんばんに学べます。"
    }

    private func prepareBuiltInContentIfNeeded() {
        for pack in LearningImportService.preparedPacks() {
            if packs.contains(where: { $0.packId == pack.contentPackId }) {
                continue
            }
            _ = try? LearningImportService.importPreparedPack(pack, into: modelContext)
        }
        importMessage = "学年べつの教材を じゅんびしました。"
    }

    private func subjectCount(for grade: String) -> Int {
        let gradeUnits = units.filter { $0.grade == grade }
        return Set(gradeUnits.map(\.subjectId)).count
    }

    private func unitCount(for grade: String) -> Int {
        units.filter { $0.grade == grade }.count
    }

    private func mistakeCount(for grade: String) -> Int {
        let gradeUnitIDs = Set(units.filter { $0.grade == grade }.map(\.unitId))
        let gradeQuestionIDs = Set(questions.filter { gradeUnitIDs.contains($0.unitId) }.map(\.questionId))
        return attempts.filter { gradeQuestionIDs.contains($0.questionId) && $0.isCorrect == false }.count
    }

    private func gradeSummaryText(for grade: String) -> String {
        "\(subjectCount(for: grade))教科・\(unitCount(for: grade))単元。まちがい \(mistakeCount(for: grade)) もんを分析できます。"
    }

    private func gradePriorityScore(for grade: String) -> Int {
        let mistakes = mistakeCount(for: grade)
        if mistakes > 0 { return 0 }

        let gradeUnitIDs = Set(units.filter { $0.grade == grade }.map(\.unitId))
        let gradeQuestionIDs = Set(questions.filter { gradeUnitIDs.contains($0.unitId) }.map(\.questionId))
        let hasUnanswered = questions.contains { gradeQuestionIDs.contains($0.questionId) && latestAttempt(for: $0.questionId) == nil }
        return hasUnanswered ? 1 : 2
    }

    private func subjectUnitCount(for subject: LearningSubjectModel) -> Int {
        units.filter { $0.subjectId == subject.subjectId && ($0.grade == selectedGrade || selectedGrade == nil) }.count
    }

    private func subjectMistakeCount(for subject: LearningSubjectModel) -> Int {
        let unitIDs = Set(units.filter { $0.subjectId == subject.subjectId && ($0.grade == selectedGrade || selectedGrade == nil) }.map(\.unitId))
        let questionIDs = Set(questions.filter { unitIDs.contains($0.unitId) }.map(\.questionId))
        return attempts.filter { questionIDs.contains($0.questionId) && $0.isCorrect == false }.count
    }

    private func subjectPriorityScore(for subject: LearningSubjectModel) -> Int {
        let mistakes = subjectMistakeCount(for: subject)
        if mistakes > 0 { return 0 }

        let unitIDs = Set(units.filter { $0.subjectId == subject.subjectId && ($0.grade == selectedGrade || selectedGrade == nil) }.map(\.unitId))
        let questionIDs = Set(questions.filter { unitIDs.contains($0.unitId) }.map(\.questionId))
        let hasUnanswered = questions.contains { questionIDs.contains($0.questionId) && latestAttempt(for: $0.questionId) == nil }
        return hasUnanswered ? 1 : 2
    }

    private func unitPriorityScore(for unit: LearningUnitModel) -> Int {
        if unitHasReview(unit) { return 0 }
        if unitHasSubmittedEssay(unit) { return 1 }

        let unitQuestionIDs = Set(questions.filter { $0.unitId == unit.unitId }.map(\.questionId))
        let hasUnanswered = questions.contains { unitQuestionIDs.contains($0.questionId) && latestAttempt(for: $0.questionId) == nil }
        return hasUnanswered ? 2 : 3
    }

    private func latestAttempt(for questionId: String) -> LearningAttemptModel? {
        attempts.first(where: { $0.questionId == questionId })
    }

    private func unitQuestionNeedsReview(_ questionId: String) -> Bool {
        reviewItems.contains(where: { $0.questionId == questionId })
    }

    private func reviewCount(for unitId: String) -> Int {
        let questionIDs = Set(questions.filter { $0.unitId == unitId }.map(\.questionId))
        return reviewItems.filter { questionIDs.contains($0.questionId) }.count
    }

    private func questionOrdinalText(for question: LearningQuestionModel) -> String {
        let index = filteredQuestions.firstIndex(where: { $0.questionId == question.questionId }).map { $0 + 1 } ?? 0
        return "問題 \(index)"
    }

    private func analysisPill(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.secondary)
            Text(value)
                .font(.system(size: 20, weight: .heavy))
                .foregroundColor(.primary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appCardBackground.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func analyticsBarCard(title: String, subtitle: String, progress: Double, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                progressRing(progress: progress, tint: tint, diameter: 38)
                Text(title)
                    .font(.system(size: 16, weight: .bold))
                Spacer()
                Text("\(Int(progress * 100))%")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.secondary)
            }
            Text(subtitle)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.secondary)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.gray.opacity(0.12))
                    Capsule()
                        .fill(tint.opacity(0.8))
                        .frame(width: max(14, proxy.size.width * progress))
                }
            }
            .frame(height: 10)
        }
        .padding(16)
        .background(Color.appCardBackground.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func progressRing(progress: Double, tint: Color, diameter: CGFloat) -> some View {
        ZStack {
            Circle()
                .stroke(Color.gray.opacity(0.14), lineWidth: 6)
            Circle()
                .trim(from: 0, to: max(0.05, min(progress, 1)))
                .stroke(tint, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(Int(progress * 100))")
                .font(.system(size: diameter * 0.24, weight: .heavy))
                .foregroundColor(.primary)
        }
        .frame(width: diameter, height: diameter)
    }

    private func gradeSortValue(_ grade: String) -> Int {
        if let number = Int(grade.replacingOccurrences(of: "小", with: "")) {
            return number
        }
        return 999
    }

    private var learningHighlightCard: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                Text(challengeCompleted
                     ? "つづけて 学ぼう"
                     : (unitIncorrectCount > 0 ? "まちがえた ところを もういちど" : "この単元は よく がんばってるね"))
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.primary)
                Text(challengeCompleted
                     ? "この単元の学習が ひと区切り ついたよ。つづけて 進めるよ。"
                     : (unitIncorrectCount > 0
                        ? "まちがいが あった問題から えらぶと、にがてを へらしやすいよ。"
                        : "まだ といていない問題から じゅんばんに 進めよう。"))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.secondary)

                if hasActiveChallenge {
                    Label("いまは 学習中", systemImage: "figure.run")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.blue)
                } else if let recommendedQuestion {
                    Button {
                        if challengeCompleted {
                            startChallenge()
                        } else {
                            selectedQuestionId = recommendedQuestion.questionId
                            startChallenge()
                        }
                    } label: {
                        Label(challengeCompleted ? "つづきを はじめる" : "学習を はじめる", systemImage: "sparkles")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
            }

            Spacer()

            progressRing(progress: max(0.08, unitAccuracyProgress), tint: .blue, diameter: 58)
        }
        .padding(18)
        .background(Color.appCardBackground.opacity(0.94))
        .clipShape(RoundedRectangle(cornerRadius: 22))
    }

    @ViewBuilder
    private var unitMainContent: some View {
        switch unitScreenMode {
        case .overview:
            unitOverviewContent
        case .session:
            unitSessionContent
        case .result:
            unitResultContent
        }
    }

    private var unitOverviewContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            learningHighlightCard

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                analysisPill(title: "問題数", value: "\(filteredQuestions.count)")
                analysisPill(title: "正答率", value: unitAccuracyText)
                analysisPill(title: "まちがい", value: "\(unitIncorrectCount)")
                analysisPill(title: "復習", value: "\(unitReviewCount)")
            }

            VStack(alignment: .leading, spacing: 14) {
                Text("この単元でやること")
                    .font(.system(size: 20, weight: .bold))

                Button {
                    startChallenge()
                } label: {
                    unitActionCard(
                        title: "学習を はじめる",
                        subtitle: "この単元の問題を じゅんばんに 学んでいこう。",
                        tint: .blue,
                        icon: "play.fill"
                    )
                }
                .buttonStyle(.plain)

                if unitReviewCount > 0 {
                    Button {
                        startChallenge()
                    } label: {
                        unitActionCard(
                            title: "復習から はじめる",
                            subtitle: "まちがえた問題を 先に なおしていこう。",
                            tint: .orange,
                            icon: "arrow.uturn.backward.circle.fill"
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var unitSessionContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("学習セッション")
                    .font(.system(size: 20, weight: .bold))
                Spacer()
                Text(hasActiveChallenge ? challengeProgressText : progressText)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.blue)
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.gray.opacity(0.12))
                    Capsule()
                        .fill(Color.blue.opacity(0.8))
                        .frame(width: max(18, proxy.size.width * sessionProgress))
                }
            }
            .frame(height: 12)

            if let displayedQuestion {
                LearningQuestionPlayerView(
                    question: displayedQuestion,
                    onAutoCheckedCompletion: { isCorrect in
                        recordChallengeAnswer(questionId: displayedQuestion.questionId, isCorrect: isCorrect)
                    },
                    onAdvance: advanceChallengeIfNeeded
                )
                .id(displayedQuestion.questionId)
            } else {
                ContentUnavailableView("問題をえらぼう", systemImage: "checklist")
            }

            Button("いったん単元トップへもどる") {
                unitScreenMode = .overview
            }
            .buttonStyle(.bordered)
        }
    }

    private var unitResultContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("セッション結果")
                .font(.system(size: 24, weight: .heavy))
            Text("ひと通り学んだあとに、できたことと復習を確認します。")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.secondary)

            HStack(spacing: 12) {
                analysisPill(title: "正解", value: "\(sessionCorrectCount)")
                analysisPill(title: "まちがい", value: "\(max(0, challengeResults.count - sessionCorrectCount))")
                analysisPill(title: "正答率", value: sessionAccuracyText)
            }

            if !sessionIncorrectQuestions.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("見直したい問題")
                        .font(.system(size: 18, weight: .bold))
                    ForEach(sessionIncorrectQuestions, id: \.questionId) { question in
                        Text("・\(question.stem)")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                    }
                }
                .padding(18)
                .background(Color.appCardBackground.opacity(0.94))
                .clipShape(RoundedRectangle(cornerRadius: 20))
            }

            HStack(spacing: 12) {
                Button {
                    startChallenge()
                } label: {
                    Label("つづきを学ぶ", systemImage: "arrow.right.circle.fill")
                }
                .buttonStyle(.borderedProminent)

                Button("単元トップへ") {
                    unitScreenMode = .overview
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(20)
        .background(Color.appCardBackground.opacity(0.95))
        .clipShape(RoundedRectangle(cornerRadius: 24))
    }

    private func unitActionCard(title: String, subtitle: String, tint: Color, icon: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(tint)
                .frame(width: 42, height: 42)
                .background(tint.opacity(0.12))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.primary)
                Text(subtitle)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.secondary)
            }

            Spacer()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appCardBackground.opacity(0.96))
        .clipShape(RoundedRectangle(cornerRadius: 22))
    }

    private func loadPreparedPack(_ pack: LearningPreparedPackDefinition, openSubjects: Bool) {
        do {
            let report = try LearningImportService.importPreparedPack(pack, into: modelContext)
            latestReport = report
            importMessage = "\(report.packTitle) を ひらきました。"
            if openSubjects {
                selectedSubjectId = visibleSubjects.first?.subjectId
            } else {
                selectedSubjectId = nil
            }
            selectedUnitId = nil
            selectedQuestionId = nil
        } catch let error as LearningImportError {
            switch error {
            case .validationFailed(let report):
                latestReport = report
            case .zipPreparationOnly:
                latestReport = LearningImportReport(
                    sourceName: pack.title,
                    format: .zipBundle,
                    packTitle: pack.title,
                    importedCount: 0,
                    updatedCount: 0,
                    skippedCount: 0,
                    issues: [.init(path: "manifest", reason: "ZIP対応はUI枠とデータ構造まで実装済みです")],
                    isReadyForImport: false
                )
            default:
                break
            }
            importMessage = "コースを ひらけませんでした。"
        } catch {
            importMessage = "コースのじゅんびに しっぱいしました。"
        }
    }

    private func statusBadges(for question: LearningQuestionModel) -> [String] {
        var values: [String] = []
        if let review = reviewItems.first(where: { $0.questionId == question.questionId }) {
            values.append("復習期限 \(review.dueAt.formatted(date: .abbreviated, time: .omitted))")
        }
        if let attempt = attempts.first(where: { $0.questionId == question.questionId }) {
            if question.type == LearningQuestionKind.essay.rawValue && attempt.status == "submitted" {
                values.append("記述提出待ち")
            }
            if attempt.status == "graded" || attempt.status == "returned" {
                values.append("採点済み")
            }
        }
        return values
    }

    private func badge(text: String, tint: Color = .blue) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(tint.opacity(0.12))
            .foregroundColor(tint)
            .clipShape(Capsule())
    }

    private func importReportCard(_ report: LearningImportReport) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(report.packTitle)
                .font(.system(size: 14, weight: .bold))
            Text("\(report.format.label) / 取り込み \(report.importedCount) / 更新 \(report.updatedCount) / スキップ \(report.skippedCount)")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
            if let issue = report.issues.first {
                Text("\(issue.path): \(issue.reason)")
                    .font(.system(size: 11))
                    .foregroundColor(.orange)
            }
        }
    }
}

@MainActor
private extension LearningQuestionModel {
    var tagList: [String] {
        tagsJoined.split(separator: "|").map(String.init).filter { !$0.isEmpty }
    }

    var decodedDTO: LearningQuestionDTO? {
        try? JSONDecoder().decode(LearningQuestionDTO.self, from: payloadJSON)
    }
}

struct LearningQuestionPlayerView: View {
    @Environment(\.modelContext) private var modelContext
    let question: LearningQuestionModel
    var onAutoCheckedCompletion: ((Bool) -> Void)? = nil
    var onAdvance: (() -> Void)? = nil

    @Query(sort: \LearningAttemptModel.createdAt, order: .reverse) private var attempts: [LearningAttemptModel]

    @State private var singleChoiceIndex: Int?
    @State private var multiChoiceIndices = Set<Int>()
    @State private var blankAnswers: [String: String] = [:]
    @State private var shortAnswerText = ""
    @State private var essayText = ""
    @State private var resultMessage: String?
    @State private var resultTone: ResultTone?
    @State private var revealedExplanation: String?

    private enum ResultTone {
        case success
        case caution
        case info

        var tint: Color {
            switch self {
            case .success:
                return .green
            case .caution:
                return .pink
            case .info:
                return .blue
            }
        }

        var icon: String {
            switch self {
            case .success:
                return "checkmark.circle.fill"
            case .caution:
                return "arrow.clockwise.circle.fill"
            case .info:
                return "square.and.pencil"
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: "sparkles")
                            .foregroundColor(.orange)
                        Text("こんしゅうの問題")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.secondary)
                    }
                    promptTextView(question.stem, fontSize: 30, weight: .heavy)
                }
                .padding(22)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.appCardBackground.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 24))

                if let dto = question.decodedDTO {
                    switch dto.type {
                    case .mcqSingle:
                        mcqSingleBody(dto)
                    case .mcqMulti:
                        mcqMultiBody(dto)
                    case .fillBlank:
                        fillBlankBody(dto)
                    case .shortAnswer:
                        shortAnswerBody(dto)
                    case .essay:
                        essayBody(dto)
                    }
                } else {
                    Text("問題データを読み込めませんでした。")
                        .foregroundColor(.secondary)
                }

                if let latest = attempts.first(where: { $0.questionId == question.questionId }) {
                    attemptSummary(latest)
                }

                if let resultMessage {
                    HStack(spacing: 10) {
                        Image(systemName: (resultTone ?? .info).icon)
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor((resultTone ?? .info).tint)
                        Text(resultMessage)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.primary)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background((resultTone ?? .info).tint.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }

                if let revealedExplanation, !revealedExplanation.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("かいせつ", systemImage: "lightbulb.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.orange)
                        Text(revealedExplanation)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.primary)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                }
            }
            .padding(20)
        }
    }

    private func mcqSingleBody(_ dto: LearningQuestionDTO) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(Array((dto.choices ?? []).enumerated()), id: \.offset) { index, choice in
                    Button {
                        singleChoiceIndex = index
                    } label: {
                        choiceCard(
                            label: choiceLabel(for: index),
                            text: choice,
                            isSelected: singleChoiceIndex == index,
                            tint: .blue
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            Button("採点する") {
                let correct = singleChoiceIndex == dto.answerIndex
                saveAttempt(answerText: nil, selectedIndices: singleChoiceIndex.map { [$0] } ?? [], isAutoCorrect: true, isCorrect: correct, status: "returned")
                resultMessage = correct ? "正解です。" : "不正解です。"
                resultTone = correct ? .success : .caution
                completeAutoCheckedAnswer(isCorrect: correct, explanation: dto.explanation)
            }
            .buttonStyle(.borderedProminent)
            .disabled(singleChoiceIndex == nil)
        }
        .padding(20)
        .background(Color.appCardBackground.opacity(0.95))
        .clipShape(RoundedRectangle(cornerRadius: 24))
    }

    private func mcqMultiBody(_ dto: LearningQuestionDTO) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(Array((dto.choices ?? []).enumerated()), id: \.offset) { index, choice in
                    Button {
                        if multiChoiceIndices.contains(index) {
                            multiChoiceIndices.remove(index)
                        } else {
                            multiChoiceIndices.insert(index)
                        }
                    } label: {
                        choiceCard(
                            label: choiceLabel(for: index),
                            text: choice,
                            isSelected: multiChoiceIndices.contains(index),
                            tint: .green
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            Button("採点する") {
                let correct = Set(dto.answerIndices ?? []) == multiChoiceIndices
                saveAttempt(answerText: nil, selectedIndices: Array(multiChoiceIndices).sorted(), isAutoCorrect: true, isCorrect: correct, status: "returned")
                resultMessage = correct ? "正解です。" : "不正解です。"
                resultTone = correct ? .success : .caution
                completeAutoCheckedAnswer(isCorrect: correct, explanation: dto.explanation)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(20)
        .background(Color.appCardBackground.opacity(0.95))
        .clipShape(RoundedRectangle(cornerRadius: 24))
    }

    private func fillBlankBody(_ dto: LearningQuestionDTO) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(dto.blanks ?? [], id: \.blankId) { blank in
                TextField(blank.blankId, text: Binding(
                    get: { blankAnswers[blank.blankId] ?? "" },
                    set: { blankAnswers[blank.blankId] = $0 }
                ))
                .textFieldStyle(.roundedBorder)
            }
            Button("採点する") {
                let allCorrect = (dto.blanks ?? []).allSatisfy { blank in
                    let input = normalize(blankAnswers[blank.blankId] ?? "", rule: blank.normalize)
                    return blank.accept.map { normalize($0, rule: blank.normalize) }.contains(input)
                }
                let answerText = blankAnswers.keys.sorted().map { "\($0)=\(blankAnswers[$0] ?? "")" }.joined(separator: "|")
                saveAttempt(answerText: answerText, selectedIndices: [], isAutoCorrect: true, isCorrect: allCorrect, status: "returned")
                resultMessage = allCorrect ? "正解です。" : "見直してみましょう。"
                resultTone = allCorrect ? .success : .caution
                completeAutoCheckedAnswer(isCorrect: allCorrect, explanation: dto.explanation)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(20)
        .background(Color.appCardBackground.opacity(0.95))
        .clipShape(RoundedRectangle(cornerRadius: 24))
    }

    private func shortAnswerBody(_ dto: LearningQuestionDTO) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("答えを入力", text: $shortAnswerText)
                .textFieldStyle(.roundedBorder)
            Button("採点する") {
                let normalizedInput = normalize(shortAnswerText, rule: dto.normalize)
                let correct = (dto.accept ?? []).map { normalize($0, rule: dto.normalize) }.contains(normalizedInput)
                saveAttempt(answerText: shortAnswerText, selectedIndices: [], isAutoCorrect: true, isCorrect: correct, status: "returned")
                resultMessage = correct ? "正解です。" : "不正解です。"
                resultTone = correct ? .success : .caution
                completeAutoCheckedAnswer(isCorrect: correct, explanation: dto.explanation)
            }
            .buttonStyle(.borderedProminent)
            .disabled(shortAnswerText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(20)
        .background(Color.appCardBackground.opacity(0.95))
        .clipShape(RoundedRectangle(cornerRadius: 24))
    }

    private func essayBody(_ dto: LearningQuestionDTO) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            TextEditor(text: $essayText)
                .frame(minHeight: 180)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.gray.opacity(0.2), lineWidth: 1))

            HStack {
                Text("文字数 \(essayText.count)")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                Spacer()
                if let min = dto.constraints?.minChars, let max = dto.constraints?.maxChars {
                    Text("\(min)〜\(max)字")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
            }

            HStack(spacing: 10) {
                Button("下書き保存") {
                    saveAttempt(answerText: essayText, selectedIndices: [], isAutoCorrect: false, isCorrect: nil, status: "draft")
                    resultMessage = "下書きを保存しました。"
                    resultTone = .info
                    revealedExplanation = dto.explanation
                }
                .buttonStyle(.bordered)

                Button("提出") {
                    saveAttempt(answerText: essayText, selectedIndices: [], isAutoCorrect: false, isCorrect: nil, status: "submitted")
                    resultMessage = "提出しました。先生の採点を待っています。"
                    resultTone = .info
                    revealedExplanation = dto.explanation
                }
                .buttonStyle(.borderedProminent)
            }
            .disabled(essayText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            if let modelAnswer = dto.modelAnswer, let latest = attempts.first(where: { $0.questionId == question.questionId }), latest.status == "graded" || latest.status == "returned" {
                VStack(alignment: .leading, spacing: 8) {
                    Text("模範解答")
                        .font(.system(size: 14, weight: .bold))
                    Text(modelAnswer)
                        .font(.system(size: 13))
                    if let comment = latest.teacherComment, !comment.isEmpty {
                        Text("先生コメント: \(comment)")
                            .font(.system(size: 13))
                    }
                }
                .padding(12)
                .background(Color.appSoftFill)
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
        .padding(20)
        .background(Color.appCardBackground.opacity(0.95))
        .clipShape(RoundedRectangle(cornerRadius: 24))
    }

    private func attemptSummary(_ attempt: LearningAttemptModel) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("最新の状態")
                .font(.system(size: 13, weight: .bold))
            Text("状態: \(attempt.status)")
                .font(.system(size: 12))
            if let score = attempt.teacherScore, let max = attempt.teacherMaxScore {
                Text("採点: \(score)/\(max)")
                    .font(.system(size: 12))
            }
        }
        .padding(12)
        .background(Color.appSoftFill)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func saveAttempt(answerText: String?, selectedIndices: [Int], isAutoCorrect: Bool, isCorrect: Bool?, status: String) {
        let selectedBlob = selectedIndices.isEmpty ? nil : try? JSONEncoder().encode(selectedIndices)
        let attempt = LearningAttemptModel(
            questionId: question.questionId,
            mode: "new",
            answerText: answerText,
            selectedIndicesBlob: selectedBlob,
            isAutoCorrect: isAutoCorrect,
            isCorrect: isCorrect,
            selfScore: nil,
            timeSpentMs: 0,
            createdAt: Date(),
            status: status,
            submittedAt: status == "submitted" ? Date() : nil,
            studentId: "local-default",
            teacherScore: nil,
            teacherMaxScore: question.decodedDTO?.maxScore,
            teacherComment: nil,
            gradedAt: nil,
            gradedBy: nil
        )
        modelContext.insert(attempt)

        if isAutoCorrect, isCorrect == false {
            let reviewItem = LearningReviewItemModel(
                questionId: question.questionId,
                dueAt: Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date(),
                intervalDays: 1,
                ease: 2.3,
                lapseCount: 1,
                lastResult: false
            )
            modelContext.insert(reviewItem)
        }

        try? modelContext.save()
    }

    private func normalize(_ text: String, rule: LearningNormalizeRuleDTO?) -> String {
        var value = text
        if rule?.ignoreSpaces == true {
            value = value.replacingOccurrences(of: " ", with: "")
                .replacingOccurrences(of: "　", with: "")
        }
        if rule?.caseInsensitive == true {
            value = value.lowercased()
        }
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func completeAutoCheckedAnswer(isCorrect: Bool, explanation: String?) {
        revealedExplanation = explanation
        onAutoCheckedCompletion?(isCorrect)
        if isCorrect {
            playCorrectSound()
            Task {
                try? await Task.sleep(for: .seconds(1.1))
                await MainActor.run {
                    onAdvance?()
                }
            }
        }
    }

    private func playCorrectSound() {
        #if os(macOS)
        if let sound = NSSound(named: NSSound.Name("Glass")) {
            sound.play()
        } else {
            NSSound.beep()
        }
        #endif
    }

    private func choiceLabel(for index: Int) -> String {
        let labels = ["A", "B", "C", "D", "E", "F"]
        if index < labels.count {
            return labels[index]
        }
        return "\(index + 1)"
    }

    private func choiceCard(label: String, text: String, isSelected: Bool, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(label)
                    .font(.system(size: 18, weight: .heavy))
                    .foregroundColor(isSelected ? .white : tint)
                    .frame(width: 34, height: 34)
                    .background(isSelected ? tint : tint.opacity(0.12))
                    .clipShape(Circle())
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(tint)
                }
            }

            choiceTextView(text)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 128, alignment: .topLeading)
        .background(isSelected ? tint.opacity(0.14) : Color.appCardBackground.opacity(0.96))
        .overlay(
            RoundedRectangle(cornerRadius: 22)
                .stroke(isSelected ? tint.opacity(0.55) : Color.gray.opacity(0.14), lineWidth: isSelected ? 2 : 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 22))
    }

    @ViewBuilder
    private func promptTextView(_ text: String, fontSize: CGFloat, weight: Font.Weight) -> some View {
        if let token = extractLeadingFractionToken(from: text),
           let fraction = parseFractionToken(token.token) {
            VStack(alignment: .leading, spacing: 10) {
                fractionView(fraction, numberFontSize: fontSize * 0.95, lineWidth: 72, tint: .primary)
                if !token.remainingText.isEmpty {
                    Text(token.remainingText)
                        .font(.system(size: fontSize * 0.58, weight: weight))
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } else {
            Text(text)
                .font(.system(size: fontSize, weight: weight))
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private func choiceTextView(_ text: String) -> some View {
        if let fraction = parseFractionToken(text) {
            fractionView(fraction, numberFontSize: 26, lineWidth: 64, tint: .primary)
        } else {
            Text(text)
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(.primary)
                .multilineTextAlignment(.leading)
        }
    }

    private func fractionView(_ fraction: LearningSimpleFraction, numberFontSize: CGFloat, lineWidth: CGFloat, tint: Color) -> some View {
        VStack(spacing: 4) {
            Text("\(fraction.numerator)")
                .font(.system(size: numberFontSize, weight: .heavy))
                .foregroundColor(tint)
            Rectangle()
                .fill(tint)
                .frame(width: lineWidth, height: 2)
            Text("\(fraction.denominator)")
                .font(.system(size: numberFontSize, weight: .heavy))
                .foregroundColor(tint)
        }
        .frame(minWidth: lineWidth, alignment: .leading)
    }

    private func extractLeadingFractionToken(from text: String) -> (token: String, remainingText: String)? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let patterns = [
            #"^\d+/\d+"#,
            #"^[一二三四五六七八九十百〇零]+分の[一二三四五六七八九十百〇零]+"#
        ]

        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            let range = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
            guard let match = regex.firstMatch(in: trimmed, range: range),
                  let tokenRange = Range(match.range, in: trimmed) else { continue }
            let token = String(trimmed[tokenRange])
            let remaining = trimmed[tokenRange.upperBound...]
                .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters))
            return (token, remaining)
        }
        return nil
    }

    private func parseFractionToken(_ text: String) -> LearningSimpleFraction? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)

        if let slashMatch = trimmed.wholeMatch(of: /(\d+)\/(\d+)/),
           let numerator = Int(slashMatch.output.1),
           let denominator = Int(slashMatch.output.2),
           denominator != 0 {
            return LearningSimpleFraction(numerator: numerator, denominator: denominator)
        }

        if let japaneseMatch = trimmed.wholeMatch(of: /([一二三四五六七八九十百〇零]+)分の([一二三四五六七八九十百〇零]+)/),
           let denominator = japaneseNumberValue(String(japaneseMatch.output.1)),
           let numerator = japaneseNumberValue(String(japaneseMatch.output.2)),
           denominator != 0 {
            return LearningSimpleFraction(numerator: numerator, denominator: denominator)
        }

        return nil
    }

    private func japaneseNumberValue(_ text: String) -> Int? {
        let normalized = text
            .replacingOccurrences(of: "零", with: "〇")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let directMap: [String: Int] = [
            "〇": 0, "一": 1, "二": 2, "三": 3, "四": 4,
            "五": 5, "六": 6, "七": 7, "八": 8, "九": 9
        ]
        if let value = directMap[normalized] {
            return value
        }
        if normalized == "十" {
            return 10
        }
        if normalized.contains("十") {
            let parts = normalized.split(separator: "十", maxSplits: 1, omittingEmptySubsequences: false)
            let tens = parts.first.flatMap { part -> Int? in
                if part.isEmpty { return 1 }
                return directMap[String(part)]
            }
            let ones = parts.count > 1 ? (parts[1].isEmpty ? 0 : directMap[String(parts[1])]) : 0
            if let tens, let ones {
                return tens * 10 + ones
            }
        }
        return nil
    }
}

private struct LearningSimpleFraction {
    let numerator: Int
    let denominator: Int
}

private struct LearningAnalysisItem {
    let title: String
    let detail: String
    let accuracyText: String
}

private struct LearningProgressMetric: Identifiable {
    let id: String
    let title: String
    let detail: String
    let progress: Double
    let highlightTint: Color
}

struct LearningTeacherAnalyticsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \LearningSubjectModel.name) private var subjects: [LearningSubjectModel]
    @Query(sort: \LearningUnitModel.name) private var units: [LearningUnitModel]
    @Query(sort: \LearningQuestionModel.sortIndex) private var questions: [LearningQuestionModel]
    @Query(sort: \LearningAttemptModel.createdAt, order: .reverse) private var attempts: [LearningAttemptModel]
    @Query(sort: \LearningReviewItemModel.dueAt) private var reviewItems: [LearningReviewItemModel]
    @State private var statusMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("学習分析")
                    .font(.system(size: 28, weight: .bold))
                Text("教科ごとの正答率と、復習が必要な単元をまとめて確認できます。")
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)

                HStack(spacing: 12) {
                    metricCard(title: "総問題数", value: "\(questions.count)")
                    metricCard(title: "未採点", value: "\(attempts.filter { $0.status == "submitted" }.count)")
                    metricCard(title: "復習", value: "\(reviewItems.count)")
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("教科別のようす")
                        .font(.system(size: 18, weight: .bold))
                    ForEach(subjectMetrics, id: \.id) { item in
                        teacherAnalyticsRow(item, showsReviewAction: false)
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("重点チェック単元")
                        .font(.system(size: 18, weight: .bold))
                    ForEach(unitMetrics.prefix(5), id: \.id) { item in
                        teacherAnalyticsRow(item, showsReviewAction: true)
                    }
                }

                if let statusMessage {
                    Text(statusMessage)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.blue)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color.blue.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
            }
            .padding(24)
        }
    }

    private var subjectMetrics: [LearningProgressMetric] {
        subjects.compactMap { subject in
            let unitIDs = Set(units.filter { $0.subjectId == subject.subjectId }.map(\.unitId))
            let subjectQuestions = questions.filter { unitIDs.contains($0.unitId) }
            guard !subjectQuestions.isEmpty else { return nil }
            let correct = subjectQuestions.filter { latestAttempt(for: $0.questionId)?.isCorrect == true }.count
            let incorrect = subjectQuestions.filter { latestAttempt(for: $0.questionId)?.isCorrect == false }.count
            let answered = correct + incorrect
            let progress = answered == 0 ? 0 : Double(correct) / Double(answered)
            return LearningProgressMetric(
                id: subject.subjectId,
                title: subject.name,
                detail: "とけた \(correct) ・ まちがい \(incorrect)",
                progress: progress,
                highlightTint: incorrect > 0 ? .pink : .blue
            )
        }
        .sorted { $0.progress < $1.progress }
    }

    private var unitMetrics: [LearningProgressMetric] {
        units.compactMap { unit in
            let unitQuestions = questions.filter { $0.unitId == unit.unitId }
            guard !unitQuestions.isEmpty else { return nil }
            let correct = unitQuestions.filter { latestAttempt(for: $0.questionId)?.isCorrect == true }.count
            let incorrect = unitQuestions.filter { latestAttempt(for: $0.questionId)?.isCorrect == false }.count
            let answered = correct + incorrect
            let progress = answered == 0 ? 0 : Double(correct) / Double(answered)
            let review = reviewCount(for: unit.unitId)
            return LearningProgressMetric(
                id: unit.unitId,
                title: unit.name,
                detail: "まちがい \(incorrect) ・ 復習 \(review)",
                progress: progress,
                highlightTint: (incorrect > 0 || review > 0) ? .orange : .green
            )
        }
        .sorted {
            if $0.progress == $1.progress {
                return $0.title < $1.title
            }
            return $0.progress < $1.progress
        }
    }

    private func latestAttempt(for questionId: String) -> LearningAttemptModel? {
        attempts.first(where: { $0.questionId == questionId })
    }

    private func reviewCount(for unitId: String) -> Int {
        let unitQuestionIDs = Set(questions.filter { $0.unitId == unitId }.map(\.questionId))
        return reviewItems.filter { unitQuestionIDs.contains($0.questionId) }.count
    }

    private func metricCard(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.secondary)
            Text(value)
                .font(.system(size: 22, weight: .heavy))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appCardBackground.opacity(0.94))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func teacherAnalyticsRow(_ item: LearningProgressMetric, showsReviewAction: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                progressRing(progress: item.progress, tint: item.highlightTint, diameter: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.system(size: 16, weight: .bold))
                    Text(item.detail)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.secondary)
                }
                Spacer()
                if showsReviewAction {
                    Button("復習に追加") {
                        enqueueReview(for: item.id)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.gray.opacity(0.12))
                    Capsule()
                        .fill(item.highlightTint.opacity(0.82))
                        .frame(width: max(14, proxy.size.width * item.progress))
                }
            }
            .frame(height: 10)
        }
        .padding(16)
        .background(Color.appCardBackground.opacity(0.94))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func progressRing(progress: Double, tint: Color, diameter: CGFloat) -> some View {
        ZStack {
            Circle()
                .stroke(Color.gray.opacity(0.14), lineWidth: 6)
            Circle()
                .trim(from: 0, to: max(0.05, min(progress, 1)))
                .stroke(tint, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(Int(progress * 100))")
                .font(.system(size: diameter * 0.24, weight: .heavy))
                .foregroundColor(.primary)
        }
        .frame(width: diameter, height: diameter)
    }

    private func enqueueReview(for unitId: String) {
        let targetQuestionIDs = Set(questions.filter { $0.unitId == unitId }.map(\.questionId))
        var insertedCount = 0
        for questionID in targetQuestionIDs {
            if reviewItems.contains(where: { $0.questionId == questionID }) {
                continue
            }
            let reviewItem = LearningReviewItemModel(
                questionId: questionID,
                dueAt: Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date(),
                intervalDays: 1,
                ease: 2.0,
                lapseCount: 0,
                lastResult: false
            )
            modelContext.insert(reviewItem)
            insertedCount += 1
        }
        try? modelContext.save()
        statusMessage = insertedCount > 0 ? "復習に \(insertedCount) 問を追加しました。" : "この単元はすでに復習に入っています。"
    }
}

struct LearningTeacherInboxView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \LearningAttemptModel.submittedAt, order: .reverse) private var attempts: [LearningAttemptModel]
    @State private var selectedStatusFilter = "submitted"
    @State private var selectedAttempt: LearningAttemptModel?

    let teacherName: String

    var body: some View {
        Group {
            #if os(macOS)
            HSplitView {
                List(selection: Binding(get: { selectedAttempt?.attemptId }, set: { newValue in
                    selectedAttempt = filteredAttempts.first(where: { $0.attemptId == newValue })
                })) {
                    Section {
                        Picker("状態", selection: $selectedStatusFilter) {
                            Text("未採点").tag("submitted")
                            Text("採点済").tag("graded")
                            Text("返却済").tag("returned")
                        }
                        .pickerStyle(.segmented)
                    }

                    Section("提出一覧") {
                        ForEach(filteredAttempts, id: \.attemptId) { attempt in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(questionTitle(for: attempt))
                                    .font(.system(size: 13, weight: .semibold))
                                    .lineLimit(1)
                                Text(attempt.studentId)
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }
                            .tag(Optional(attempt.attemptId))
                        }
                    }
                }
                .frame(minWidth: 300)

                if let selectedAttempt {
                    LearningTeacherGradingView(attempt: selectedAttempt, teacherName: teacherName)
                } else {
                    ContentUnavailableView("提出を選択", systemImage: "square.and.pencil")
                }
            }
            #else
            List {
                Section {
                    Picker("状態", selection: $selectedStatusFilter) {
                        Text("未採点").tag("submitted")
                        Text("採点済").tag("graded")
                        Text("返却済").tag("returned")
                    }
                    .pickerStyle(.segmented)
                }

                Section("提出一覧") {
                    ForEach(filteredAttempts, id: \.attemptId) { attempt in
                        NavigationLink {
                            LearningTeacherGradingView(attempt: attempt, teacherName: teacherName)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(questionTitle(for: attempt))
                                    .font(.system(size: 13, weight: .semibold))
                                    .lineLimit(1)
                                Text(attempt.studentId)
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
            }
            #endif
        }
        .navigationTitle("提出一覧")
    }

    private var filteredAttempts: [LearningAttemptModel] {
        attempts.filter { $0.status == selectedStatusFilter }
    }

    private func questionTitle(for attempt: LearningAttemptModel) -> String {
        let questionID = attempt.questionId
        let descriptor = FetchDescriptor<LearningQuestionModel>(predicate: #Predicate { $0.questionId == questionID })
        return (try? modelContext.fetch(descriptor).first?.stem) ?? attempt.questionId
    }
}

struct LearningTeacherGradingView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var rubricScores: [LearningRubricScoreModel]

    @Bindable var attempt: LearningAttemptModel
    let teacherName: String

    @State private var rubricInputs: [String: Int] = [:]
    @State private var rubricComments: [String: String] = [:]
    @State private var overallComment = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("提出内容")
                    .font(.system(size: 22, weight: .bold))
                Text(attempt.answerText ?? "未入力")
                    .font(.system(size: 14))
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.appSoftFill)
                    .clipShape(RoundedRectangle(cornerRadius: 14))

                if let question = questionDTO, let rubric = question.rubric {
                    ForEach(rubric, id: \.key) { item in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(item.key)
                                    .font(.system(size: 14, weight: .semibold))
                                Spacer()
                                Stepper(value: Binding(
                                    get: { rubricInputs[item.key] ?? 0 },
                                    set: { rubricInputs[item.key] = min(max($0, 0), item.points) }
                                ), in: 0...item.points) {
                                    Text("\(rubricInputs[item.key] ?? 0)/\(item.points)")
                                }
                            }
                            TextField("観点コメント（任意）", text: Binding(
                                get: { rubricComments[item.key] ?? "" },
                                set: { rubricComments[item.key] = $0 }
                            ))
                            .textFieldStyle(.roundedBorder)
                        }
                        .padding(12)
                        .background(Color.appSoftFill)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    TextField("全体コメント", text: $overallComment, axis: .vertical)
                        .textFieldStyle(.roundedBorder)

                    HStack(spacing: 10) {
                        Button("採点確定") {
                            save(status: "graded", maxScore: rubric.reduce(0) { $0 + $1.points })
                        }
                        .buttonStyle(.borderedProminent)

                        Button("返却") {
                            save(status: "returned", maxScore: rubric.reduce(0) { $0 + $1.points })
                        }
                        .buttonStyle(.bordered)
                    }
                } else {
                    Text("rubric を読み込めませんでした。")
                        .foregroundColor(.secondary)
                }
            }
            .padding(20)
        }
        .onAppear {
            overallComment = attempt.teacherComment ?? ""
        }
    }

    private var questionDTO: LearningQuestionDTO? {
        let questionID = attempt.questionId
        let descriptor = FetchDescriptor<LearningQuestionModel>(predicate: #Predicate { $0.questionId == questionID })
        guard let model = try? modelContext.fetch(descriptor).first else { return nil }
        return try? JSONDecoder().decode(LearningQuestionDTO.self, from: model.payloadJSON)
    }

    private func save(status: String, maxScore: Int) {
        let attemptID = attempt.attemptId
        let oldScores = rubricScores.filter { $0.attemptId == attemptID }
        oldScores.forEach(modelContext.delete)

        let total = rubricInputs.values.reduce(0, +)
        for item in questionDTO?.rubric ?? [] {
            let scoreModel = LearningRubricScoreModel(
                attemptId: attemptID,
                rubricKey: item.key,
                score: rubricInputs[item.key] ?? 0,
                maxScore: item.points,
                comment: rubricComments[item.key]
            )
            modelContext.insert(scoreModel)
        }

        attempt.teacherScore = total
        attempt.teacherMaxScore = maxScore
        attempt.teacherComment = overallComment
        attempt.gradedAt = Date()
        attempt.gradedBy = teacherName
        attempt.status = status

        if status == "graded" || status == "returned" {
            let reviewItem = LearningReviewItemModel(
                questionId: attempt.questionId,
                dueAt: Calendar.current.date(byAdding: .day, value: 2, to: Date()) ?? Date(),
                intervalDays: 2,
                ease: 2.1,
                lapseCount: 0,
                lastResult: total == maxScore
            )
            modelContext.insert(reviewItem)
        }

        try? modelContext.save()
    }
}

private let builtInPackJSON = """
{
  "packId": "builtin-elementary-lower",
  "version": 1,
  "title": "小1・小2 ベーシック学習パック",
  "locale": "ja-JP",
  "createdAt": "2026-03-02T00:00:00Z",
  "createdBy": "VIUK One",
  "subjects": [
    {
      "subjectId": "math",
      "name": "算数",
      "units": [
        {
          "unitId": "math-mul-01",
          "name": "かけ算のきほん",
          "grade": "小3",
          "questions": [
            {
              "questionId": "11111111-1111-1111-1111-111111111111",
              "type": "mcq_single",
              "stem": "6 × 4 のこたえは どれ？",
              "choices": ["10", "24", "18", "28"],
              "answerIndex": 1,
              "explanation": "6 を4回たすと 24 です。",
              "tags": ["かけ算", "九九"],
              "difficulty": 1
            },
            {
              "questionId": "22222222-2222-2222-2222-222222222222",
              "type": "fill_blank",
              "stemTemplate": "3こずつ 4さらに のせると、ぜんぶで {a} こです。",
              "blanks": [
                {
                  "blankId": "a",
                  "accept": ["12"],
                  "normalize": { "ignoreSpaces": true, "caseInsensitive": true }
                }
              ],
              "explanation": "3 × 4 = 12 なので 12こです。",
              "tags": ["かけ算", "文章題"],
              "difficulty": 1
            },
            {
              "questionId": "12121212-1212-1212-1212-121212121212",
              "type": "mcq_single",
              "stem": "5 × 3 の こたえは どれ？",
              "choices": ["8", "15", "10", "12"],
              "answerIndex": 1,
              "explanation": "5 を3回たすと 15 です。",
              "tags": ["かけ算", "九九"],
              "difficulty": 1
            },
            {
              "questionId": "13131313-1313-1313-1313-131313131313",
              "type": "mcq_single",
              "stem": "2 × 9 の こたえは どれ？",
              "choices": ["11", "18", "16", "20"],
              "answerIndex": 1,
              "explanation": "2 が9こで 18 です。",
              "tags": ["かけ算", "九九"],
              "difficulty": 1
            }
          ]
        },
        {
          "unitId": "math-fraction-01",
          "name": "分数のきほん",
          "grade": "小4",
          "questions": [
            {
              "questionId": "33333333-3333-3333-3333-333333333333",
              "type": "mcq_single",
              "stem": "二分の一 と おなじ大きさの分数を えらびましょう。",
              "choices": ["二分の二", "四分の二", "四分の一", "三分の一"],
              "answerIndex": 1,
              "explanation": "ぶんぼと ぶんしを 同じ数で かけると、同じ大きさの分数ができます。",
              "tags": ["分数", "同じ大きさ"],
              "difficulty": 2
            },
            {
              "questionId": "34343434-3434-3434-3434-343434343434",
              "type": "mcq_single",
              "stem": "四分の三 と くらべて、四分の一 は どうですか。",
              "choices": ["同じ大きさ", "四分の一のほうが小さい", "四分の一のほうが大きい", "くらべられない"],
              "answerIndex": 1,
              "explanation": "同じぶんぼなら、ぶんしが小さいほうが小さいです。",
              "tags": ["分数", "くらべ方"],
              "difficulty": 2
            },
            {
              "questionId": "35353535-3535-3535-3535-353535353535",
              "type": "mcq_single",
              "stem": "四分の四 は いくつと同じですか。",
              "choices": ["二分の一", "1", "4", "0"],
              "answerIndex": 1,
              "explanation": "同じ大きさに分けた 4こ全部なので 1です。",
              "tags": ["分数", "基本"],
              "difficulty": 2
            }
          ]
        }
      ]
    },
    {
      "subjectId": "japanese",
      "name": "国語",
      "units": [
        {
          "unitId": "jp-kanji-01",
          "name": "かん字とことば",
          "grade": "小2",
          "questions": [
            {
              "questionId": "66666666-6666-6666-6666-666666666666",
              "type": "mcq_single",
              "stem": "『あおい そら』の『あおい』を かん字で えらぼう。",
              "choices": ["赤い", "青い", "白い", "早い"],
              "answerIndex": 1,
              "explanation": "『あおい』は『青い』と書きます。",
              "tags": ["かん字", "ことば"],
              "difficulty": 1
            },
            {
              "questionId": "68686868-6868-6868-6868-686868686868",
              "type": "mcq_single",
              "stem": "『はやい でんしゃ』の『はやい』を えらぼう。",
              "choices": ["早い", "速い", "青い", "多い"],
              "answerIndex": 1,
              "explanation": "のりもののスピードは『速い』を使います。",
              "tags": ["ことば", "かん字"],
              "difficulty": 2
            },
            {
              "questionId": "69696969-6969-6969-6969-696969696969",
              "type": "mcq_single",
              "stem": "『しろい くも』の『しろい』を かん字で えらぼう。",
              "choices": ["百い", "白い", "自い", "日い"],
              "answerIndex": 1,
              "explanation": "『しろい』は『白い』と書きます。",
              "tags": ["かん字", "ことば"],
              "difficulty": 1
            }
          ]
        },
        {
          "unitId": "jp-write-01",
          "name": "せつめいを かいてみよう",
          "grade": "小4",
          "questions": [
            {
              "questionId": "77777777-7777-7777-7777-777777777777",
              "type": "essay",
              "stem": "学校でたのしかったことを 70字から120字で せつめいしましょう。",
              "constraints": { "minChars": 70, "maxChars": 120 },
              "maxScore": 5,
              "rubric": [
                { "key": "できごとの せつめい", "points": 2 },
                { "key": "じゅんばん", "points": 2 },
                { "key": "気もち", "points": 1 }
              ],
              "modelAnswer": "休み時間に友だちとドッジボールをしました。さいしょはあたらないか心配でしたが、声をかけ合って楽しくできました。力を合わせることの大切さを感じました。",
              "explanation": "何をしたか、どう感じたかを じゅんばんに書くと伝わりやすくなります。",
              "tags": ["作文", "記述"],
              "difficulty": 2
            }
          ]
        }
      ]
    }
  ]
}
"""

private let builtInMiddleElementaryPackJSON = """
{
  "packId": "builtin-elementary-middle",
  "version": 1,
  "title": "小3・小4 スタンダード学習パック",
  "locale": "ja-JP",
  "createdAt": "2026-03-02T00:00:00Z",
  "createdBy": "VIUK One",
  "subjects": [
    {
      "subjectId": "math",
      "name": "算数",
      "units": [
        {
          "unitId": "math-division-01",
          "name": "わり算のきまり",
          "grade": "小3",
          "questions": [
            {
              "questionId": "88888888-8888-8888-8888-888888888888",
              "type": "mcq_single",
              "stem": "24 ÷ 6 の こたえは どれ？",
              "choices": ["3", "4", "5", "6"],
              "answerIndex": 1,
              "explanation": "6 × 4 = 24 なので 4 です。",
              "tags": ["わり算", "計算"],
              "difficulty": 2
            },
            {
              "questionId": "89898989-8989-8989-8989-898989898989",
              "type": "mcq_single",
              "stem": "18 ÷ 3 の こたえは どれ？",
              "choices": ["5", "6", "7", "8"],
              "answerIndex": 1,
              "explanation": "3 × 6 = 18 なので 6 です。",
              "tags": ["わり算", "計算"],
              "difficulty": 2
            },
            {
              "questionId": "80808080-8080-8080-8080-808080808080",
              "type": "mcq_single",
              "stem": "16 ÷ 4 の こたえは どれ？",
              "choices": ["2", "3", "4", "5"],
              "answerIndex": 2,
              "explanation": "4 × 4 = 16 なので 4 です。",
              "tags": ["わり算", "計算"],
              "difficulty": 2
            },
            {
              "questionId": "81818181-8181-8181-8181-818181818181",
              "type": "mcq_single",
              "stem": "21 ÷ 7 の こたえは どれ？",
              "choices": ["2", "3", "4", "5"],
              "answerIndex": 1,
              "explanation": "7 × 3 = 21 なので 3 です。",
              "tags": ["わり算", "計算"],
              "difficulty": 2
            },
            {
              "questionId": "82828282-8282-8282-8282-828282828282",
              "type": "mcq_single",
              "stem": "30この あめを 5人で 同じ数ずつ わけると、1人ぶんは いくつ？",
              "choices": ["5こ", "6こ", "7こ", "8こ"],
              "answerIndex": 1,
              "explanation": "30 ÷ 5 = 6 なので、1人ぶんは 6こです。",
              "tags": ["わり算", "文章題"],
              "difficulty": 2
            }
          ]
        },
        {
          "unitId": "math-circle-01",
          "name": "円と玉の数",
          "grade": "小3",
          "questions": [
            {
              "questionId": "90909090-9090-9090-9090-909090909090",
              "type": "mcq_single",
              "stem": "まるが 3れつに 4こずつ あります。ぜんぶで いくつ？",
              "choices": ["7こ", "10こ", "12こ", "14こ"],
              "answerIndex": 2,
              "explanation": "4こ が 3れつ なので、4 × 3 = 12 です。",
              "tags": ["かけ算", "図"],
              "difficulty": 2
            },
            {
              "questionId": "91909090-9090-9090-9090-909090909090",
              "type": "mcq_single",
              "stem": "12この 玉を 3人で 同じ数ずつ 分けると、1人ぶんは いくつ？",
              "choices": ["3こ", "4こ", "5こ", "6こ"],
              "answerIndex": 1,
              "explanation": "12 ÷ 3 = 4 なので、1人ぶんは 4こです。",
              "tags": ["わり算", "文章題"],
              "difficulty": 2
            },
            {
              "questionId": "92909090-9090-9090-9090-909090909090",
              "type": "mcq_single",
              "stem": "5こ 入った はこが 2つ あります。ぜんぶで いくつ？",
              "choices": ["7こ", "8こ", "9こ", "10こ"],
              "answerIndex": 3,
              "explanation": "5こ が 2つ なので、5 + 5 = 10 です。",
              "tags": ["かけ算", "文章題"],
              "difficulty": 1
            },
            {
              "questionId": "93909090-9090-9090-9090-909090909090",
              "type": "mcq_single",
              "stem": "18この おはじきを 6人で 分けると、1人ぶんは いくつ？",
              "choices": ["2こ", "3こ", "4こ", "5こ"],
              "answerIndex": 1,
              "explanation": "18 ÷ 6 = 3 です。",
              "tags": ["わり算", "計算"],
              "difficulty": 2
            },
            {
              "questionId": "94909090-9090-9090-9090-909090909090",
              "type": "mcq_single",
              "stem": "4こずつの まとまりが 4つ あります。ぜんぶで いくつ？",
              "choices": ["8こ", "12こ", "16こ", "20こ"],
              "answerIndex": 2,
              "explanation": "4 × 4 = 16 です。",
              "tags": ["かけ算", "計算"],
              "difficulty": 2
            }
          ]
        }
      ]
    },
    {
      "subjectId": "japanese",
      "name": "国語",
      "units": [
        {
          "unitId": "jp-connect-01",
          "name": "ことばの つながり",
          "grade": "小3",
          "questions": [
            {
              "questionId": "83838383-8383-8383-8383-838383838383",
              "type": "mcq_single",
              "stem": "『海』の 読み方は どれ？",
              "choices": ["うみ", "そら", "かわ", "やま"],
              "answerIndex": 0,
              "explanation": "『海』は『うみ』と読みます。",
              "tags": ["国語", "漢字"],
              "difficulty": 1
            },
            {
              "questionId": "84848484-8484-8484-8484-848484848484",
              "type": "mcq_single",
              "stem": "『強い』と 反対に 近い ことばは どれ？",
              "choices": ["はやい", "よわい", "おもい", "たかい"],
              "answerIndex": 1,
              "explanation": "『強い』の 反対に 近い ことばは『よわい』です。",
              "tags": ["国語", "ことば"],
              "difficulty": 1
            },
            {
              "questionId": "85858585-8585-8585-8585-858585858585",
              "type": "mcq_single",
              "stem": "文の おわりに つける しるしとして よく 使うのは どれ？",
              "choices": ["。", "、", "ー", "・"],
              "answerIndex": 0,
              "explanation": "文の おわりには『。』を つけます。",
              "tags": ["国語", "文"],
              "difficulty": 1
            },
            {
              "questionId": "86868686-8686-8686-8686-868686868686",
              "type": "mcq_single",
              "stem": "『はしる』を かん字で 書いた ものは どれ？",
              "choices": ["起る", "走る", "歩る", "速る"],
              "answerIndex": 1,
              "explanation": "『はしる』は『走る』と 書きます。",
              "tags": ["国語", "漢字"],
              "difficulty": 2
            }
          ]
        },
        {
          "unitId": "jp-read-03",
          "name": "文の つづき方",
          "grade": "小3",
          "questions": [
            {
              "questionId": "87878787-8787-8787-8787-878787878787",
              "type": "mcq_single",
              "stem": "『だから』の あとに つながりやすい 文は どれ？",
              "choices": ["わたしは ねました。", "つぎに りゆうを いう文。", "空は 青いです。", "りんごを 2こ かいました。"],
              "answerIndex": 1,
              "explanation": "『だから』は、前の文をうけて けつろんを いうときに 使います。",
              "tags": ["国語", "文"],
              "difficulty": 2
            },
            {
              "questionId": "88878787-8787-8787-8787-878787878787",
              "type": "mcq_single",
              "stem": "『うれしい』気もちに 近い ことばは どれ？",
              "choices": ["かなしい", "たのしい", "いたい", "さむい"],
              "answerIndex": 1,
              "explanation": "『たのしい』は『うれしい』気もちに 近い ことばです。",
              "tags": ["国語", "ことば"],
              "difficulty": 1
            },
            {
              "questionId": "89878787-8787-8787-8787-878787878787",
              "type": "mcq_single",
              "stem": "『花が さく。』の『さく』を かん字で 書いたものは どれ？",
              "choices": ["先く", "開く", "咲く", "作く"],
              "answerIndex": 2,
              "explanation": "花が さく は『咲く』です。",
              "tags": ["国語", "漢字"],
              "difficulty": 2
            },
            {
              "questionId": "90878787-8787-8787-8787-878787878787",
              "type": "mcq_single",
              "stem": "お話を 読んだあと、いちばん 先に たしかめると よいのは どれ？",
              "choices": ["だれが 出てきたか", "えんぴつの 長さ", "へやの 色", "天気だけ"],
              "answerIndex": 0,
              "explanation": "登場人物を たしかめると、お話の ないようが わかりやすいです。",
              "tags": ["国語", "読解"],
              "difficulty": 2
            },
            {
              "questionId": "91878787-8787-8787-8787-878787878787",
              "type": "mcq_single",
              "stem": "文の とちゅうで 少し くぎりたい ときに 使う しるしは どれ？",
              "choices": ["。", "、", "！", "？"],
              "answerIndex": 1,
              "explanation": "文の とちゅうで くぎるときは『、』を 使います。",
              "tags": ["国語", "文"],
              "difficulty": 1
            }
          ]
        }
      ]
    },
    {
      "subjectId": "science",
      "name": "理科",
      "units": [
        {
          "unitId": "science-sun-01",
          "name": "太陽とかげ",
          "grade": "小3",
          "questions": [
            {
              "questionId": "99999999-9999-9999-9999-999999999999",
              "type": "mcq_single",
              "stem": "太陽がうごくように見えると、かげは どうなる？",
              "choices": ["同じ向きのまま", "向きがかわる", "短くならない"],
              "answerIndex": 1,
              "explanation": "太陽の位置がかわると、かげの向きもかわります。",
              "tags": ["太陽", "かげ"],
              "difficulty": 2
            },
            {
              "questionId": "91919191-9191-9191-9191-919191919191",
              "type": "mcq_single",
              "stem": "昼のかげは、朝にくらべると どうなりやすい？",
              "choices": ["長くなる", "短くなる", "なくなる", "色がかわる"],
              "answerIndex": 1,
              "explanation": "太陽が高いところにある昼は、かげが短くなりやすいです。",
              "tags": ["太陽", "観察"],
              "difficulty": 2
            },
            {
              "questionId": "92929292-9292-9292-9292-929292929292",
              "type": "mcq_single",
              "stem": "かげをしらべるには、何をつづけて見るとよい？",
              "choices": ["同じ場所", "毎回ちがう場所", "夜だけ", "雨の日だけ"],
              "answerIndex": 0,
              "explanation": "同じ場所で時間ごとに見ると、かげの変化がわかりやすいです。",
              "tags": ["観察", "かげ"],
              "difficulty": 2
            },
            {
              "questionId": "93939393-9393-9393-9393-939393939393",
              "type": "mcq_single",
              "stem": "夕方の かげは、昼より どうなりやすい？",
              "choices": ["短くなる", "長くなる", "丸くなる", "見えなくなる"],
              "answerIndex": 1,
              "explanation": "夕方は 太陽が 低くなるので、かげが 長くなりやすいです。",
              "tags": ["太陽", "かげ"],
              "difficulty": 2
            },
            {
              "questionId": "94949494-9494-9494-9494-949494949494",
              "type": "mcq_single",
              "stem": "かげの 方向を 調べるときに いちばん 大切なのは どれ？",
              "choices": ["時間を たしかめる", "毎回 走る", "紙を ぬらす", "目を とじる"],
              "answerIndex": 0,
              "explanation": "時間ごとに 記録すると、かげの 変わり方が わかりやすいです。",
              "tags": ["観察", "記録"],
              "difficulty": 2
            }
          ]
        },
        {
          "unitId": "science-plant-01",
          "name": "しょくぶつの 育ち",
          "grade": "小3",
          "questions": [
            {
              "questionId": "95959595-9595-9595-9595-959595959595",
              "type": "mcq_single",
              "stem": "たねから めが 出た あとは、何が のびやすい？",
              "choices": ["ね や くき", "石", "えんぴつ", "雲"],
              "answerIndex": 0,
              "explanation": "たねから めが出ると、ね や くきが のびていきます。",
              "tags": ["植物", "観察"],
              "difficulty": 1
            },
            {
              "questionId": "96959595-9595-9595-9595-959595959595",
              "type": "mcq_single",
              "stem": "しょくぶつを 育てる ときに たいせつな ものは どれ？",
              "choices": ["水", "けしごむ", "じょうぎ", "くつ"],
              "answerIndex": 0,
              "explanation": "しょくぶつには 水が ひつようです。",
              "tags": ["植物", "育てる"],
              "difficulty": 1
            },
            {
              "questionId": "97959595-9595-9595-9595-959595959595",
              "type": "mcq_single",
              "stem": "日あたりの よい ばしょに ある しょくぶつは、どうなりやすい？",
              "choices": ["元気に 育ちやすい", "すぐ 石になる", "夜だけ 育つ", "色が なくなる"], 
              "answerIndex": 0,
              "explanation": "日あたりが よいと、しょくぶつは 元気に 育ちやすいです。",
              "tags": ["植物", "日光"],
              "difficulty": 1
            },
            {
              "questionId": "98959595-9595-9595-9595-959595959595",
              "type": "mcq_single",
              "stem": "しょくぶつの 育ち方を くらべるには、何を すると よい？",
              "choices": ["毎日 きろくする", "何も 見ない", "毎回 ちがう たねを まく", "土を すてる"],
              "answerIndex": 0,
              "explanation": "毎日 きろくすると、育ち方の ちがいが わかります。",
              "tags": ["植物", "記録"],
              "difficulty": 2
            },
            {
              "questionId": "99959595-9595-9595-9595-959595959595",
              "type": "mcq_single",
              "stem": "葉の 数が ふえてきたら、しょくぶつは どうしている？",
              "choices": ["育っている", "止まっている", "石に なる", "小さく もどる"],
              "answerIndex": 0,
              "explanation": "葉が ふえるのは、しょくぶつが 育っている しるしです。",
              "tags": ["植物", "観察"],
              "difficulty": 1
            }
          ]
        }
      ]
    },
    {
      "subjectId": "social",
      "name": "社会",
      "units": [
        {
          "unitId": "social-town-01",
          "name": "市のようす",
          "grade": "小3",
          "questions": [
            {
              "questionId": "a1a1a1a1-a1a1-a1a1-a1a1-a1a1a1a1a1a1",
              "type": "mcq_single",
              "stem": "市の地図で 学校や駅を しらべるときに 役立つのは どれ？",
              "choices": ["地図記号", "かさ", "えんぴつだけ", "音楽"],
              "answerIndex": 0,
              "explanation": "地図記号を 見ると、どこに 何があるか わかりやすいです。",
              "tags": ["社会", "地図"],
              "difficulty": 2
            },
            {
              "questionId": "a2a2a2a2-a2a2-a2a2-a2a2-a2a2a2a2a2a2",
              "type": "mcq_single",
              "stem": "市の中で 人が 多く あつまりやすい ところは どれ？",
              "choices": ["駅の近く", "山の上だけ", "海の中", "森の奥だけ"],
              "answerIndex": 0,
              "explanation": "駅の近くは 人や 店が あつまりやすいです。",
              "tags": ["社会", "町"],
              "difficulty": 2
            },
            {
              "questionId": "a3a3a3a3-a3a3-a3a3-a3a3-a3a3a3a3a3a3",
              "type": "mcq_single",
              "stem": "市のようすを しらべる 学習で たいせつなのは どれ？",
              "choices": ["見たことを 記ろくする", "何も 見ない", "地図を すてる", "毎回 ちがう町を えらぶだけ"],
              "answerIndex": 0,
              "explanation": "見つけたことを 記ろくすると、市のようすが まとまりやすいです。",
              "tags": ["社会", "見学"],
              "difficulty": 2
            }
          ]
        },
        {
          "unitId": "social-store-01",
          "name": "はたらく 人と 店",
          "grade": "小3",
          "questions": [
            {
              "questionId": "a4a4a4a4-a4a4-a4a4-a4a4-a4a4a4a4a4a4",
              "type": "mcq_single",
              "stem": "お店の 人が している くふうとして 近いのは どれ？",
              "choices": ["品物を わかりやすく ならべる", "毎日 店を かくす", "何も うらない", "店を くらくするだけ"],
              "answerIndex": 0,
              "explanation": "品物を わかりやすく ならべると、買う人に つたわりやすいです。",
              "tags": ["社会", "店"],
              "difficulty": 2
            },
            {
              "questionId": "a5a5a5a5-a5a5-a5a5-a5a5-a5a5a5a5a5a5",
              "type": "mcq_single",
              "stem": "お店に たくさん 人が 来る じかんを しらべるとき、何が 役立つ？",
              "choices": ["見たことを 記ろくする", "何も 見ない", "店名を かえるだけ", "毎日 ねるだけ"],
              "answerIndex": 0,
              "explanation": "時間ごとの ようすを 記ろくすると、ちがいが わかります。",
              "tags": ["社会", "見学"],
              "difficulty": 2
            },
            {
              "questionId": "a6a6a6a6-a6a6-a6a6-a6a6-a6a6a6a6a6a6",
              "type": "mcq_single",
              "stem": "お店の 人が 『いらっしゃいませ』と いうのは、なぜ？",
              "choices": ["お客さんを むかえるため", "電気を つけるため", "商品を かくすため", "地図を なくすため"],
              "answerIndex": 0,
              "explanation": "あいさつで お客さんを むかえる ためです。",
              "tags": ["社会", "店"],
              "difficulty": 1
            },
            {
              "questionId": "a7a7a7a7-a7a7-a7a7-a7a7-a7a7a7a7a7a7",
              "type": "mcq_single",
              "stem": "近くの 店を しらべる 学習で たいせつなのは どれ？",
              "choices": ["人の はたらきを 見る", "名前だけ 見る", "空だけ 見る", "何も 書かない"],
              "answerIndex": 0,
              "explanation": "店の 人が どんな はたらきを しているか 見ることが たいせつです。",
              "tags": ["社会", "見学"],
              "difficulty": 2
            },
            {
              "questionId": "a8a8a8a8-a8a8-a8a8-a8a8-a8a8a8a8a8a8",
              "type": "mcq_single",
              "stem": "お店で 品物の ねだんが 書いてあると、どうなる？",
              "choices": ["えらびやすく なる", "字が 消える", "地図に なる", "電気が 消える"],
              "answerIndex": 0,
              "explanation": "ねだんが わかると、買う人が えらびやすく なります。",
              "tags": ["社会", "店"],
              "difficulty": 1
            }
          ]
        },
        {
          "unitId": "social-map-01",
          "name": "地図の見方",
          "grade": "小4",
          "questions": [
            {
              "questionId": "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa",
              "type": "mcq_single",
              "stem": "地図で、上のほうは たいてい どの方角ですか。",
              "choices": ["北", "南", "東", "西"],
              "answerIndex": 0,
              "explanation": "多くの地図では、上が北です。",
              "tags": ["地図", "方角"],
              "difficulty": 2
            },
            {
              "questionId": "abababab-abab-abab-abab-abababababab",
              "type": "mcq_single",
              "stem": "地図記号は、何をわかりやすくするために ありますか。",
              "choices": ["建物や場所を見つけやすくするため", "色をぬるため", "紙を大きくするため", "方角をなくすため"],
              "answerIndex": 0,
              "explanation": "地図記号があると、学校や郵便局などを見つけやすくなります。",
              "tags": ["地図", "地図記号"],
              "difficulty": 2
            },
            {
              "questionId": "acacacac-acac-acac-acac-acacacacacac",
              "type": "mcq_single",
              "stem": "地図で 右のほうは、たいてい どの方角ですか。",
              "choices": ["北", "南", "東", "西"],
              "answerIndex": 2,
              "explanation": "多くの地図では、右が東です。",
              "tags": ["地図", "方角"],
              "difficulty": 2
            }
          ]
        }
      ]
    }
  ]
}
"""

private let builtInUpperElementaryPackJSON = """
{
  "packId": "builtin-elementary-upper",
  "version": 1,
  "title": "小5・小6 チャレンジ学習パック",
  "locale": "ja-JP",
  "createdAt": "2026-03-02T00:00:00Z",
  "createdBy": "VIUK One",
  "subjects": [
    {
      "subjectId": "japanese",
      "name": "国語",
      "units": [
        {
          "unitId": "jp-reading-01",
          "name": "要点をまとめる",
          "grade": "小5",
          "questions": [
            {
              "questionId": "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb",
              "type": "essay",
              "stem": "読んだお話の大事なところを 80字から140字で まとめましょう。",
              "constraints": { "minChars": 80, "maxChars": 140 },
              "maxScore": 5,
              "rubric": [
                { "key": "大事な内容", "points": 2 },
                { "key": "順番", "points": 2 },
                { "key": "ことばづかい", "points": 1 }
              ],
              "modelAnswer": "登場人物がどんな出来事を経験し、最後にどう変わったかを、順序にそって短くまとめます。",
              "explanation": "中心となる出来事と結末を入れると伝わりやすくなります。",
              "tags": ["読解", "要約"],
              "difficulty": 3
            }
          ]
        }
      ]
    },
    {
      "subjectId": "science",
      "name": "理科",
      "units": [
        {
          "unitId": "science-electricity-01",
          "name": "電流のはたらき",
          "grade": "小5",
          "questions": [
            {
              "questionId": "cccccccc-cccc-cccc-cccc-cccccccccccc",
              "type": "mcq_single",
              "stem": "かん電池を2こ つなぐと、モーターは どうなりやすい？",
              "choices": ["回りにくくなる", "より速く回る", "止まる"],
              "answerIndex": 1,
              "explanation": "電池をふやすと、電流のはたらきが強くなることがあります。",
              "tags": ["電流", "実験"],
              "difficulty": 3
            },
            {
              "questionId": "cdcdcdcd-cdcd-cdcd-cdcd-cdcdcdcdcdcd",
              "type": "mcq_single",
              "stem": "電流を流すために、回路は どうなっているとよい？",
              "choices": ["とちゅうで切れている", "つながっている", "電池がない", "導線が1本もない"],
              "answerIndex": 1,
              "explanation": "回路がつながっていると、電流が流れます。",
              "tags": ["電流", "回路"],
              "difficulty": 3
            },
            {
              "questionId": "cececece-cece-cece-cece-cececececece",
              "type": "mcq_single",
              "stem": "電池をつなぐ向きが そろっていると、どうなりやすい？",
              "choices": ["はたらきが強くなる", "光が消えるだけ", "回路がなくなる", "何もかわらない"],
              "answerIndex": 0,
              "explanation": "向きをそろえてつなぐと、はたらきが強くなることがあります。",
              "tags": ["電流", "電池"],
              "difficulty": 3
            }
          ]
        }
      ]
    },
    {
      "subjectId": "social",
      "name": "社会",
      "units": [
        {
          "unitId": "social-industry-01",
          "name": "日本の工業",
          "grade": "小5",
          "questions": [
            {
              "questionId": "dddddddd-dddd-dddd-dddd-dddddddddddd",
              "type": "mcq_multi",
              "stem": "工場が海の近くにあると べんりなことを すべて えらびましょう。",
              "choices": ["大きな船で ものを運びやすい", "山の上より平らな土地が多い", "いつも雪がふらない", "港を使いやすい"],
              "answerIndices": [0, 1, 3],
              "explanation": "海辺の工業地帯は、港や平らな土地を利用しやすいです。",
              "tags": ["工業", "地理"],
              "difficulty": 3,
              "scoring": { "mode": "all_or_nothing" }
            },
            {
              "questionId": "dededede-dede-dede-dede-dededededede",
              "type": "mcq_single",
              "stem": "工場で作られたものを 多くの場所へ運ぶのに 役立つのは どれ？",
              "choices": ["港や道路", "公園だけ", "山の上だけ", "畑だけ"],
              "answerIndex": 0,
              "explanation": "港や道路があると、たくさんの品物を運びやすくなります。",
              "tags": ["工業", "運ぶ"],
              "difficulty": 3
            },
            {
              "questionId": "dfdfdfdf-dfdf-dfdf-dfdf-dfdfdfdfdfdf",
              "type": "mcq_single",
              "stem": "工業がさかんな場所で 大切なのは どれ？",
              "choices": ["運ぶ手だん", "雪あそびだけ", "山の高さだけ", "木の本数だけ"],
              "answerIndex": 0,
              "explanation": "作ったものを運ぶために、港や道路などが大切です。",
              "tags": ["工業", "地理"],
              "difficulty": 3
            }
          ]
        }
      ]
    }
  ]
}
"""

private let builtInZipSubjectJSON = """
{
  "subjectId": "math",
  "name": "算数",
  "unitFiles": ["units/math-add-01.json", "units/math-frac-01.json"]
}
"""

private let builtInZipUnitQuadraticJSON = """
{
  "unitId": "math-add-01",
  "subjectId": "math",
  "name": "たし算とひき算",
  "grade": "小1",
  "questions": [
    {
      "questionId": "44444444-4444-4444-4444-444444444444",
      "type": "mcq_single",
      "stem": "8 ひく 3 は いくつ？",
      "choices": ["4", "5", "6"],
      "answerIndex": 1,
      "explanation": "8 から 3 をとると 5 です。",
      "tags": ["ひき算", "計算"],
      "difficulty": 1
    },
    {
      "questionId": "45454545-4545-4545-4545-454545454545",
      "type": "mcq_single",
      "stem": "7 たす 5 は いくつ？",
      "choices": ["11", "12", "13"],
      "answerIndex": 1,
      "explanation": "7 と 5 をあわせると 12 です。",
      "tags": ["たし算", "計算"],
      "difficulty": 1
    },
    {
      "questionId": "46464646-4646-4646-4646-464646464646",
      "type": "mcq_single",
      "stem": "9 ひく 4 は いくつ？",
      "choices": ["4", "5", "6"],
      "answerIndex": 1,
      "explanation": "9 から 4 をひくと 5 です。",
      "tags": ["ひき算", "計算"],
      "difficulty": 1
    }
  ]
}
"""

private let builtInZipUnitFunctionJSON = """
{
  "unitId": "math-frac-01",
  "subjectId": "math",
  "name": "分数に ふれよう",
  "grade": "小3",
  "questions": [
    {
      "questionId": "55555555-5555-5555-5555-555555555555",
      "type": "mcq_single",
      "stem": "四分の一 を 4こ あつめると、いくつになりますか。",
      "choices": ["二分の一", "1", "4", "四分の四こ"],
      "answerIndex": 1,
      "explanation": "四分の一 が 4こ そろうと 1になります。",
      "tags": ["分数", "基本"],
      "difficulty": 2
    },
    {
      "questionId": "56565656-5656-5656-5656-565656565656",
      "type": "mcq_single",
      "stem": "二分の一 より 大きいものは どれ？",
      "choices": ["四分の一", "四分の二", "四分の三", "四分の一と同じ"],
      "answerIndex": 2,
      "explanation": "四分の三 は、二分の一 より大きい分数です。",
      "tags": ["分数", "くらべ方"],
      "difficulty": 2
    },
    {
      "questionId": "57575757-5757-5757-5757-575757575757",
      "type": "mcq_single",
      "stem": "四分の二 は、どれと同じ大きさですか。",
      "choices": ["二分の一", "四分の一", "四分の三", "1"],
      "answerIndex": 0,
      "explanation": "四分の二 は、二分の一 と同じ大きさです。",
      "tags": ["分数", "同じ大きさ"],
      "difficulty": 2
    },
    {
      "questionId": "58585858-5858-5858-5858-585858585858",
      "type": "mcq_single",
      "stem": "三分の一 を 2こ あつめると、どれになりますか。",
      "choices": ["三分の二", "三分の一", "1", "二分の一"],
      "answerIndex": 0,
      "explanation": "三分の一 が 2こ なので、三分の二 です。",
      "tags": ["分数", "たし算"],
      "difficulty": 2
    },
    {
      "questionId": "59595959-5959-5959-5959-595959595959",
      "type": "mcq_single",
      "stem": "四分の三 と 四分の一 を あわせると、どうなりますか。",
      "choices": ["1", "二分の一", "四分の三", "四分の二"],
      "answerIndex": 0,
      "explanation": "四分の三 と 四分の一 を あわせると、四分の四 なので 1です。",
      "tags": ["分数", "たし算"],
      "difficulty": 2
    },
    {
      "questionId": "5a5a5a5a-5a5a-5a5a-5a5a-5a5a5a5a5a5a",
      "type": "mcq_single",
      "stem": "三分の三 は、どれと 同じですか。",
      "choices": ["二分の一", "1", "三分の一", "三分の二"],
      "answerIndex": 1,
      "explanation": "三分の三 は、1と 同じ 大きさです。",
      "tags": ["分数", "同じ大きさ"],
      "difficulty": 2
    },
    {
      "questionId": "5b5b5b5b-5b5b-5b5b-5b5b-5b5b5b5b5b5b",
      "type": "mcq_single",
      "stem": "四分の一 を 2こ あつめると、どれになりますか。",
      "choices": ["四分の三", "二分の一", "1", "三分の一"],
      "answerIndex": 1,
      "explanation": "四分の一 が 2こで、四分の二。二分の一 と同じです。",
      "tags": ["分数", "たし算"],
      "difficulty": 2
    },
    {
      "questionId": "5c5c5c5c-5c5c-5c5c-5c5c-5c5c5c5c5c5c",
      "type": "mcq_single",
      "stem": "二分の一 と 同じ 大きさを えらびましょう。",
      "choices": ["四分の一", "四分の二", "四分の三", "四分の四"],
      "answerIndex": 1,
      "explanation": "四分の二 は、二分の一 と同じ 大きさです。",
      "tags": ["分数", "くらべ方"],
      "difficulty": 2
    }
  ]
}
"""
