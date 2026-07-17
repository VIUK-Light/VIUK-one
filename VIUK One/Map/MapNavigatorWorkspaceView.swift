/*
仕様:
- 役割: VIUK One 内の地図・ナビワークスペース本体。目的地検索、経由地、ルート確認、案内UIをまとめる。
- 主な型: `VIUKMapWorkspaceView`.
- 編集ポイント: 地図UI、オーバーレイ、ナビ導線、操作ボタンを変えるときに触る。
*/

import SwiftUI
import MapKit

struct VIUKMapWorkspaceView: View {
    private enum SearchTarget: String, CaseIterable, Identifiable {
        case destination
        case waypoint

        var id: String { rawValue }
        var title: String {
            switch self {
            case .destination: return "目的地"
            case .waypoint: return "経由地"
            }
        }
    }

    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var nav = MapNavigationEngine()
    @State private var query = ""
    @State private var searchTarget: SearchTarget = .destination
    @State private var isDestinationEditing = false
    @State private var isPreviewDetailsExpanded = false
    @FocusState private var isSearchFieldFocused: Bool
#if DEBUG
    @State private var isDebugSheetPresented = false
    @State private var debugSpeedInput = "30"
#endif
    private struct InstructionBadge: Identifiable {
        let id: String
        let text: String
        let symbol: String
        let tint: Color
        let roadNumber: String?
    }

    private var isNavigating: Bool {
        nav.presentationMode == .guiding || nav.presentationMode == .arrived
    }

    private var isRoutePreviewing: Bool {
        nav.presentationMode == .preview
    }

    private var isSearchOverlayVisible: Bool {
        nav.presentationMode == .idle
            || isDestinationEditing
            || isSearchFieldFocused
            || !nav.searchCandidates.isEmpty
    }

    private var controlsBottomPadding: CGFloat {
        if isNavigating { return 188 }
        if isRoutePreviewing { return 220 }
        return 28
    }

    private var secondaryPanelBackground: Color {
        #if os(macOS)
        return Color(nsColor: .controlBackgroundColor)
        #else
        return Color(.secondarySystemBackground)
        #endif
    }

    private var primaryPanelBackground: Color {
        #if os(macOS)
        return Color(nsColor: .windowBackgroundColor)
        #else
        return Color(.systemBackground)
        #endif
    }

    private var previewArrivalSummaryText: String {
        if nav.arrivalTimeText == "-" {
            return "ルート確認中"
        }
        return "到着予想 \(nav.arrivalTimeText) ・ 所要 \(nav.etaText)"
    }

    private var currentInstructionDistanceText: String? {
        let raw = nav.nextInstruction.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let range = raw.range(of: #"[（(]約[^）)]*先[）)]$"#, options: .regularExpression) else {
            return nil
        }
        return String(raw[range])
            .replacingOccurrences(of: #"[()（）]"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var maneuverSymbolName: String {
        let text = currentInstructionBodyText.lowercased()
        if text.contains("uターン") || text.contains("u-turn") {
            return "arrow.uturn.up"
        }
        if text.contains("斜め右") {
            return "arrow.up.right"
        }
        if text.contains("斜め左") {
            return "arrow.up.left"
        }
        if text.contains("右") || text.contains("exit") || text.contains("出口") {
            return "arrow.turn.up.right"
        }
        if text.contains("左") {
            return "arrow.turn.up.left"
        }
        if text.contains("合流") {
            return "arrow.merge"
        }
        if text.contains("ロータリー") {
            return "arrow.triangle.branch"
        }
        return "arrow.up"
    }

    private var maneuverAccent: Color {
        let text = currentInstructionBodyText.lowercased()
        if text.contains("高速") || text.contains("ic") || text.contains("出口") || text.contains("inter") {
            return Color(red: 0.96, green: 0.73, blue: 0.31)
        }
        if text.contains("信号") || text.contains("交差点") {
            return Color(red: 0.98, green: 0.54, blue: 0.27)
        }
        return Color(red: 0.58, green: 0.85, blue: 0.82)
    }

    private var followModeSymbol: String {
        if nav.isHeadingTrackingEnabled {
            return "location.north.line.fill"
        }
        if nav.isAutoFollowEnabled {
            return "location.fill"
        }
        return "hand.draw.fill"
    }

    private var followModeLabel: String {
        if nav.isHeadingTrackingEnabled {
            return "進行方向"
        }
        if nav.isAutoFollowEnabled {
            return "北固定"
        }
        return "フリー"
    }

    private var trimmedNavigationGoalText: String {
        nav.navigationGoalText
            .replacingOccurrences(of: "目標: ", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var nextGuidanceFocusText: String {
        if upcomingInstructionBodyText == "次の次の案内はありません" {
            return "現在の案内を優先"
        }
        return upcomingInstructionBodyText
    }

    var body: some View {
        ZStack {
            mapLayer
            overlayLayer
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("閉じる") {
                    isSearchFieldFocused = false
                }
            }
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .task {
            nav.start()
        }
        .onChange(of: scenePhase) { _, newPhase in
            nav.handleScenePhase(newPhase)
        }
        .animation(.easeInOut(duration: 0.22), value: isNavigating)
        .animation(.easeInOut(duration: 0.22), value: isRoutePreviewing)
#if DEBUG
        .sheet(isPresented: $isDebugSheetPresented) {
            debugControlsSheet
        }
#endif
    }

    private var mapLayer: some View {
        Map(position: $nav.cameraPosition) {
            if nav.isDebugDriving, let debugCoordinate = nav.debugCoordinate {
                Annotation("デバッグ現在地", coordinate: debugCoordinate) {
                    ZStack {
                        Circle()
                            .fill(.orange.opacity(0.2))
                            .frame(width: 28, height: 28)
                        Circle()
                            .fill(.orange)
                            .frame(width: 12, height: 12)
                    }
                }
            } else {
                UserAnnotation()
            }

            if nav.routeAlternatives.isEmpty {
                if let routePolyline = nav.routePolyline {
                    MapPolyline(routePolyline)
                        .stroke(.blue, lineWidth: 6)
                }
            } else {
                ForEach(nav.routeAlternatives.indices, id: \.self) { index in
                    let route = nav.routeAlternatives[index]
                    let isSelected = index == nav.selectedRouteIndex
                    let color = nav.routeColor(at: index)
                    MapPolyline(route.polyline)
                        .stroke(
                            isSelected ? color : color.opacity(0.45),
                            lineWidth: isSelected ? 6 : 4
                        )
                }
            }

            if let traveledPolyline = nav.traveledPolyline {
                MapPolyline(traveledPolyline)
                    .stroke(.teal.opacity(0.75), lineWidth: 7)
            }

            if let destination = nav.destination {
                Marker(destination.name ?? "目的地", coordinate: destination.placemark.coordinate)
            }
            ForEach(Array(nav.waypoints.enumerated()), id: \.offset) { index, waypoint in
                Marker("経由\(index + 1)", coordinate: waypoint.placemark.coordinate)
                    .tint(.mint)
            }
        }
        .mapStyle(.standard(showsTraffic: true))
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture {
            isSearchFieldFocused = false
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 8)
                .onChanged { _ in
                    nav.setManualBrowsingMode()
                }
        )
        .simultaneousGesture(
            MagnificationGesture()
                .onChanged { _ in
                    nav.setManualBrowsingMode()
                }
        )
        .simultaneousGesture(
            RotationGesture()
                .onChanged { _ in
                    nav.setManualBrowsingMode()
                }
        )
    }

    private var overlayLayer: some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 10) {
                topSection
                Spacer()
                if isNavigating {
                    navigatingBottomBar
                } else if isRoutePreviewing {
                    previewBottomSheet
                }
            }

            mapControls
                .padding(.trailing, 2)
                .padding(.bottom, controlsBottomPadding)
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    private var topSection: some View {
        VStack(spacing: 10) {
            if isNavigating {
                navigatingTopBanner
            } else if isRoutePreviewing {
                previewTopBar
            }

            if let statusMessage = nav.transientStatusMessage, !statusMessage.isEmpty {
                transientStatusToast(statusMessage)
            }

            if isSearchOverlayVisible {
                searchPanel
                if !nav.searchCandidates.isEmpty {
                    searchResultsPanel
                }
            }
        }
    }

    private var previewTopBar: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(nav.destination?.name ?? "目的地")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(previewArrivalSummaryText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !nav.waypoints.isEmpty {
                    Text("経由: \(nav.waypoints.map { $0.name ?? "地点" }.joined(separator: " → "))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            Spacer()
            Button("目的地変更") {
                beginDestinationChange()
            }
            .buttonStyle(.plain)
            .font(.footnote.weight(.bold))
            .foregroundStyle(Color(red: 0.11, green: 0.33, blue: 0.38))
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.92), in: Capsule())
        }
        .padding(12)
        .background(
            panelSurface(
                colors: [
                    Color(red: 0.95, green: 0.98, blue: 0.95).opacity(0.96),
                    Color.white.opacity(0.92)
                ],
                stroke: Color.white.opacity(0.72),
                accent: Color(red: 0.14, green: 0.55, blue: 0.43),
                cut: 24,
                shadow: Color.black.opacity(0.10)
            )
        )
    }

    private var searchPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                ForEach(SearchTarget.allCases) { target in
                    searchTargetPill(target)
                }
            }

            searchQueryRow

            if !nav.waypoints.isEmpty {
                waypointTokensRow
            }
        }
        .padding(12)
        .background(
            panelSurface(
                colors: [
                    Color.white.opacity(0.96),
                    Color(red: 0.93, green: 0.98, blue: 0.96).opacity(0.92)
                ],
                stroke: Color.white.opacity(0.72),
                accent: Color(red: 0.11, green: 0.33, blue: 0.37),
                cut: 24,
                shadow: Color.black.opacity(0.12)
            )
        )
    }

    private func searchTargetPill(_ target: SearchTarget) -> some View {
        let isSelected = searchTarget == target

        return Button {
            searchTarget = target
        } label: {
            Text(target.title)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(isSelected ? Color.white : Color(red: 0.18, green: 0.27, blue: 0.30))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(
                    isSelected ? Color(red: 0.11, green: 0.33, blue: 0.37) : Color.white.opacity(0.78),
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
    }

    private var searchQueryRow: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Color(red: 0.35, green: 0.43, blue: 0.47))
                TextField(
                    searchTarget == .destination ? "目的地を入力 (例: 東京駅)" : "経由地を入力 (例: 刈谷PA)",
                    text: $query
                )
                .focused($isSearchFieldFocused)
                .submitLabel(.search)
                .onSubmit {
                    performSearch()
                }
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.82), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            actionPill(
                title: "検索",
                symbol: "arrow.forward",
                fill: Color(red: 0.11, green: 0.33, blue: 0.37),
                foreground: .white
            ) {
                performSearch()
            }

            if isSearchOverlayVisible {
                Button {
                    closeSearchPanel()
                } label: {
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.86))
                            .frame(width: 42, height: 42)
                        Image(systemName: "keyboard.chevron.compact.down")
                            .imageScale(.large)
                            .foregroundStyle(Color(red: 0.34, green: 0.40, blue: 0.44))
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var waypointTokensRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(Array(nav.waypoints.enumerated()), id: \.offset) { index, item in
                    HStack(spacing: 4) {
                        Text("経由\(index + 1): \(item.name ?? "未設定")")
                            .font(.caption)
                            .lineLimit(1)
                        Button {
                            nav.removeWaypoint(at: index)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(secondaryPanelBackground, in: Capsule())
                }

                actionPill(
                    title: "全削除",
                    symbol: "trash",
                    fill: Color(red: 0.95, green: 0.92, blue: 0.92),
                    foreground: Color(red: 0.69, green: 0.30, blue: 0.28)
                ) {
                    nav.clearWaypoints()
                }
            }
        }
    }

    private var searchResultsPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("検索候補")
                .font(.caption)
                .foregroundStyle(.secondary)

            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(Array(nav.searchCandidates.enumerated()), id: \.offset) { _, item in
                        Button {
                            selectSearchCandidate(item)
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.name ?? "名称不明")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text(item.placemark.title ?? "")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                                Text(nav.searchCandidateMetricText(for: item))
                                    .font(.caption)
                                    .foregroundStyle(Color(red: 0.11, green: 0.43, blue: 0.77))
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(Color.white.opacity(0.86), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxHeight: 280)
        }
        .padding(12)
        .background(
            panelSurface(
                colors: [
                    Color.white.opacity(0.94),
                    Color(red: 0.94, green: 0.96, blue: 0.98).opacity(0.92)
                ],
                stroke: Color.white.opacity(0.68),
                accent: Color(red: 0.19, green: 0.46, blue: 0.88),
                cut: 24,
                shadow: Color.black.opacity(0.10)
            )
        )
    }

    private var mapControls: some View {
        VStack(alignment: .trailing, spacing: 10) {
            VStack(spacing: 8) {
                controlButton(symbol: "location.fill", tint: Color(red: 0.20, green: 0.50, blue: 0.94), label: "現在地") {
                    nav.recenterOnUser()
                }

                controlButton(
                    symbol: followModeSymbol,
                    tint: nav.isHeadingTrackingEnabled
                        ? Color(red: 0.34, green: 0.40, blue: 0.92)
                        : (nav.isAutoFollowEnabled ? Color(red: 0.20, green: 0.50, blue: 0.94) : Color(red: 0.36, green: 0.39, blue: 0.46)),
                    label: followModeLabel
                ) {
                    nav.toggleDirectionTracking()
                }
            }
            .padding(8)
            .background(
                panelSurface(
                    colors: [
                        Color.white.opacity(0.96),
                        Color(red: 0.94, green: 0.95, blue: 0.98).opacity(0.94)
                    ],
                    stroke: Color.white.opacity(0.7),
                    accent: Color(red: 0.20, green: 0.50, blue: 0.94),
                    cut: 22,
                    shadow: Color.black.opacity(0.12)
                )
            )

            if isRoutePreviewing || isNavigating {
                VStack(spacing: 8) {
                    controlButton(symbol: "arrow.up.left.and.down.right.magnifyingglass", tint: Color(red: 0.35, green: 0.38, blue: 0.88), label: "全体") {
                        nav.showRouteOverview()
                    }

                    controlButton(symbol: "arrow.clockwise", tint: Color(red: 0.14, green: 0.55, blue: 0.43), label: "再計算") {
                        nav.rerouteNow()
                    }

                    if isNavigating {
                        controlButton(
                            symbol: nav.isVoiceGuidanceEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill",
                            tint: nav.isVoiceGuidanceEnabled
                                ? Color(red: 0.18, green: 0.74, blue: 0.74)
                                : Color(red: 0.70, green: 0.34, blue: 0.30),
                            label: nav.isVoiceGuidanceEnabled ? "音声ON" : "音声OFF"
                        ) {
                            nav.setVoiceGuidanceEnabled(!nav.isVoiceGuidanceEnabled)
                        }
                    }
                }
                .padding(8)
                .background(
                    panelSurface(
                        colors: [
                            Color.white.opacity(0.96),
                            Color(red: 0.96, green: 0.97, blue: 0.99).opacity(0.94)
                        ],
                        stroke: Color.white.opacity(0.7),
                        accent: Color(red: 0.14, green: 0.55, blue: 0.43),
                        cut: 22,
                        shadow: Color.black.opacity(0.12)
                    )
                )
            }

#if DEBUG
            if !isSearchOverlayVisible {
                controlButton(symbol: "ladybug.fill", tint: Color(red: 0.94, green: 0.55, blue: 0.16), label: "DEBUG") {
                    isDebugSheetPresented = true
                }
            }
#endif
        }
    }

    private func controlButton(symbol: String, tint: Color, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(tint.opacity(0.14))
                        .frame(width: 40, height: 40)
                    Image(systemName: symbol)
                        .font(.system(size: 17, weight: .black))
                        .foregroundStyle(tint)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(label)
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundStyle(Color(red: 0.18, green: 0.20, blue: 0.25))
                    Text("CONTROL")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .kerning(0.6)
                        .foregroundStyle(Color(red: 0.54, green: 0.57, blue: 0.63))
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(width: 130, alignment: .leading)
            .background(
                InstrumentPanelShape(cut: 16)
                    .fill(Color.white.opacity(0.95))
            )
            .overlay(
                InstrumentPanelShape(cut: 16)
                    .stroke(tint.opacity(0.22), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func transientStatusToast(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: statusSymbol(for: message))
                .font(.caption.weight(.bold))
            Text(message)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .lineLimit(2)
        }
        .foregroundStyle(Color.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(statusColor(for: message), in: Capsule())
        .shadow(color: statusColor(for: message).opacity(0.28), radius: 12, x: 0, y: 6)
    }

    private func statusColor(for message: String) -> Color {
        let lower = message.lowercased()
        if message.contains("必要") || message.contains("失敗") || message.contains("見つかりません") || lower.contains("error") {
            return Color(red: 0.77, green: 0.27, blue: 0.25)
        }
        if message.contains("検索") || message.contains("候補") || message.contains("取得中") {
            return Color(red: 0.19, green: 0.46, blue: 0.88)
        }
        if message.contains("再計算") || message.contains("経路") || message.contains("経由地") {
            return Color(red: 0.12, green: 0.55, blue: 0.43)
        }
        return Color(red: 0.22, green: 0.25, blue: 0.32)
    }

    private func statusSymbol(for message: String) -> String {
        let lower = message.lowercased()
        if message.contains("必要") || message.contains("失敗") || message.contains("見つかりません") || lower.contains("error") {
            return "exclamationmark.triangle.fill"
        }
        if message.contains("検索") || message.contains("候補") {
            return "magnifyingglass.circle.fill"
        }
        if message.contains("再計算") || message.contains("経路") {
            return "arrow.clockwise.circle.fill"
        }
        return "info.circle.fill"
    }

    private func panelSurface(
        colors: [Color],
        stroke: Color,
        accent: Color,
        cut: CGFloat,
        shadow: Color
    ) -> some View {
        ZStack(alignment: .topLeading) {
            InstrumentPanelShape(cut: cut)
                .fill(
                    LinearGradient(
                        colors: colors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [
                            accent.opacity(0.95),
                            accent.opacity(0.1)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(width: 92, height: 4)
                .padding(.top, 10)
                .padding(.leading, 14)
        }
        .overlay(
            InstrumentPanelShape(cut: cut)
                .stroke(stroke, lineWidth: 1)
        )
        .shadow(color: shadow, radius: 16, x: 0, y: 9)
    }

    private func metricChip(title: String, value: String, symbol: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.caption)
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(secondaryPanelBackground, in: InstrumentPanelShape(cut: 10))
    }

    private func routeMetaChip(title: String, value: String, valueColor: Color = .secondary) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption.weight(.semibold))
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(secondaryPanelBackground, in: InstrumentPanelShape(cut: 10))
    }

    private func progressTint(for type: ExpresswayFacilityType) -> Color {
        switch type {
        case .jct:
            return Color(red: 0.80, green: 0.45, blue: 0.10)
        case .ic:
            return Color(red: 0.10, green: 0.57, blue: 0.58)
        case .sa:
            return Color(red: 0.18, green: 0.56, blue: 0.39)
        case .pa:
            return Color(red: 0.36, green: 0.44, blue: 0.86)
        }
    }

    private func formatExpresswayProgressDistance(_ distance: CLLocationDistance) -> String {
        if distance < 995 {
            return "\(Int(max(0, distance).rounded()))m"
        }
        return String(format: "%.1fkm", distance / 1_000)
    }

    private func expresswayProgressCard(_ entry: ExpresswayProgressEntry) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Label(entry.type.rawValue, systemImage: entry.type.symbolName)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(progressTint(for: entry.type))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(progressTint(for: entry.type).opacity(0.12), in: Capsule())

                Text(formatExpresswayProgressDistance(entry.distanceFromCurrent))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color(red: 0.23, green: 0.26, blue: 0.31))
                    .monospacedDigit()
            }

            Text(entry.name)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(Color(red: 0.16, green: 0.18, blue: 0.22))
                .lineLimit(1)

            Text(entry.roadName)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            if !entry.services.isEmpty {
                Text(entry.services.joined(separator: " ・ "))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(progressTint(for: entry.type))
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .frame(width: 172, alignment: .leading)
        .background(secondaryPanelBackground, in: InstrumentPanelShape(cut: 14))
    }

    private var expresswayProgressSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Label("高速進行表", systemImage: "road.lanes")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(red: 0.27, green: 0.30, blue: 0.36))
                Spacer()
                Text("次の\(nav.expresswayProgressEntries.count)件")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(nav.expresswayProgressEntries) { entry in
                        expresswayProgressCard(entry)
                    }
                }
            }
        }
    }

    private var upcomingInstructionBodyText: String {
        let raw = nav.upcomingInstructionText.trimmingCharacters(in: .whitespacesAndNewlines)
        let prefixes = ["次の次: ", "次の次：", "その次: ", "その次："]
        for prefix in prefixes where raw.hasPrefix(prefix) {
            let stripped = String(raw.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
            return stripped.isEmpty ? "次の次の案内はありません" : stripped
        }
        return raw.isEmpty ? "次の次の案内はありません" : raw
    }

    private var currentInstructionBodyText: String {
        let raw = nav.nextInstruction.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return "目的地を検索してください" }
        let stripped = raw.replacingOccurrences(
            of: #"\s*[（(]約[^）)]*先[）)]\s*$"#,
            with: "",
            options: .regularExpression
        )
        return stripped.isEmpty ? raw : stripped
    }

    private var currentInstructionBadges: [InstructionBadge] {
        badges(for: currentInstructionBodyText)
    }

    private var upcomingInstructionBadges: [InstructionBadge] {
        badges(for: upcomingInstructionBodyText)
    }

    private var upcomingInstructionSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("次の次の案内", systemImage: "2.circle.fill")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)

            Text(upcomingInstructionBodyText)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            if !upcomingInstructionBadges.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(upcomingInstructionBadges) { badge in
                            instructionBadgeChip(badge)
                        }
                    }
                }
                .frame(maxHeight: 28)
            }
        }
    }

    @ViewBuilder
    private func instructionBadgeChip(_ badge: InstructionBadge) -> some View {
        if let roadNumber = badge.roadNumber {
            HStack(spacing: 6) {
                Text(roadNumber)
                    .font(.caption2.weight(.black))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(badge.tint, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(.white.opacity(0.65), lineWidth: 1)
                    )

                Text(badge.text)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(badge.tint)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(badge.tint.opacity(0.12), in: Capsule())
        } else {
            Label(badge.text, systemImage: badge.symbol)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(badge.tint)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(badge.tint.opacity(0.14), in: Capsule())
        }
    }

    private func badges(for text: String) -> [InstructionBadge] {
        if text.contains("案内はありません") {
            return []
        }
        var badges: [InstructionBadge] = []
        var seen: Set<String> = []

        func append(_ badge: InstructionBadge) {
            if seen.insert(badge.id).inserted {
                badges.append(badge)
            }
        }

        for number in routeNumbers(pattern: #"国道\s*([0-9０-９]+)号?"#, in: text) {
            append(InstructionBadge(id: "national-\(number)", text: "国道", symbol: "shield.fill", tint: .blue, roadNumber: number))
        }
        for number in routeNumbers(pattern: #"(?:県道|府道|都道|道道)\s*([0-9０-９]+)号?"#, in: text) {
            append(InstructionBadge(id: "pref-\(number)", text: "地方道", symbol: "shield.lefthalf.filled", tint: .green, roadNumber: number))
        }

        let lower = text.lowercased()
        if text.contains("高速") || text.contains("自動車道") || lower.contains("expressway") || lower.contains("highway") {
            append(InstructionBadge(id: "expressway", text: "高速", symbol: "road.lanes", tint: .orange, roadNumber: nil))
        }
        if text.contains("信号") {
            append(InstructionBadge(id: "signal", text: "信号", symbol: "trafficlight", tint: .red, roadNumber: nil))
        }
        if text.contains("交差点") {
            append(InstructionBadge(id: "cross", text: "交差点", symbol: "arrow.triangle.branch", tint: .indigo, roadNumber: nil))
        }
        if text.contains("出口") || lower.contains("exit") {
            append(InstructionBadge(id: "exit", text: "出口", symbol: "rectangle.portrait.and.arrow.right", tint: .mint, roadNumber: nil))
        }
        if text.contains("IC") || text.contains("インター") {
            append(InstructionBadge(id: "ic", text: "IC", symbol: "signpost.right.fill", tint: .teal, roadNumber: nil))
        }
        return badges
    }

    private func routeNumbers(pattern: String, in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, range: range).compactMap { match in
            guard match.numberOfRanges > 1, let swiftRange = Range(match.range(at: 1), in: text) else {
                return nil
            }
            return normalizedDigits(String(text[swiftRange]))
        }
    }

    private func normalizedDigits(_ text: String) -> String {
        let half = text.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? text
        return half.replacingOccurrences(of: #"[^0-9]"#, with: "", options: .regularExpression)
    }

    private var speedValueText: String {
        let trimmed = nav.currentSpeedText.trimmingCharacters(in: .whitespacesAndNewlines)
        let value = trimmed.components(separatedBy: " ").first ?? trimmed
        return value.isEmpty ? "0" : value
    }

    private var speedUnitText: String {
        "km/h"
    }

    private var speedCard: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(.blue.opacity(0.16))
                    .frame(width: 34, height: 34)
                Image(systemName: "speedometer")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.blue)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("現在速度")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(speedValueText)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(speedUnitText)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(primaryPanelBackground.opacity(0.66), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    private var roadCard: some View {
        HStack(spacing: 8) {
            Image(systemName: "map")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(nav.currentRoadText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(secondaryPanelBackground, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    private func guidanceMetaPill(
        title: String,
        value: String,
        accent: Color,
        fill: Color = Color.white.opacity(0.1)
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.68))
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(Color.white)
                .lineLimit(2)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(fill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(accent.opacity(0.35), lineWidth: 1)
        )
    }

    private func driveInfoChip(title: String, value: String, symbol: String, tint: Color) -> some View {
        HStack(spacing: 9) {
            ZStack {
                Circle()
                    .fill(tint.opacity(0.18))
                    .frame(width: 30, height: 30)
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(tint)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(red: 0.50, green: 0.53, blue: 0.59))
                Text(value)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(red: 0.16, green: 0.18, blue: 0.22))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(secondaryPanelBackground, in: InstrumentPanelShape(cut: 14))
    }

    private func tripMetricColumn(title: String, value: String, symbol: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Color(red: 0.57, green: 0.60, blue: 0.67))
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(red: 0.55, green: 0.57, blue: 0.63))
                Text(value)
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color(red: 0.16, green: 0.18, blue: 0.22))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func actionPill(title: String, symbol: String, fill: Color, foreground: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .bold))
                Text(title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
            }
            .foregroundStyle(foreground)
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .background(fill, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var navigatingTopBanner: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    InstrumentPanelShape(cut: 20)
                        .fill(Color.white.opacity(0.10))
                        .frame(width: 82, height: 82)
                    InstrumentPanelShape(cut: 20)
                        .stroke(Color.white.opacity(0.16), lineWidth: 1)
                        .frame(width: 82, height: 82)
                    Image(systemName: maneuverSymbolName)
                        .font(.system(size: 34, weight: .black))
                        .foregroundStyle(Color.white)
                    Circle()
                        .fill(maneuverAccent)
                        .frame(width: 12, height: 12)
                        .offset(x: 24, y: -24)
                }

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Text(nav.presentationMode == .arrived ? "ARRIVED" : "GUIDE VECTOR")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .kerning(1.1)
                            .foregroundStyle(Color.white.opacity(0.68))
                        Text(trimmedNavigationGoalText)
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(maneuverAccent)
                            .lineLimit(1)
                    }

                    Text(currentInstructionBodyText)
                        .font(.system(size: 30, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color.white)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    if !currentInstructionBadges.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(currentInstructionBadges) { badge in
                                    instructionBadgeChip(badge)
                                }
                            }
                        }
                        .frame(maxHeight: 30)
                    }
                }

                Spacer(minLength: 0)

                VStack(alignment: .trailing, spacing: 8) {
                    if let distanceText = currentInstructionDistanceText {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("AHEAD")
                                .font(.system(size: 9, weight: .black, design: .rounded))
                                .kerning(0.9)
                                .foregroundStyle(Color.white.opacity(0.62))
                            Text(distanceText)
                                .font(.system(size: 14, weight: .heavy, design: .rounded))
                                .foregroundStyle(Color(red: 0.05, green: 0.13, blue: 0.16))
                                .multilineTextAlignment(.trailing)
                                .lineLimit(2)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(maneuverAccent, in: InstrumentPanelShape(cut: 14))
                    }

                    Button {
                        nav.showRouteOverview()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "scope")
                                .font(.system(size: 12, weight: .bold))
                            Text("全体")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color.white.opacity(0.08), in: InstrumentPanelShape(cut: 14))
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 10) {
                guidanceMetaPill(
                    title: "目標",
                    value: trimmedNavigationGoalText,
                    accent: maneuverAccent
                )
                guidanceMetaPill(
                    title: "その先",
                    value: nextGuidanceFocusText,
                    accent: Color.white.opacity(0.5)
                )
            }
        }
        .padding(18)
        .background(
            panelSurface(
                colors: [
                    Color(red: 0.10, green: 0.24, blue: 0.28).opacity(0.98),
                    Color(red: 0.07, green: 0.15, blue: 0.20).opacity(0.98)
                ],
                stroke: Color.white.opacity(0.08),
                accent: maneuverAccent,
                cut: 28,
                shadow: Color.black.opacity(0.22)
            )
        )
    }

    private var navigatingBottomBar: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                tripMetricColumn(title: "到着", value: nav.arrivalTimeText, symbol: "clock")
                tripMetricColumn(title: "残り", value: nav.remainingDistanceText, symbol: "point.topleft.down.curvedto.point.bottomright.up")
                tripMetricColumn(title: "所要", value: nav.etaText, symbol: "timer")
            }

            if nav.hasExpresswayProgressEntries {
                expresswayProgressSection
            }

            if nav.hasFasterRouteSuggestion {
                VStack(alignment: .leading, spacing: 8) {
                    Label("より早い経路を提案", systemImage: "bolt.fill")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(red: 0.74, green: 0.44, blue: 0.04))
                    Text(nav.fasterRouteSuggestionDetailText)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color(red: 0.40, green: 0.42, blue: 0.48))
                    HStack(spacing: 8) {
                        actionPill(
                            title: "切替",
                            symbol: "arrow.triangle.swap",
                            fill: Color(red: 0.13, green: 0.55, blue: 0.43),
                            foreground: .white
                        ) {
                            nav.applyFasterRouteSuggestion()
                        }
                        actionPill(
                            title: "後で",
                            symbol: "clock.badge.pause",
                            fill: Color(red: 0.92, green: 0.93, blue: 0.95),
                            foreground: Color(red: 0.29, green: 0.31, blue: 0.36)
                        ) {
                            nav.dismissFasterRouteSuggestion()
                        }
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    panelSurface(
                        colors: [
                            Color.white.opacity(0.98),
                            Color(red: 0.99, green: 0.97, blue: 0.93).opacity(0.96)
                        ],
                        stroke: Color.white.opacity(0.72),
                        accent: Color(red: 0.74, green: 0.44, blue: 0.04),
                        cut: 20,
                        shadow: Color.black.opacity(0.10)
                    )
                )
            }

            if nav.hasArrived {
                VStack(alignment: .leading, spacing: 8) {
                    Label("お疲れ様でした。到着しました", systemImage: "checkered.flag")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(red: 0.11, green: 0.56, blue: 0.39))

                    HStack(spacing: 6) {
                        ForEach(1...5, id: \.self) { score in
                            Button {
                                nav.submitArrivalRating(score)
                            } label: {
                                Image(systemName: score <= nav.arrivalRating ? "star.fill" : "star")
                                    .foregroundStyle(score <= nav.arrivalRating ? .yellow : .secondary)
                                    .font(.title3)
                            }
                            .buttonStyle(.plain)
                        }
                        Spacer()
                        if nav.arrivalRating > 0 {
                            Text("評価 \(nav.arrivalRating)/5")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(14)
                .background(
                    panelSurface(
                        colors: [
                            Color.white.opacity(0.98),
                            Color(red: 0.95, green: 0.98, blue: 0.94).opacity(0.96)
                        ],
                        stroke: Color.white.opacity(0.72),
                        accent: Color(red: 0.11, green: 0.56, blue: 0.39),
                        cut: 20,
                        shadow: Color.black.opacity(0.10)
                    )
                )
            }

            HStack(spacing: 8) {
                driveInfoChip(title: "現在速度", value: nav.currentSpeedText, symbol: "speedometer", tint: Color(red: 0.24, green: 0.61, blue: 0.97))
                driveInfoChip(title: "走行路", value: nav.currentRoadText, symbol: "road.lanes", tint: Color(red: 0.93, green: 0.72, blue: 0.29))
            }

            HStack(spacing: 8) {
                actionPill(
                    title: nav.isVoiceGuidanceEnabled ? "音声ON" : "音声OFF",
                    symbol: nav.isVoiceGuidanceEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill",
                    fill: nav.isVoiceGuidanceEnabled
                        ? Color(red: 0.86, green: 0.96, blue: 0.95)
                        : Color(red: 0.95, green: 0.91, blue: 0.91),
                    foreground: nav.isVoiceGuidanceEnabled
                        ? Color(red: 0.07, green: 0.51, blue: 0.50)
                        : Color(red: 0.69, green: 0.30, blue: 0.28)
                ) {
                    nav.setVoiceGuidanceEnabled(!nav.isVoiceGuidanceEnabled)
                }
                actionPill(
                    title: "全体",
                    symbol: "arrow.up.left.and.down.right.magnifyingglass",
                    fill: Color(red: 0.93, green: 0.94, blue: 0.97),
                    foreground: Color(red: 0.27, green: 0.30, blue: 0.36)
                ) {
                    nav.showRouteOverview()
                }
                Spacer()
                actionPill(
                    title: "案内終了",
                    symbol: "power",
                    fill: Color(red: 0.92, green: 0.29, blue: 0.25),
                    foreground: .white
                ) {
                    nav.toggleGuidance()
                }
            }
        }
        .padding(16)
        .background(
            panelSurface(
                colors: [
                    Color.white.opacity(0.98),
                    Color(red: 0.96, green: 0.97, blue: 0.98).opacity(0.96)
                ],
                stroke: Color.white.opacity(0.72),
                accent: Color(red: 0.11, green: 0.33, blue: 0.37),
                cut: 28,
                shadow: Color.black.opacity(0.18)
            )
        )
    }

    private var previewBottomSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(nav.destination?.name ?? "目的地")
                        .font(.system(size: 22, weight: .heavy, design: .rounded))
                        .lineLimit(1)
                    Label(previewArrivalSummaryText, systemImage: "clock.badge.checkmark")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color(red: 0.43, green: 0.46, blue: 0.52))
                }
                Spacer()
                actionPill(
                    title: "地図全体",
                    symbol: "arrow.up.left.and.down.right.magnifyingglass",
                    fill: Color.white.opacity(0.92),
                    foreground: Color(red: 0.11, green: 0.33, blue: 0.37)
                ) {
                    nav.showRouteOverview()
                }
            }

            if nav.routeAlternatives.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(nav.routeAlternatives.indices, id: \.self) { index in
                            let isSelected = index == nav.selectedRouteIndex
                            let routeColor = nav.routeColor(at: index)
                            Button {
                                nav.selectRoute(index: index)
                            } label: {
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack(spacing: 6) {
                                        Text(nav.routeBadge(at: index))
                                            .font(.caption.weight(.semibold))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(routeColor.opacity(0.2), in: Capsule())
                                        Text(nav.routeDeltaText(at: index))
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(isSelected ? routeColor : .secondary)
                                    }

                                    Text(nav.routeSummary(at: index))
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.secondary)

                                    Text("\(nav.routeArrivalText(at: index)) 着")
                                        .font(.caption)
                                        .foregroundStyle(.primary)

                                    Text("経由: \(nav.routePassageSummaryText(at: index))")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                        .fixedSize(horizontal: false, vertical: true)

                                    Text(nav.routeTollText(at: index))
                                        .font(.caption2)
                                        .foregroundStyle(nav.routeHasToll(at: index) ? .orange : .secondary)
                                        .lineLimit(1)
                                    if let tollStatus = nav.routeTollStatusText(at: index) {
                                        Text(tollStatus)
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 12)
                                .frame(width: 206, alignment: .leading)
                                .background(
                                    InstrumentPanelShape(cut: 16)
                                        .fill(
                                            isSelected
                                                ? routeColor.opacity(0.18)
                                                : Color.white.opacity(0.82)
                                        )
                                )
                                .overlay(
                                    InstrumentPanelShape(cut: 16)
                                        .stroke(isSelected ? routeColor.opacity(0.5) : Color.white.opacity(0.55), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            if nav.routeAlternatives.indices.contains(nav.selectedRouteIndex) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isPreviewDetailsExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 8) {
                        Label("詳細情報", systemImage: "slider.horizontal.3")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                        Spacer()
                        Image(systemName: isPreviewDetailsExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(Color(red: 0.33, green: 0.36, blue: 0.42))
                    .padding(.horizontal, 4)
                }
                .buttonStyle(.plain)

                if isPreviewDetailsExpanded {
                    VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("主な経由")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text(nav.routePassageDetailText(at: nav.selectedRouteIndex))
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white.opacity(0.82), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                        HStack(spacing: 8) {
                            routeMetaChip(title: "道路種別", value: nav.routeRoadTypeText(at: nav.selectedRouteIndex))
                            routeMetaChip(title: "高速比率", value: nav.routeExpresswayShareText(at: nav.selectedRouteIndex))
                            routeMetaChip(
                                title: "料金",
                                value: nav.routeTollText(at: nav.selectedRouteIndex),
                                valueColor: nav.routeHasToll(at: nav.selectedRouteIndex) ? .orange : .secondary
                            )
                        }

                        if nav.hasExpresswayProgressEntries {
                            expresswayProgressSection
                        }

                        HStack(spacing: 8) {
                            metricChip(title: "到着", value: nav.arrivalTimeText, symbol: "clock")
                            metricChip(title: "残り", value: nav.remainingDistanceText, symbol: "point.topleft.down.curvedto.point.bottomright.up")
                            metricChip(title: "所要", value: nav.etaText, symbol: "timer")
                        }

                        HStack {
                            Label("音声案内", systemImage: "speaker.wave.2.fill")
                            Spacer()
                            actionPill(
                                title: nav.isVoiceGuidanceEnabled ? "ON" : "OFF",
                                symbol: nav.isVoiceGuidanceEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill",
                                fill: nav.isVoiceGuidanceEnabled
                                    ? Color(red: 0.86, green: 0.96, blue: 0.95)
                                    : Color(red: 0.95, green: 0.91, blue: 0.91),
                                foreground: nav.isVoiceGuidanceEnabled
                                    ? Color(red: 0.07, green: 0.51, blue: 0.50)
                                    : Color(red: 0.69, green: 0.30, blue: 0.28)
                            ) {
                                nav.setVoiceGuidanceEnabled(!nav.isVoiceGuidanceEnabled)
                            }
                        }

#if DEBUG
                        HStack {
                            Text(nav.isDebugDriving ? "デバッグ走行中" : "実GPSモード")
                                .font(.footnote)
                                .foregroundStyle(nav.isDebugDriving ? .orange : .secondary)
                            Spacer()
                            actionPill(
                                title: "デバッグ設定",
                                symbol: "ladybug.fill",
                                fill: Color(red: 0.96, green: 0.92, blue: 0.85),
                                foreground: Color(red: 0.73, green: 0.45, blue: 0.08)
                            ) {
                                isDebugSheetPresented = true
                            }
                        }
#endif
                    }
                    .padding(.top, 6)
                }
            }

            Button {
                nav.toggleGuidance()
                isSearchFieldFocused = false
            } label: {
                HStack(spacing: 10) {
                    Spacer()
                    Text("案内開始")
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                    Image(systemName: "arrow.forward.circle.fill")
                        .font(.system(size: 20, weight: .bold))
                    Spacer()
                }
                .foregroundStyle(.white)
                .padding(.vertical, 16)
                .background(
                    nav.routePolyline == nil
                        ? Color(red: 0.66, green: 0.68, blue: 0.73)
                        : Color(red: 0.11, green: 0.33, blue: 0.37),
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                )
            }
            .buttonStyle(.plain)
            .disabled(nav.routePolyline == nil)
        }
        .padding(16)
        .background(
            panelSurface(
                colors: [
                    Color.white.opacity(0.96),
                    Color(red: 0.93, green: 0.98, blue: 0.96).opacity(0.94)
                ],
                stroke: Color.white.opacity(0.72),
                accent: Color(red: 0.11, green: 0.33, blue: 0.37),
                cut: 26,
                shadow: Color.black.opacity(0.14)
            )
        )
    }

#if DEBUG
    private var debugControlsSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text(nav.isDebugDriving ? "デバッグ走行中" : "実GPSモード")
                    .font(.subheadline)
                    .foregroundStyle(nav.isDebugDriving ? .orange : .secondary)
                Button(nav.isDebugDriving ? "デバッグ走行停止" : "デバッグ走行開始") {
                    nav.toggleDebugDrive()
                }
                .buttonStyle(.borderedProminent)

                Button {
                    nav.debugCheckFasterRouteNow()
                } label: {
                    Label("早い経路チェック", systemImage: "bolt.fill")
                }
                .buttonStyle(.bordered)
                .disabled(!nav.isDebugDriving || !nav.isGuidanceActive)

                Button {
                    nav.debugForceFasterRouteSuggestion()
                } label: {
                    Label("候補をテスト表示", systemImage: "exclamationmark.triangle.fill")
                }
                .buttonStyle(.bordered)
                .disabled(!nav.canDebugForceFasterRouteSuggestion)

                HStack {
                    Text("速度")
                    Spacer()
                    Text("\(Int(nav.debugSpeedKmh)) km/h")
                        .foregroundStyle(.secondary)
                }

                Text("デバッグ走行中は20秒以上の短縮で候補を表示。テスト表示は閾値を無視")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    TextField("速度 (1-500)", text: $debugSpeedInput)
                        .textFieldStyle(.roundedBorder)
                    Button("適用") {
                        applyDebugSpeedInput()
                    }
                    .buttonStyle(.bordered)
                }

                Slider(value: $nav.debugSpeedKmh, in: 1...500, step: 1)
                    .onChange(of: nav.debugSpeedKmh) { _, newValue in
                        debugSpeedInput = String(Int(newValue.rounded()))
                    }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 8)], spacing: 8) {
                    ForEach([30, 60, 100, 200, 300, 500], id: \.self) { preset in
                        Button("\(preset)") {
                            nav.debugSpeedKmh = Double(preset)
                            debugSpeedInput = String(preset)
                        }
                        .buttonStyle(.bordered)
                    }
                }
                Spacer()
            }
            .padding()
            .navigationTitle("デバッグ設定")
            .onAppear {
                debugSpeedInput = String(Int(nav.debugSpeedKmh.rounded()))
            }
            .toolbar {
                ToolbarItem(placement: .automatic) {
                    Button("閉じる") {
                        isDebugSheetPresented = false
                    }
                }
            }
        }
    }
#endif

#if DEBUG
    private func applyDebugSpeedInput() {
        let cleaned = debugSpeedInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = Double(cleaned) else { return }
        let clamped = min(max(value, 1), 500)
        nav.debugSpeedKmh = clamped
        debugSpeedInput = String(Int(clamped.rounded()))
    }
#endif

    private func selectSearchCandidate(_ item: MKMapItem) {
        isPreviewDetailsExpanded = false
        query = item.name ?? query

        switch searchTarget {
        case .destination:
            nav.selectDestination(item)
            closeSearchPanel()
        case .waypoint:
            nav.addWaypoint(item)
            query = ""
            closeSearchPanel()
        }
    }

    private func performSearch() {
        let cleaned = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        isPreviewDetailsExpanded = false
        isDestinationEditing = true
        nav.searchAndSetDestination(query: cleaned)
        isSearchFieldFocused = false
    }

    private func closeSearchPanel() {
        isSearchFieldFocused = false
        isDestinationEditing = false
        nav.clearSearchCandidates()
        if nav.presentationMode == .idle {
            nav.clearTransientStatus()
        }
    }

    private func beginDestinationChange() {
        if nav.isGuidanceActive {
            nav.toggleGuidance()
        }
        isPreviewDetailsExpanded = false
        searchTarget = .destination
        isDestinationEditing = true
        isSearchFieldFocused = false
        nav.clearSearchCandidates()
        nav.clearTransientStatus()
        nav.setManualBrowsingMode()
        if nav.routePolyline != nil {
            nav.showRouteOverview()
        }
        if query.isEmpty {
            query = nav.destination?.name ?? ""
        }
    }
}

private struct InstrumentPanelShape: Shape {
    var cut: CGFloat = 18

    func path(in rect: CGRect) -> Path {
        let inset = min(cut, min(rect.width, rect.height) * 0.34)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + inset, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + inset))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - inset))
        path.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + inset, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - inset))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + inset))
        path.closeSubpath()
        return path
    }
}
