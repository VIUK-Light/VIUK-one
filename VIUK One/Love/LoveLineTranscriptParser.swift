/*
仕様:
- 役割: LINE 書き出しテキストを正規化メッセージ列へ変換する。
- 主な型: `LoveLineTranscriptParser`, `LoveLineTranscriptParseError`, `LoveParsedConversation`.
- 編集ポイント: LINE の日付/時刻書式や、複数形式への対応を広げるときに触る。
*/

import Foundation

enum LoveLineTranscriptParseError: LocalizedError {
    case emptyFile
    case unreadableFormat

    var errorDescription: String? {
        switch self {
        case .emptyFile:
            return "ファイルが空でした。LINE のトーク書き出しテキストを選んでください。"
        case .unreadableFormat:
            return "LINE の書き出し形式として読めませんでした。テキスト形式の書き出しを選んでください。"
        }
    }
}

struct LoveParsedConversation {
    let messages: [LoveTranscriptMessage]
    let participants: [String]
    let latestSpeaker: String?
    let snippet: String
}

struct LoveLineTranscriptParser {
    private let calendar = Calendar(identifier: .gregorian)

    func parse(rawTranscript: String) throws -> LoveParsedConversation {
        let trimmed = rawTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LoveLineTranscriptParseError.emptyFile }

        let lines = trimmed.components(separatedBy: .newlines)
        var currentDate: Date?
        var collected: [LoveTranscriptMessage] = []
        var participants = OrderedSet<String>()
        var parsedAnyMessage = false

        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .newlines)
            if line.trimmingCharacters(in: .whitespaces).isEmpty { continue }

            if let date = parseDateOnlyLine(line) {
                currentDate = date
                continue
            }

            if let entry = parseMessageLine(line, currentDate: currentDate) {
                parsedAnyMessage = true
                collected.append(entry)
                if !entry.isSystem {
                    participants.append(entry.speaker)
                }
                continue
            }

            if var last = collected.popLast() {
                last = LoveTranscriptMessage(
                    id: last.id,
                    speaker: last.speaker,
                    text: last.text + "\n" + line,
                    timestamp: last.timestamp,
                    isSystem: last.isSystem
                )
                collected.append(last)
            }
        }

        guard parsedAnyMessage, !collected.isEmpty else {
            throw LoveLineTranscriptParseError.unreadableFormat
        }

        let latestSpeaker = collected.last(where: { !$0.isSystem })?.speaker
        let snippet = collected
            .filter { !$0.isSystem }
            .suffix(4)
            .map { "\($0.speaker): \($0.text)" }
            .joined(separator: " / ")

        return LoveParsedConversation(
            messages: collected,
            participants: participants.values,
            latestSpeaker: latestSpeaker,
            snippet: String(snippet.prefix(180))
        )
    }

    private func parseDateOnlyLine(_ line: String) -> Date? {
        let normalized = line.replacingOccurrences(of: "\u{feff}", with: "")
        let formats = [
            "yyyy/MM/dd",
            "yyyy/MM/dd(E)",
            "yyyy/MM/dd(EEE)",
            "yyyy-MM-dd",
            "yyyy-MM-dd(E)",
            "yyyy-MM-dd(EEE)"
        ]

        let cleaned = normalized
            .replacingOccurrences(of: "（", with: "(")
            .replacingOccurrences(of: "）", with: ")")

        for format in formats {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "ja_JP")
            formatter.calendar = calendar
            formatter.dateFormat = format
            if let date = formatter.date(from: cleaned) {
                return calendar.startOfDay(for: date)
            }
        }
        return nil
    }

    private func parseMessageLine(_ line: String, currentDate: Date?) -> LoveTranscriptMessage? {
        let tabFields = line.components(separatedBy: "\t")
        if tabFields.count >= 3, let entry = makeMessage(fromFields: tabFields, currentDate: currentDate) {
            return entry
        }

        if let range = line.range(of: #"^\d{1,2}:\d{2}\s"#, options: .regularExpression) {
            let time = String(line[range]).trimmingCharacters(in: .whitespaces)
            let rest = String(line[range.upperBound...]).trimmingCharacters(in: .whitespaces)
            let speakerAndBody = rest.components(separatedBy: " : ")
            if speakerAndBody.count >= 2 {
                return buildMessage(
                    time: time,
                    speaker: speakerAndBody[0],
                    body: speakerAndBody.dropFirst().joined(separator: " : "),
                    currentDate: currentDate
                )
            }
        }

        return nil
    }

    private func makeMessage(fromFields fields: [String], currentDate: Date?) -> LoveTranscriptMessage? {
        if fields.count >= 4, let date = parseInlineDate(fields[0]), isTimeLike(fields[1]) {
            return buildMessage(
                time: fields[1],
                speaker: fields[2],
                body: fields.dropFirst(3).joined(separator: "\t"),
                currentDate: date
            )
        }

        guard let first = fields.first, isTimeLike(first), fields.count >= 3 else { return nil }
        return buildMessage(
            time: first,
            speaker: fields[1],
            body: fields.dropFirst(2).joined(separator: "\t"),
            currentDate: currentDate
        )
    }

    private func buildMessage(time: String, speaker: String, body: String, currentDate: Date?) -> LoveTranscriptMessage? {
        let normalizedSpeaker = speaker.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedBody = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedSpeaker.isEmpty, !normalizedBody.isEmpty else { return nil }

        return LoveTranscriptMessage(
            speaker: normalizedSpeaker,
            text: normalizedBody,
            timestamp: combine(date: currentDate, time: time),
            isSystem: normalizedSpeaker.contains("LINE") || normalizedSpeaker == "system"
        )
    }

    private func parseInlineDate(_ value: String) -> Date? {
        parseDateOnlyLine(value.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private func combine(date: Date?, time: String) -> Date? {
        guard let date else { return nil }
        let parts = time.split(separator: ":")
        guard parts.count == 2,
              let hour = Int(parts[0]),
              let minute = Int(parts[1]) else { return date }

        return calendar.date(
            bySettingHour: hour,
            minute: minute,
            second: 0,
            of: date
        )
    }

    private func isTimeLike(_ value: String) -> Bool {
        value.range(of: #"^\d{1,2}:\d{2}$"#, options: .regularExpression) != nil
    }
}

private struct OrderedSet<Element: Hashable> {
    private(set) var values: [Element] = []
    private var set = Set<Element>()

    mutating func append(_ element: Element) {
        guard set.insert(element).inserted else { return }
        values.append(element)
    }
}
