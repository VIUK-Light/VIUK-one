/*
仕様:
- 役割: ブロックされた1件の詳細理由と判定内容を表示する。
- 主な型: `BlockDetailView`.
- 編集ポイント: ブロック理由の見せ方、保護者向け詳細情報、表示順を変えるときに触る。
*/
//
//  Untitled 4.swift
//  SafeKids Search
//
//  Created by 日隈奏斗 on 2025/11/09.
//
import SwiftUI
import WebKit
import CryptoKit
import Combine

struct BlockDetailView: View {
    let record: BlockRecord
    @Environment(\.presentationMode) private var presentationMode

    private var severityColor: Color {
        if record.confidence >= 0.8 { return SafeBrowserToken.safetyDanger }
        if record.confidence >= 0.5 { return SafeBrowserToken.safetyWarn }
        return SafeBrowserToken.brandTrust
    }

    private var severityColorSoft: Color {
        if record.confidence >= 0.8 { return SafeBrowserToken.safetyDangerSoft }
        if record.confidence >= 0.5 { return SafeBrowserToken.safetyWarnSoft }
        return SafeBrowserToken.brandTrustSoft
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                heroBanner
                meaningCard
                detectionInfoCard
                keywordsCard
                urlCard
            }
            .padding(20)
            .frame(maxWidth: 640, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Color.appCanvasBackground)
        .navigationTitle("ブロック詳細")
        .viukAdaptiveSheetSizing(minWidth: 560, minHeight: 520)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("閉じる") {
                    presentationMode.wrappedValue.dismiss()
                }
            }
        }
    }

    // MARK: - Hero Banner

    private var heroBanner: some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(severityColorSoft)
                    .frame(width: 56, height: 56)
                Image(systemName: "exclamationmark.octagon.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundColor(severityColor)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("ブロック理由")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                    .textCase(.uppercase)
                Text(record.category)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.primary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                Text("信頼度")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.secondary)
                    .textCase(.uppercase)
                Text("\(Int(record.confidence * 100))%")
                    .font(.system(size: 22, weight: .bold).monospacedDigit())
                    .foregroundColor(severityColor)
            }
        }
        .padding(16)
        .safeBrowserCard(
            cornerRadius: SafeBrowserToken.radiusL,
            border: severityColor.opacity(0.22)
        )
    }

    // MARK: - Meaning

    private var meaningCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionLabel("用語の意味", icon: "questionmark.circle.fill", color: SafeBrowserToken.brandTrust)
            VStack(spacing: 12) {
                explanationRow(
                    title: "一致した語",
                    message: "ページ内や URL で見つかった、ブロック判定のきっかけになった語句です。"
                )
                explanationRow(
                    title: "検出方法",
                    message: "既知の危険パターンに一致したか、未知の内容を安全判定で止めたかを示します。"
                )
                explanationRow(
                    title: "ブロック方法",
                    message: "URL で止めたのか、ページ内容を読んで止めたのかなど、止め方の種類です。"
                )
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .safeBrowserSoftRow(cornerRadius: SafeBrowserToken.radiusM)
        }
    }

    // MARK: - Detection Info

    private var detectionInfoCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionLabel("検出情報", icon: "magnifyingglass.circle.fill", color: SafeBrowserToken.brandWarm)
            VStack(spacing: 10) {
                infoRow(label: "ブロック方法", value: record.blockType, icon: "shield.fill", color: SafeBrowserToken.brandTrust)
                infoRow(label: "脅威の種類", value: record.detectionMethod, icon: "sparkles", color: SafeBrowserToken.brandWarm)
                infoRow(label: "信頼度", value: "\(Int(record.confidence * 100))%", icon: "gauge", color: severityColor)
                infoRow(label: "検出時間", value: record.detectionTime, icon: "clock.fill", color: SafeBrowserToken.brandTrust)
                infoRow(label: "日時", value: record.formattedDate, icon: "calendar", color: SafeBrowserToken.brandTrust)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .safeBrowserCard(cornerRadius: SafeBrowserToken.radiusM)
        }
    }

    // MARK: - Keywords

    @ViewBuilder
    private var keywordsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionLabel(
                record.matchedKeywords.isEmpty ? "一致した語" : "検出されたキーワード",
                icon: "key.fill",
                color: SafeBrowserToken.safetyDanger
            )
            if record.matchedKeywords.isEmpty {
                Text("今回は URL ルールや安全判定で止めているため、表示できる一致語はありません。")
                    .font(.system(size: 12.5))
                    .foregroundColor(.secondary)
                    .lineSpacing(3)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .safeBrowserSoftRow(cornerRadius: SafeBrowserToken.radiusM)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(record.matchedKeywords, id: \.self) { keyword in
                            Text(keyword)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(SafeBrowserToken.safetyDanger)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(SafeBrowserToken.safetyDangerSoft)
                                )
                                .overlay(
                                    Capsule(style: .continuous)
                                        .stroke(SafeBrowserToken.safetyDanger.opacity(0.28), lineWidth: 1)
                                )
                        }
                    }
                    .padding(.vertical, 4)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .safeBrowserCard(cornerRadius: SafeBrowserToken.radiusM)
            }
        }
    }

    // MARK: - URL

    private var urlCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionLabel("ブロックされた URL", icon: "link.circle.fill", color: SafeBrowserToken.brandTrust)
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "globe")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.secondary)
                    .padding(.top, 2)
                Text(record.url)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundColor(.primary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .safeBrowserSoftRow(cornerRadius: SafeBrowserToken.radiusM)
        }
    }

    // MARK: - Helpers

    private func sectionLabel(_ text: String, icon: String, color: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(color)
            Text(text)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.secondary)
                .textCase(.uppercase)
        }
    }

    private func explanationRow(title: String, message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(SafeBrowserToken.brandTrust)
                .frame(width: 6, height: 6)
                .padding(.top, 6)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(.primary)
                Text(message)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    private func infoRow(label: String, value: String, icon: String, color: Color) -> some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(color.opacity(0.16))
                    .frame(width: 30, height: 30)
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(color)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                    .textCase(.uppercase)
                Text(value)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.primary)
                    .textSelection(.enabled)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }
}
