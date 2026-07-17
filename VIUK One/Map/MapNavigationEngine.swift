/*
仕様:
- 役割: VIUK One の地図ナビ機能の中核エンジン。検索、経路計算、案内、料金、進行表示を管理する。
- 主な型: `MapNavigationEngine`.
- 編集ポイント: ナビ判定、位置情報、音声案内、経路リフレッシュ、料金ロジックを変えるときに触る。
*/

import Foundation
import SwiftUI
import Combine
import MapKit
import CoreLocation
import AVFoundation

@MainActor
final class MapNavigationEngine: NSObject, ObservableObject {
    @Published var cameraPosition: MapCameraPosition = .automatic
    @Published var destination: MKMapItem?
    @Published var waypoints: [MKMapItem] = []
    @Published var routePolyline: MKPolyline?
    @Published var traveledPolyline: MKPolyline?
    @Published var routeAlternatives: [MKRoute] = []
    @Published var selectedRouteIndex: Int = 0
    @Published var etaText: String = "計算中"
    @Published var arrivalTimeText: String = "-"
    @Published var remainingDistanceText: String = "-"
    @Published var nextInstruction: String = "目的地を検索してください"
    @Published var upcomingInstructionText: String = "次の次の案内はありません"
    @Published var navigationGoalText: String = "目標: 目的地へ進みます"
    @Published var currentSpeedText: String = "0 km/h"
    @Published var currentRoadText: String = "道路情報取得中"
    @Published var isAutoFollowEnabled = true
    @Published var isHeadingTrackingEnabled = false
    @Published var searchCandidates: [MKMapItem] = []
    @Published var hasArrived = false
    @Published var arrivalRating: Int = 0
    @Published private var fasterRouteSuggestion: FasterRouteSuggestion?
    @Published private(set) var isVoiceGuidanceEnabled = true
    @Published private(set) var transientStatusMessage: String?
    @Published private var externalTollQuotes: [String: TollQuote] = [:]
    @Published private var tollLoadingRouteKeys: Set<String> = []
    @Published private(set) var expresswayProgressEntries: [ExpresswayProgressEntry] = []
    @Published var isGuidanceActive = false
    @Published var isDebugDriving = false
    @Published var debugSpeedKmh: Double = 30
    @Published var debugCoordinate: CLLocationCoordinate2D?

    private let locationManager = CLLocationManager()
    private let speaker = AVSpeechSynthesizer()
    private let geocoder = CLGeocoder()

    private var currentLocation: CLLocation?
    private var currentRoute: MKRoute?
    private var steps: [MKRoute.Step] = []
    private var stepIndex = 0
    private var rerouteTimer: Timer?
    private var healthMonitorTimer: Timer?
    private var lastRerouteAt = Date.distantPast
    private var debugDriveTimer: Timer?
    private var debugRoutePoints: [CLLocationCoordinate2D] = []
    private var debugCumulativeDistances: [CLLocationDistance] = []
    private var debugTraveledDistance: CLLocationDistance = 0
    private var debugDriveLastTickAt = Date.distantPast
    private var stepEndDistancesAlongRoute: [CLLocationDistance] = []
    private var traveledCoordinates: [CLLocationCoordinate2D] = []
    @Published private var searchCandidateMetrics: [String: SearchCandidateMetric] = [:]
    private var spokenStepTokens: Set<StepSpeechToken> = []
    private var didSpeakArrival = false
    private var didSpeakNearArrival = false
    private var lastSpokenText = ""
    private var lastSpokenAt = Date.distantPast
    private var lastSpokenCanonicalText = ""
    private var lastSpokenCanonicalAt = Date.distantPast
    private var pendingSpeechText: String?
    private var pendingSpeechForce = false
    private var searchRequestSequence: UInt64 = 0
    private var latestSearchRequestID: UInt64 = 0
    private var routeRequestSequence: UInt64 = 0
    private var latestRouteRequestID: UInt64 = 0
    private var inFlightRouteRequestID: UInt64?
    private var inFlightRouteRequestStartedAt = Date.distantPast
    private var consecutiveRouteCalculationFailureCount = 0
    private var lastPeriodicRefreshRequestAt = Date.distantPast
    private var lastPeriodicRefreshLocation: CLLocation?
    private var lastLocationUpdateAt = Date.distantPast
    private var lastSelfRecoveryAttemptAt = Date.distantPast
    private var lastLocationErrorRecoveryAt = Date.distantPast
    private var lastManualBrowsingAt = Date.distantPast
    private var didStartEngine = false
    private var lastHeadingDegrees: CLLocationDirection = 0
    private var previousDebugCoordinateForHeading: CLLocationCoordinate2D?
    private var lastRoadLookupAt = Date.distantPast
    private var lastRoadLookupLocation: CLLocation?
    private var cachedRoadName = "道路情報取得中"
    private var preferredSpeechVoiceIdentifier: String?
    private var didConfigureAudioSession = false
    private var didRequestAlwaysAuthorization = false
    private var smoothedRemainingSeconds: TimeInterval?
    private var preferredRouteSignature: RouteSignature?
    private var ignoredSuggestionSignature: RouteSignature?
    private var ignoredSuggestionAt = Date.distantPast
    private var trackingMode: CameraTrackingMode = .followNorthUp
    private var smoothedCameraCenter: CLLocationCoordinate2D?
    private var smoothedCameraDistance: CLLocationDistance?
    private var smoothedCameraHeading: CLLocationDirection?
    private var lastCameraUpdateAt = Date.distantPast
    private var forceCenterOnNextCameraUpdate = false
    private var shouldCalculateRouteWhenLocationBecomesAvailable = false
    private var tollQuoteTasks: [String: Task<Void, Never>] = [:]

    private let tollQuoteProvider: any TollQuoteProvider = MapNavigationEngine.makeDefaultTollQuoteProvider()
    private let vehicleProfile = VehicleProfile.standardPassengerCar

    private let offRouteThreshold: CLLocationDistance = 40
    private let periodicRerouteInterval: TimeInterval = 30
    private let minRerouteGap: TimeInterval = 12
    private let fasterRouteMinGain: TimeInterval = 75
    private let fasterRouteMinGainForDebug: TimeInterval = 20
    private let fasterRouteMajorChangeMinGain: TimeInterval = 300
    private let fasterRouteMajorChangeMinGainForDebug: TimeInterval = 120
    private let fasterRouteAutoApplyGain: TimeInterval = 180
    private let fasterRouteAutoApplyGainForDebug: TimeInterval = 60
    private let fasterRouteSuggestCooldown: TimeInterval = 150
    private let fasterRouteIgnoreSimilarityThreshold = 0.85
    private let fasterRouteMajorChangeSignatureThreshold = 1.2
    private let fasterRouteMajorChangeMinDivergenceDistance: CLLocationDistance = 400
    private let fasterRouteImmediateDivergenceDistance: CLLocationDistance = 2_000
    private let fasterRouteMaxDivergenceDistance: CLLocationDistance = 15_000
    private let periodicRerouteLocationThreshold: CLLocationDistance = 70
    private let healthMonitorInterval: TimeInterval = 5
    private let staleLocationThreshold: TimeInterval = 15
    private let severeStaleLocationThreshold: TimeInterval = 35
    private let selfRecoveryCooldown: TimeInterval = 12
    private let locationFailureRecoveryCooldown: TimeInterval = 6
    private let routeRequestLockTimeout: TimeInterval = 20
    private let debugAutoFollowResumeDelay: TimeInterval = 4
    private let debugDriveUpdateInterval: TimeInterval = 0.25
    private let debugDriveMinTickInterval: TimeInterval = 0.05
    private let debugDriveMaxTickInterval: TimeInterval = 1.0
    private let debugTurnApproachDistance: CLLocationDistance = 180
    private let debugArrivalApproachDistance: CLLocationDistance = 260
    private let cameraTurnFocusMaxDistance: CLLocationDistance = 1_200
    private let cameraTurnFocusMinDistance: CLLocationDistance = 120
    private let traveledPathMinSegment: CLLocationDistance = 6
    private let traveledPathMaxPointCount = 3600
    private let traveledPathTrimBatch = 600
    private let arrivalRatingStoreKey = "MapNavApp.arrivalRatings"
    private static let arrivalClockFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ja_JP")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    override init() {
        super.init()
        locationManager.delegate = self
        speaker.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        locationManager.activityType = .automotiveNavigation
        locationManager.distanceFilter = 5
        locationManager.pausesLocationUpdatesAutomatically = false
        #if os(iOS)
        locationManager.allowsBackgroundLocationUpdates = true
        if #available(iOS 11.0, *) {
            locationManager.showsBackgroundLocationIndicator = false
        }
        #endif
    }

    deinit {
        rerouteTimer?.invalidate()
        healthMonitorTimer?.invalidate()
        debugDriveTimer?.invalidate()
        tollQuoteTasks.values.forEach { $0.cancel() }
    }

    func start() {
        if didStartEngine {
            ensureRuntimeActive(aggressive: false)
            return
        }
        didStartEngine = true
        lastLocationUpdateAt = Date()
        refreshLocationAuthorizationState(requestIfNeeded: true, surfaceStatus: true)
        startPeriodicRerouteTimer()
        startHealthMonitorTimer()
    }

    func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .active:
            ensureRuntimeActive(aggressive: true)
        case .background:
            ensureRuntimeActive(aggressive: false)
        case .inactive:
            break
        @unknown default:
            ensureRuntimeActive(aggressive: false)
        }
    }

    private func hasUsableLocationAuthorization(_ status: CLAuthorizationStatus) -> Bool {
        #if os(macOS)
        return status == .authorizedAlways
        #else
        return status == .authorizedWhenInUse || status == .authorizedAlways
        #endif
    }

    private func refreshLocationAuthorizationState(requestIfNeeded: Bool, surfaceStatus: Bool) {
        let status = locationManager.authorizationStatus
        switch status {
        case .notDetermined:
            if surfaceStatus {
                setTransientStatus("位置情報の許可を待っています。ダイアログで許可してください")
            }
            if requestIfNeeded {
                locationManager.requestWhenInUseAuthorization()
            }
        case .denied, .restricted:
            if surfaceStatus {
                setTransientStatus("位置情報の権限が必要です。設定を確認してください")
            }
        default:
            clearLocationPermissionStatusIfNeeded()
        }
    }

    private func clearLocationPermissionStatusIfNeeded() {
        guard let transientStatusMessage else { return }
        let permissionMessages = [
            "位置情報の許可を待っています。ダイアログで許可してください",
            "位置情報の権限が必要です。設定を確認してください",
        ]
        if permissionMessages.contains(transientStatusMessage) {
            clearTransientStatus()
        }
    }

    var presentationMode: NavigationPresentationMode {
        if hasArrived {
            return .arrived
        }
        if isGuidanceActive {
            return .guiding
        }
        if destination != nil || routePolyline != nil || !routeAlternatives.isEmpty {
            return .preview
        }
        return .idle
    }

    func searchAndSetDestination(query: String) {
        let cleaned = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        let requestID = beginSearchRequest()
        setTransientStatus("検索中...")
        searchCandidateMetrics = [:]

        let attempts = buildSearchAttempts(from: cleaned)
        executeSearchAttempts(attempts, index: 0, requestID: requestID) { [weak self] items in
            guard let self else { return }
            guard requestID == latestSearchRequestID else { return }
            guard !items.isEmpty else {
                self.setTransientStatus("目的地が見つかりませんでした。別のキーワードを試してください")
                self.searchCandidates = []
                return
            }
            self.searchCandidates = Array(items.prefix(8))
            self.updateSearchCandidateMetrics(for: self.searchCandidates)
            self.setTransientStatus("候補から場所を選択してください")
        }
    }

    func selectDestination(_ item: MKMapItem) {
        invalidateSearchRequests()
        if isDebugDriving {
            stopDebugDrive()
        }
        isGuidanceActive = false
        hasArrived = false
        arrivalRating = 0
        didSpeakNearArrival = false
        didSpeakArrival = false
        selectedRouteIndex = 0
        preferredRouteSignature = nil
        fasterRouteSuggestion = nil
        ignoredSuggestionSignature = nil
        inFlightRouteRequestID = nil
        inFlightRouteRequestStartedAt = Date.distantPast
        consecutiveRouteCalculationFailureCount = 0
        currentRoute = nil
        steps = []
        stepEndDistancesAlongRoute = []
        stepIndex = 0
        routeAlternatives = []
        routePolyline = nil
        traveledPolyline = nil
        traveledCoordinates = []
        clearExternalTollQuotes()
        expresswayProgressEntries = []
        etaText = "計算中"
        arrivalTimeText = "-"
        remainingDistanceText = "-"
        upcomingInstructionText = "次の次の案内はありません"
        navigationGoalText = "目標: 目的地を選択"
        smoothedRemainingSeconds = nil
        waypoints = []
        destination = item
        searchCandidates = []
        searchCandidateMetrics = [:]
        setTransientStatus("ルート計算中...")
        calculateRoute(reason: .destinationChanged)
    }

    func addWaypoint(_ item: MKMapItem) {
        guard destination != nil else {
            setTransientStatus("先に目的地を設定してください")
            return
        }
        guard !Self.samePlace(item, destination) else {
            setTransientStatus("目的地と同じ場所は経由地に設定できません")
            return
        }
        guard !waypoints.contains(where: { Self.samePlace($0, item) }) else {
            setTransientStatus("同じ経由地はすでに追加済みです")
            return
        }
        guard waypoints.count < 3 else {
            setTransientStatus("経由地は最大3件までです")
            return
        }

        var updated = waypoints
        updated.append(item)
        waypoints = updated
        setTransientStatus("経由地を追加しました。ルートを再計算します")
        calculateRoute(reason: .destinationChanged, force: true)
    }

    func removeWaypoint(at index: Int) {
        guard waypoints.indices.contains(index) else { return }
        var updated = waypoints
        updated.remove(at: index)
        waypoints = updated
        if destination != nil {
            setTransientStatus("経由地を更新しました。ルートを再計算します")
            calculateRoute(reason: .destinationChanged, force: true)
        }
    }

    func clearWaypoints() {
        guard !waypoints.isEmpty else { return }
        waypoints = []
        if destination != nil {
            setTransientStatus("経由地をクリアしました。ルートを再計算します")
            calculateRoute(reason: .destinationChanged, force: true)
        }
    }

    func clearSearchCandidates() {
        searchCandidates = []
        searchCandidateMetrics = [:]
    }

    func clearTransientStatus() {
        transientStatusMessage = nil
    }

    func setVoiceGuidanceEnabled(_ enabled: Bool) {
        guard isVoiceGuidanceEnabled != enabled else { return }
        isVoiceGuidanceEnabled = enabled
        if !enabled {
            stopVoicePlayback()
        }
    }

    private func activeRouteTarget() -> MKMapItem? {
        if let waypoint = waypoints.first {
            return waypoint
        }
        return destination
    }

    private func buildSearchAttempts(from query: String) -> [SearchAttempt] {
        let compact = query.replacingOccurrences(of: "　", with: " ")
        let noSpace = compact.replacingOccurrences(of: " ", with: "")

        var attempts: [SearchAttempt] = []
        func appendAttempt(query: String, useNearbyRegion: Bool) {
            let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            guard !attempts.contains(where: { $0.query == trimmed && $0.useNearbyRegion == useNearbyRegion }) else { return }
            attempts.append(SearchAttempt(query: trimmed, useNearbyRegion: useNearbyRegion))
        }

        appendAttempt(query: compact, useNearbyRegion: true)
        appendAttempt(query: noSpace, useNearbyRegion: true)
        appendAttempt(query: compact, useNearbyRegion: false)
        appendAttempt(query: noSpace, useNearbyRegion: false)
        return attempts
    }

    private func executeSearchAttempts(
        _ attempts: [SearchAttempt],
        index: Int,
        requestID: UInt64,
        accumulatedItems: [MKMapItem] = [],
        completion: @escaping ([MKMapItem]) -> Void
    ) {
        guard requestID == latestSearchRequestID else { return }
        guard attempts.indices.contains(index) else {
            completion(Self.uniqueMapItems(accumulatedItems))
            return
        }

        let attempt = attempts[index]
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = attempt.query
        request.resultTypes = [.pointOfInterest, .address]
        if attempt.useNearbyRegion, let region = nearbySearchRegion() {
            request.region = region
        }

        MKLocalSearch(request: request).start { [weak self] response, _ in
            guard let self else { return }
            guard requestID == latestSearchRequestID else { return }
            let combinedItems = Self.uniqueMapItems(accumulatedItems + (response?.mapItems ?? []))
            if combinedItems.count >= 8 {
                completion(Array(combinedItems.prefix(8)))
                return
            }
            self.executeSearchAttempts(
                attempts,
                index: index + 1,
                requestID: requestID,
                accumulatedItems: combinedItems,
                completion: completion
            )
        }
    }

    @discardableResult
    private func beginSearchRequest() -> UInt64 {
        searchRequestSequence += 1
        latestSearchRequestID = searchRequestSequence
        return latestSearchRequestID
    }

    private func invalidateSearchRequests() {
        _ = beginSearchRequest()
    }

    @discardableResult
    private func beginRouteRequest() -> UInt64 {
        routeRequestSequence += 1
        latestRouteRequestID = routeRequestSequence
        return latestRouteRequestID
    }

    private func nearbySearchRegion() -> MKCoordinateRegion? {
        guard let currentLocation else { return nil }
        return MKCoordinateRegion(
            center: currentLocation.coordinate,
            latitudinalMeters: 80_000,
            longitudinalMeters: 80_000
        )
    }

    private func updateSearchCandidateMetrics(for items: [MKMapItem]) {
        guard let currentLocation else { return }
        let source = MKMapItem(placemark: MKPlacemark(coordinate: currentLocation.coordinate))

        for item in Array(items.prefix(6)) {
            let key = Self.searchCandidateKey(for: item)
            let straightDistance = currentLocation.distance(
                from: CLLocation(
                    latitude: item.placemark.coordinate.latitude,
                    longitude: item.placemark.coordinate.longitude
                )
            )
            searchCandidateMetrics[key] = SearchCandidateMetric(distance: straightDistance, expectedTravelTime: nil)

            let request = MKDirections.Request()
            request.source = source
            request.destination = item
            request.transportType = .automobile
            request.departureDate = Date()
            MKDirections(request: request).calculateETA { [weak self] response, _ in
                guard let self else { return }
                guard let response else { return }
                Task { @MainActor in
                    guard self.searchCandidates.contains(where: { Self.searchCandidateKey(for: $0) == key }) else { return }
                    self.searchCandidateMetrics[key] = SearchCandidateMetric(
                        distance: response.distance,
                        expectedTravelTime: response.expectedTravelTime
                    )
                }
            }
        }
    }

    func toggleGuidance() {
        if isGuidanceActive {
            stopGuidance()
        } else {
            startGuidance()
        }
    }

    var hasFasterRouteSuggestion: Bool {
        fasterRouteSuggestion != nil
    }

    var fasterRouteSuggestionDetailText: String {
        guard let suggestion = fasterRouteSuggestion else { return "" }
        let gainRoundedText = Self.roundedMinuteText(from: suggestion.gainSeconds)
        let gainPreciseText = Self.preciseDurationText(from: suggestion.gainSeconds)
        let divergenceText: String
        if let divergence = suggestion.divergenceDistance {
            divergenceText = "・分岐まで約\(Self.formatDistance(divergence))"
        } else {
            divergenceText = ""
        }
        if routeAlternatives.indices.contains(suggestion.routeIndex) {
            let route = routeAlternatives[suggestion.routeIndex]
            let arrival = Self.arrivalClockFormatter.string(from: Date().addingTimeInterval(route.expectedTravelTime))
            if routeAlternatives.indices.contains(selectedRouteIndex) {
                let currentRoute = routeAlternatives[selectedRouteIndex]
                let currentArrival = Self.arrivalClockFormatter.string(
                    from: Date().addingTimeInterval(currentRoute.expectedTravelTime)
                )
                return "\(gainPreciseText)短縮 (約\(gainRoundedText))・到着 \(currentArrival)→\(arrival)\(divergenceText)・\(suggestion.reason)"
            }
            return "\(gainPreciseText)短縮 (約\(gainRoundedText))\(divergenceText)・\(suggestion.reason)・\(arrival)着"
        }
        return "\(gainPreciseText)短縮 (約\(gainRoundedText))\(divergenceText)・\(suggestion.reason)"
    }

    func applyFasterRouteSuggestion() {
        guard let suggestion = fasterRouteSuggestion else { return }
        guard routeAlternatives.indices.contains(suggestion.routeIndex) else {
            fasterRouteSuggestion = nil
            return
        }
        selectedRouteIndex = suggestion.routeIndex
        preferredRouteSignature = routeSignature(for: routeAlternatives[suggestion.routeIndex])
        fasterRouteSuggestion = nil
        ignoredSuggestionSignature = nil
        applyRoute(routeAlternatives[suggestion.routeIndex], reason: .routeSelected)
        speak("より早い経路に切り替えます")
    }

    func dismissFasterRouteSuggestion() {
        guard let suggestion = fasterRouteSuggestion else { return }
        if routeAlternatives.indices.contains(suggestion.routeIndex) {
            ignoredSuggestionSignature = routeSignature(for: routeAlternatives[suggestion.routeIndex])
        } else {
            ignoredSuggestionSignature = nil
        }
        ignoredSuggestionAt = Date()
        fasterRouteSuggestion = nil
    }

    func selectRoute(index: Int) {
        guard !isGuidanceActive else { return }
        guard routeAlternatives.indices.contains(index) else { return }
        selectedRouteIndex = index
        preferredRouteSignature = routeSignature(for: routeAlternatives[index])
        fasterRouteSuggestion = nil
        applyRoute(routeAlternatives[index], reason: .routeSelected)
    }

    func routeBadge(at index: Int) -> String {
        if index == 0 { return "おすすめ" }
        return "代替\(index)"
    }

    func routeSummary(at index: Int) -> String {
        guard routeAlternatives.indices.contains(index) else { return "-" }
        let route = routeAlternatives[index]
        return "\(Self.formatDuration(route.expectedTravelTime)) ・ \(Self.formatDistance(route.distance))"
    }

    func routePassageSummaryText(at index: Int) -> String {
        guard routeAlternatives.indices.contains(index) else { return "-" }
        let route = routeAlternatives[index]
        let points = Self.routePassagePoints(in: route, maxCount: 3)
        if points.isEmpty {
            return "経由情報なし"
        }
        return points.joined(separator: " → ")
    }

    func routePassageDetailText(at index: Int) -> String {
        guard routeAlternatives.indices.contains(index) else { return "-" }
        let route = routeAlternatives[index]
        let points = Self.routePassagePoints(in: route, maxCount: 5)
        if points.isEmpty {
            return "主要道路情報を取得できませんでした"
        }
        return points.joined(separator: " → ")
    }

    func routeDeltaText(at index: Int) -> String {
        guard routeAlternatives.indices.contains(index) else { return "-" }
        guard let fastest = routeAlternatives.map(\.expectedTravelTime).min() else { return "-" }
        let delta = routeAlternatives[index].expectedTravelTime - fastest
        if delta < 60 {
            return "最速"
        }
        return "+\(Int((delta / 60).rounded()))分"
    }

    func routeArrivalText(at index: Int) -> String {
        guard routeAlternatives.indices.contains(index) else { return "-" }
        let route = routeAlternatives[index]
        return Self.arrivalClockFormatter.string(from: Date().addingTimeInterval(route.expectedTravelTime))
    }

    func routeHasToll(at index: Int) -> Bool {
        guard routeAlternatives.indices.contains(index) else { return false }
        let route = routeAlternatives[index]
        if let quote = routeTollState(for: route).quote {
            return quote.hasTollRoad
        }
        return Self.routeMayRequireToll(route)
    }

    func routeUsesExpressway(at index: Int) -> Bool {
        guard routeAlternatives.indices.contains(index) else { return false }
        let route = routeAlternatives[index]
        return Self.expresswayDistance(in: route) > 0
    }

    func routeRoadTypeText(at index: Int) -> String {
        guard routeAlternatives.indices.contains(index) else { return "-" }
        let route = routeAlternatives[index]
        let expresswayDistance = Self.expresswayDistance(in: route)
        let ratio = expresswayDistance / max(route.distance, 1)
        if ratio >= 0.45 {
            return "高速道路中心"
        }
        if ratio > 0 {
            return "一部 高速道路"
        }
        return "一般道中心"
    }

    func routeTollText(at index: Int) -> String {
        guard routeAlternatives.indices.contains(index) else { return "-" }
        let route = routeAlternatives[index]
        let state = routeTollState(for: route)
        if let quote = state.quote {
            return tollDisplayText(for: quote)
        }
        if state.isLoading {
            return "料金取得中..."
        }
        if Self.hasExplicitNoTollNotice(route) {
            return "料金なし"
        }
        if let amount = Self.tollAmountText(in: route.advisoryNotices), Self.routeMayRequireToll(route) {
            return "料金目安 \(amount)（推定）"
        }
        if Self.routeMayRequireToll(route) {
            return "料金情報未取得（有料道路の可能性）"
        }
        return "料金なし"
    }

    func routeTollStatusText(at index: Int) -> String? {
        guard routeAlternatives.indices.contains(index) else { return nil }
        let route = routeAlternatives[index]
        let state = routeTollState(for: route)
        if state.isLoading {
            return "HERE 取得中"
        }
        if let quote = state.quote {
            let methods = quote.paymentMethods
                .map(Self.displayPaymentMethodName)
                .filter { !$0.isEmpty }
            if methods.isEmpty {
                return "HERE"
            }
            return "HERE ・ \(methods.joined(separator: " / "))"
        }
        if Self.routeMayRequireToll(route) {
            return "MapKit 推定"
        }
        return nil
    }

    func routeExpresswayShareText(at index: Int) -> String {
        guard routeAlternatives.indices.contains(index) else { return "-" }
        let route = routeAlternatives[index]
        let expresswayDistance = Self.expresswayDistance(in: route)
        let ratio = min(max(expresswayDistance / max(route.distance, 1), 0), 1)
        return "高速 \(Int((ratio * 100).rounded()))%"
    }

    func routeColor(at index: Int) -> Color {
        switch index {
        case 0: return .blue
        case 1: return .green
        case 2: return .orange
        default: return .gray
        }
    }

    func searchCandidateMetricText(for item: MKMapItem) -> String {
        let key = Self.searchCandidateKey(for: item)
        if let metric = searchCandidateMetrics[key] {
            let distanceText = Self.formatDistance(metric.distance)
            if let eta = metric.expectedTravelTime {
                return "車で約\(Self.formatDuration(eta)) ・ \(distanceText)"
            }
            return "距離 \(distanceText) ・ 時間計算中"
        }

        if let currentLocation {
            let distance = currentLocation.distance(
                from: CLLocation(
                    latitude: item.placemark.coordinate.latitude,
                    longitude: item.placemark.coordinate.longitude
                )
            )
            return "距離 \(Self.formatDistance(distance)) ・ 時間計算中"
        }

        return "時間計算中"
    }

    var hasExpresswayProgressEntries: Bool {
        !expresswayProgressEntries.isEmpty
    }

    func submitArrivalRating(_ rating: Int) {
        let normalized = min(max(rating, 1), 5)
        arrivalRating = normalized
        guard hasArrived else { return }
        saveArrivalRating(normalized, for: destination)
    }

    func recenterOnUser() {
        let targetMode: CameraTrackingMode
        if isDebugDriving, isGuidanceActive {
            targetMode = .followHeading
        } else {
            targetMode = isHeadingTrackingEnabled ? .followHeading : .followNorthUp
        }
        setTrackingMode(targetMode)
        smoothedCameraCenter = nil
        smoothedCameraDistance = nil
        smoothedCameraHeading = nil
        lastCameraUpdateAt = Date.distantPast
        forceCenterOnNextCameraUpdate = true
        lastManualBrowsingAt = Date.distantPast
        if isDebugDriving, let debugCoordinate, CLLocationCoordinate2DIsValid(debugCoordinate) {
            let location = CLLocation(latitude: debugCoordinate.latitude, longitude: debugCoordinate.longitude)
            let nextTurnDistance = updateGuidance(with: location)
            updateEtaFromCurrentPosition(location)
            updateCamera(for: location, nextTurnDistance: nextTurnDistance)
            return
        }

        guard let currentLocation else { return }
        let nextTurnDistance = updateGuidance(with: currentLocation)
        updateEtaFromCurrentPosition(currentLocation)
        updateCamera(for: currentLocation, nextTurnDistance: nextTurnDistance)
    }

    func toggleDirectionTracking() {
        if trackingMode == .followHeading {
            setTrackingMode(.followNorthUp)
        } else {
            setTrackingMode(.followHeading)
        }
        if isDebugDriving, let debugCoordinate {
            let location = CLLocation(latitude: debugCoordinate.latitude, longitude: debugCoordinate.longitude)
            let nextTurnDistance = updateGuidance(with: location)
            updateEtaFromCurrentPosition(location)
            updateCamera(for: location, nextTurnDistance: nextTurnDistance)
            return
        }
        if let currentLocation {
            let nextTurnDistance = updateGuidance(with: currentLocation)
            updateEtaFromCurrentPosition(currentLocation)
            updateCamera(for: currentLocation, nextTurnDistance: nextTurnDistance)
        }
    }

    func setManualBrowsingMode() {
        lastManualBrowsingAt = Date()
        setTrackingMode(.free)
    }

    func rerouteNow() {
        guard destination != nil else { return }
        setTransientStatus("ルート再計算中...")
        calculateRoute(reason: .manualRefresh, force: true)
    }

#if DEBUG
    var canDebugForceFasterRouteSuggestion: Bool {
        guard isDebugDriving, isGuidanceActive else { return false }
        guard routeAlternatives.count > 1 else { return false }
        guard routeAlternatives.indices.contains(selectedRouteIndex) else { return false }
        let currentEta = routeAlternatives[selectedRouteIndex].expectedTravelTime
        guard let bestIndex = routeAlternatives.indices
            .filter({ $0 != selectedRouteIndex })
            .min(by: { routeAlternatives[$0].expectedTravelTime < routeAlternatives[$1].expectedTravelTime }) else {
            return false
        }
        return routeAlternatives[bestIndex].expectedTravelTime < currentEta
    }

    func debugCheckFasterRouteNow() {
        guard isDebugDriving else {
            setTransientStatus("デバッグ走行中のみ実行できます")
            return
        }
        guard isGuidanceActive else {
            setTransientStatus("案内開始後に実行できます")
            return
        }
        rerouteNow()
    }

    func debugForceFasterRouteSuggestion() {
        guard isDebugDriving else {
            setTransientStatus("デバッグ走行中のみ実行できます")
            return
        }
        guard isGuidanceActive else {
            setTransientStatus("案内開始後に実行できます")
            return
        }
        guard routeAlternatives.count > 1 else {
            setTransientStatus("代替ルートがないため表示できません")
            return
        }
        guard routeAlternatives.indices.contains(selectedRouteIndex) else {
            setTransientStatus("ルート状態を更新してから再実行してください")
            return
        }
        let currentRoute = routeAlternatives[selectedRouteIndex]
        guard let bestIndex = routeAlternatives.indices
            .filter({ $0 != selectedRouteIndex })
            .min(by: { routeAlternatives[$0].expectedTravelTime < routeAlternatives[$1].expectedTravelTime }) else {
            return
        }
        let bestRoute = routeAlternatives[bestIndex]
        let gain = currentRoute.expectedTravelTime - bestRoute.expectedTravelTime
        guard gain > 0 else {
            setTransientStatus("現在ルートが最速のため候補はありません")
            return
        }

        let currentCongested = Self.containsCongestionNotice(currentRoute)
        let bestCongested = Self.containsCongestionNotice(bestRoute)
        let reasonText: String
        if currentCongested && !bestCongested {
            reasonText = "渋滞回避（デバッグ）"
        } else if currentCongested {
            reasonText = "交通遅延回避（デバッグ）"
        } else {
            reasonText = "交通状況の変化（デバッグ）"
        }

        let divergenceDistance = routeDivergenceDistance(from: currentRoute, to: bestRoute)
        fasterRouteSuggestion = FasterRouteSuggestion(
            routeIndex: bestIndex,
            gainSeconds: gain,
            reason: reasonText,
            divergenceDistance: divergenceDistance
        )
        ignoredSuggestionSignature = nil
        ignoredSuggestionAt = Date.distantPast
        setTransientStatus("デバッグ: より早い経路候補を表示しました")
        speak("デバッグ。より早い経路候補を表示しました")
    }
#endif

    func showRouteOverview() {
        guard let route = currentRoute else { return }
        setTrackingMode(.free)
        smoothedCameraCenter = nil
        smoothedCameraDistance = nil
        smoothedCameraHeading = nil
        var rect = route.polyline.boundingMapRect

        if let coordinate = isDebugDriving ? debugCoordinate : currentLocation?.coordinate {
            rect = rect.union(Self.pointRect(for: coordinate))
        }
        for waypoint in waypoints {
            rect = rect.union(Self.pointRect(for: waypoint.placemark.coordinate))
        }
        if let destinationCoordinate = destination?.placemark.coordinate {
            rect = rect.union(Self.pointRect(for: destinationCoordinate))
        }

        cameraPosition = .rect(Self.expandedMapRect(rect, scale: 1.35))
    }

    private func startPeriodicRerouteTimer() {
        rerouteTimer?.invalidate()
        rerouteTimer = Timer.scheduledTimer(withTimeInterval: periodicRerouteInterval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.calculateRoute(reason: .periodicRefresh)
            }
        }
    }

    private func startHealthMonitorTimer() {
        healthMonitorTimer?.invalidate()
        healthMonitorTimer = Timer.scheduledTimer(withTimeInterval: healthMonitorInterval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.runHealthCheck()
            }
        }
    }

    private func ensureRuntimeActive(aggressive: Bool) {
        if rerouteTimer == nil {
            startPeriodicRerouteTimer()
        }
        if healthMonitorTimer == nil {
            startHealthMonitorTimer()
        }
        guard !isDebugDriving else { return }
        let status = locationManager.authorizationStatus
        if hasUsableLocationAuthorization(status) {
            clearLocationPermissionStatusIfNeeded()
            locationManager.startUpdatingLocation()
            if aggressive {
                locationManager.requestLocation()
            }
        } else if aggressive {
            refreshLocationAuthorizationState(requestIfNeeded: status == .notDetermined, surfaceStatus: true)
        }
    }

    private func runHealthCheck() {
        guard didStartEngine else { return }
        ensureRuntimeActive(aggressive: false)
        guard !isDebugDriving else { return }
        let status = locationManager.authorizationStatus
        guard hasUsableLocationAuthorization(status) else { return }

        let staleSeconds = Date().timeIntervalSince(lastLocationUpdateAt)
        if staleSeconds >= staleLocationThreshold {
            locationManager.startUpdatingLocation()
        }

        if staleSeconds >= severeStaleLocationThreshold,
           Date().timeIntervalSince(lastSelfRecoveryAttemptAt) >= selfRecoveryCooldown {
            lastSelfRecoveryAttemptAt = Date()
            locationManager.requestLocation()
            if isGuidanceActive, destination != nil, currentRoute == nil {
                calculateRoute(reason: .periodicRefresh, force: true)
            }
        }
    }

    private func handleLocationFailure(_ error: Error) {
        guard !isDebugDriving else { return }
        if let clError = error as? CLError, clError.code == .denied {
            refreshLocationAuthorizationState(requestIfNeeded: false, surfaceStatus: true)
            return
        }

        guard Date().timeIntervalSince(lastLocationErrorRecoveryAt) >= locationFailureRecoveryCooldown else { return }
        lastLocationErrorRecoveryAt = Date()

        let status = locationManager.authorizationStatus
        guard hasUsableLocationAuthorization(status) else { return }
        locationManager.startUpdatingLocation()
        locationManager.requestLocation()
        if isGuidanceActive, destination != nil, currentRoute == nil {
            calculateRoute(reason: .periodicRefresh, force: true)
        }
    }

    private func calculateRoute(reason: RerouteReason, force: Bool = false) {
        guard let target = activeRouteTarget(), !hasArrived else { return }
        guard let currentLocation else {
            shouldCalculateRouteWhenLocationBecomesAvailable = true
            if currentRoute == nil || reason == .destinationChanged {
                setTransientStatus("現在地を取得中です。取得できしだいルートを計算します")
            }
            return
        }
        shouldCalculateRouteWhenLocationBecomesAvailable = false
        if reason == .periodicRefresh, !isGuidanceActive {
            return
        }
        let lockAge = Date().timeIntervalSince(inFlightRouteRequestStartedAt)
        let canBypassInFlightLock = force || reason == .destinationChanged || reason == .offRoute
        if inFlightRouteRequestID != nil, lockAge < routeRequestLockTimeout, !canBypassInFlightLock {
            return
        }
        if inFlightRouteRequestID != nil {
            inFlightRouteRequestID = nil
        }
        if !force {
            guard Date().timeIntervalSince(lastRerouteAt) >= minRerouteGap else { return }
        }
        lastRerouteAt = Date()
        if reason == .periodicRefresh {
            lastPeriodicRefreshRequestAt = Date()
            lastPeriodicRefreshLocation = currentLocation
        }
        let requestID = beginRouteRequest()
        inFlightRouteRequestID = requestID
        inFlightRouteRequestStartedAt = Date()

        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: currentLocation.coordinate))
        request.destination = target
        request.transportType = .automobile
        request.requestsAlternateRoutes = true
        request.departureDate = Date()

        MKDirections(request: request).calculate { [weak self] response, _ in
            guard let self else { return }
            Task { @MainActor in
                if self.inFlightRouteRequestID == requestID {
                    self.inFlightRouteRequestID = nil
                }
                guard requestID == self.latestRouteRequestID else { return }
                guard let routes = response?.routes, !routes.isEmpty else {
                    self.handleRouteCalculationFailure(reason: reason)
                    return
                }
                self.consecutiveRouteCalculationFailureCount = 0
                self.applyRoutes(routes, reason: reason)
            }
        }
    }

    private func handleRouteCalculationFailure(reason: RerouteReason) {
        consecutiveRouteCalculationFailureCount += 1

        if let currentRoute {
            if routeAlternatives.isEmpty {
                routeAlternatives = [currentRoute]
                selectedRouteIndex = 0
            } else if !routeAlternatives.indices.contains(selectedRouteIndex) {
                selectedRouteIndex = 0
            }
            routePolyline = currentRoute.polyline
            if reason == .offRoute {
                setTransientStatus("再計算に失敗しました。現在の案内で継続します")
            } else {
                setTransientStatus("通信が不安定です。現在のルートで継続します")
            }
            return
        }

        setTransientStatus("ルートが見つかりませんでした")
        routeAlternatives = []
        routePolyline = nil
        expresswayProgressEntries = []
        etaText = "計算中"
        arrivalTimeText = "-"
        remainingDistanceText = "-"
    }

    private func applyRoutes(_ routes: [MKRoute], reason: RerouteReason) {
        let sorted = routes.sorted { $0.expectedTravelTime < $1.expectedTravelTime }
        let trimmed = Array(sorted.prefix(3))
        routeAlternatives = trimmed
        clearTransientStatus()
        pruneExternalTollQuotes(to: trimmed)

        if reason == .destinationChanged {
            selectedRouteIndex = 0
            preferredRouteSignature = routeSignature(for: trimmed[0])
        } else if let preferredRouteSignature,
                  let matchedIndex = bestMatchingRouteIndex(for: preferredRouteSignature, in: trimmed) {
            selectedRouteIndex = matchedIndex
        } else {
            selectedRouteIndex = min(selectedRouteIndex, max(trimmed.count - 1, 0))
        }

        guard trimmed.indices.contains(selectedRouteIndex) else { return }
        applyRoute(trimmed[selectedRouteIndex], reason: reason)
        refreshTollQuotes(for: trimmed)
        updateFasterRouteSuggestionIfNeeded(routes: trimmed, currentIndex: selectedRouteIndex, reason: reason)
    }

    private func requestPeriodicRefreshFromLocationUpdate(_ location: CLLocation) {
        guard isGuidanceActive, !hasArrived, destination != nil else { return }
        guard Date().timeIntervalSince(lastPeriodicRefreshRequestAt) >= periodicRerouteInterval else { return }
        if let last = lastPeriodicRefreshLocation,
           location.distance(from: last) < periodicRerouteLocationThreshold {
            return
        }
        calculateRoute(reason: .periodicRefresh)
    }

    private func applyRoute(_ route: MKRoute, reason: RerouteReason) {
        currentRoute = route
        routePolyline = route.polyline
        preferredRouteSignature = routeSignature(for: route)
        shouldCalculateRouteWhenLocationBecomesAvailable = false
        steps = route.steps.filter { !$0.instructions.isEmpty && $0.distance > 8 }
        stepEndDistancesAlongRoute = buildStepEndDistancesAlongRoute(for: route, steps: steps)
        if reason == .destinationChanged || reason == .routeSelected || reason == .offRoute {
            smoothedRemainingSeconds = nil
        }
        if isDebugDriving {
            syncDebugDriveRoute(to: route)
        }
        stepIndex = bestStepIndex(for: steps, from: currentLocation)
        if reason != .periodicRefresh {
            spokenStepTokens = []
            lastSpokenCanonicalText = ""
            lastSpokenCanonicalAt = Date.distantPast
        }
        if reason != .periodicRefresh {
            didSpeakArrival = false
            didSpeakNearArrival = false
        }
        if reason == .destinationChanged || reason == .routeSelected {
            hasArrived = false
            arrivalRating = 0
        }

        if let currentLocation {
            updateEtaFromCurrentPosition(currentLocation)
        } else {
            etaText = Self.formatDuration(route.expectedTravelTime)
            remainingDistanceText = Self.formatDistance(route.distance)
            arrivalTimeText = Self.arrivalClockFormatter.string(from: Date().addingTimeInterval(route.expectedTravelTime))
        }

        if isGuidanceActive {
            if let currentStep = steps.indices.contains(stepIndex) ? steps[stepIndex] : nil {
                nextInstruction = Self.normalizedInstructionText(currentStep.instructions)
            } else {
                nextInstruction = "このまま直進"
            }
            updateUpcomingGuidanceTexts()
        } else {
            nextInstruction = "ルート確認OKなら「案内開始」を押してください"
            upcomingInstructionText = "次の次の案内はありません"
            navigationGoalText = "目標: ルートを確認してください"
        }

        if reason == .offRoute {
            speak("ルートを再検索しました")
        } else if reason == .manualRefresh, isGuidanceActive {
            speak("ルートを再計算しました")
        } else if reason == .routeSelected, isGuidanceActive {
            speak("ルートを切り替えました")
        }

        refreshExpresswayProgressEntries(for: route)
        refreshTollQuote(for: route)

        if !isGuidanceActive, reason == .destinationChanged || reason == .routeSelected {
            showRouteOverview()
        }
    }

    private func syncDebugDriveRoute(to route: MKRoute) {
        guard isDebugDriving else { return }
        let points = route.polyline.coordinates
        guard points.count > 1 else { return }
        let cumulative = Self.buildCumulativeDistances(points: points)
        guard let newTotalDistance = cumulative.last, newTotalDistance > 0 else { return }

        let oldTotalDistance = max(debugCumulativeDistances.last ?? newTotalDistance, 1)
        let oldProgressRatio = min(max(debugTraveledDistance / oldTotalDistance, 0), 1)
        var newDistance = oldProgressRatio * newTotalDistance

        if let coordinate = debugCoordinate ?? currentLocation?.coordinate {
            let projection = projectedDistanceAlongPolyline(
                for: coordinate,
                points: points,
                cumulative: cumulative,
                startSegmentIndex: 0
            )
            newDistance = min(max(projection.distance, 0), newTotalDistance)
        }

        debugRoutePoints = points
        debugCumulativeDistances = cumulative
        debugTraveledDistance = newDistance

        guard let snapped = Self.coordinate(at: newDistance, points: points, cumulative: cumulative) else { return }
        let speed = effectiveDebugSpeedMetersPerSecond(
            forProgressDistance: newDistance,
            totalDistance: newTotalDistance
        )
        let lookAhead = min(max(10, speed * 1.8), 55)
        let heading = debugHeading(atDistance: newDistance, lookAheadDistance: lookAhead) ?? lastHeadingDegrees
        if heading >= 0 {
            lastHeadingDegrees = heading
        }
        let snappedLocation = CLLocation(
            coordinate: snapped,
            altitude: 0,
            horizontalAccuracy: 4,
            verticalAccuracy: 8,
            course: heading,
            speed: speed,
            timestamp: Date()
        )
        debugCoordinate = snapped
        currentLocation = snappedLocation
        previousDebugCoordinateForHeading = snapped
        lastLocationUpdateAt = Date()
    }

    private func updateFasterRouteSuggestionIfNeeded(routes: [MKRoute], currentIndex: Int, reason: RerouteReason) {
        guard isGuidanceActive else {
            fasterRouteSuggestion = nil
            return
        }
        guard reason == .periodicRefresh || reason == .manualRefresh else {
            if reason == .offRoute || reason == .routeSelected {
                fasterRouteSuggestion = nil
            }
            return
        }
        guard routes.count > 1 else {
            fasterRouteSuggestion = nil
            return
        }
        guard routes.indices.contains(currentIndex) else {
            fasterRouteSuggestion = nil
            return
        }

        guard let bestIndex = routes.indices.min(by: { routes[$0].expectedTravelTime < routes[$1].expectedTravelTime }) else {
            fasterRouteSuggestion = nil
            return
        }
        if bestIndex == currentIndex {
            fasterRouteSuggestion = nil
            return
        }

        let currentRoute = routes[currentIndex]
        let bestRoute = routes[bestIndex]
        let gain = currentRoute.expectedTravelTime - bestRoute.expectedTravelTime
        let minGain = isDebugDriving ? fasterRouteMinGainForDebug : fasterRouteMinGain
        guard gain >= minGain else {
            fasterRouteSuggestion = nil
            return
        }

        let divergenceDistance = routeDivergenceDistance(from: currentRoute, to: bestRoute)
        if let divergenceDistance, divergenceDistance > fasterRouteMaxDivergenceDistance {
            fasterRouteSuggestion = nil
            return
        }

        let majorGain = isDebugDriving ? fasterRouteMajorChangeMinGainForDebug : fasterRouteMajorChangeMinGain
        guard gain >= majorGain else {
            fasterRouteSuggestion = nil
            return
        }

        let candidateSignature = routeSignature(for: bestRoute)
        let currentSignature = routeSignature(for: currentRoute)
        let signatureScore = routeSignatureScore(currentSignature, candidateSignature)
        let hasMajorGeometryChange: Bool
        if let divergenceDistance {
            hasMajorGeometryChange =
                divergenceDistance >= fasterRouteMajorChangeMinDivergenceDistance
                || signatureScore >= fasterRouteMajorChangeSignatureThreshold
        } else {
            hasMajorGeometryChange = signatureScore >= fasterRouteMajorChangeSignatureThreshold
        }
        guard hasMajorGeometryChange else {
            fasterRouteSuggestion = nil
            return
        }

        if Date().timeIntervalSince(ignoredSuggestionAt) < fasterRouteSuggestCooldown,
           let ignoredSuggestionSignature,
           routeSignatureScore(candidateSignature, ignoredSuggestionSignature) <= fasterRouteIgnoreSimilarityThreshold {
            return
        }

        let currentCongested = Self.containsCongestionNotice(currentRoute)
        let bestCongested = Self.containsCongestionNotice(bestRoute)
        let reasonText: String
        if currentCongested && !bestCongested {
            reasonText = "渋滞回避"
        } else if currentCongested {
            reasonText = "交通遅延回避"
        } else {
            reasonText = "交通状況の変化"
        }

        let autoApplyGain = isDebugDriving ? fasterRouteAutoApplyGainForDebug : fasterRouteAutoApplyGain
        if reason == .periodicRefresh,
           let divergenceDistance,
           divergenceDistance <= fasterRouteImmediateDivergenceDistance,
           gain >= autoApplyGain {
            selectedRouteIndex = bestIndex
            preferredRouteSignature = routeSignature(for: bestRoute)
            fasterRouteSuggestion = nil
            ignoredSuggestionSignature = nil
            applyRoute(bestRoute, reason: .routeSelected)
            speak("この先の分岐に向けて、より早い経路へ自動で切り替えます")
            return
        }

        let newSuggestion = FasterRouteSuggestion(
            routeIndex: bestIndex,
            gainSeconds: gain,
            reason: reasonText,
            divergenceDistance: divergenceDistance
        )
        if let existing = fasterRouteSuggestion,
           existing.routeIndex == newSuggestion.routeIndex,
           abs(existing.gainSeconds - newSuggestion.gainSeconds) < 30 {
            return
        }
        fasterRouteSuggestion = newSuggestion
        if reason == .manualRefresh {
            speak("より早い経路が見つかりました")
        }
    }

    @discardableResult
    private func updateGuidance(with location: CLLocation) -> CLLocationDistance? {
        guard isGuidanceActive else { return nil }
        if handleArrivalIfNeeded(location) {
            return nil
        }
        if isDebugDriving {
            catchUpStepIndexForDebugProgress()
        }
        guard stepIndex < steps.count else {
            nextInstruction = "まもなく到着です"
            upcomingInstructionText = "次の次の案内はありません"
            navigationGoalText = "目標: 目的地"
            if !didSpeakNearArrival {
                speak("まもなく目的地です")
                didSpeakNearArrival = true
            }
            return nil
        }
        let distance: CLLocationDistance
        if let route = currentRoute,
           stepIndex < stepEndDistancesAlongRoute.count,
           let progressDistance = progressDistanceAlongRoute(from: location.coordinate, route: route) {
            distance = max(0, stepEndDistancesAlongRoute[stepIndex] - progressDistance)
        } else if let target = steps[stepIndex].polyline.lastCoordinate {
            distance = location.distance(from: CLLocation(latitude: target.latitude, longitude: target.longitude))
        } else {
            return nil
        }

        let instruction = Self.normalizedInstructionText(steps[stepIndex].instructions)
        let spokenInstruction = speechInstruction(from: instruction)
        nextInstruction = "\(instruction) (約\(Self.formatDistance(distance))先)"
        updateUpcomingGuidanceTexts()

        let nearThreshold = debugNearAnnouncementDistance()
        let turnThreshold = debugTurnAnnouncementDistance()
        if distance <= nearThreshold {
            speakStepIfNeeded(
                step: stepIndex,
                stage: .near,
                text: nearAnnouncementSpeech(distance: distance, instruction: spokenInstruction)
            )
        }
        if distance <= turnThreshold {
            speakStepIfNeeded(step: stepIndex, stage: .turn, text: turnAnnouncementSpeech(from: spokenInstruction), force: true)
            stepIndex += 1
            updateUpcomingGuidanceTexts()
        }
        return distance
    }

    private func debugNearAnnouncementDistance() -> CLLocationDistance {
        guard isDebugDriving else { return 130 }
        let baseRouteDistance = currentRoute?.distance ?? 0
        let trackedRouteDistance = debugCumulativeDistances.last ?? 0
        let totalDistance = max(max(baseRouteDistance, trackedRouteDistance), max(debugTraveledDistance, 1))
        let speed = effectiveDebugSpeedMetersPerSecond(
            forProgressDistance: debugTraveledDistance,
            totalDistance: totalDistance
        )
        return min(220, max(130, speed * 3.8))
    }

    private func debugTurnAnnouncementDistance() -> CLLocationDistance {
        guard isDebugDriving else { return 35 }
        let baseRouteDistance = currentRoute?.distance ?? 0
        let trackedRouteDistance = debugCumulativeDistances.last ?? 0
        let totalDistance = max(max(baseRouteDistance, trackedRouteDistance), max(debugTraveledDistance, 1))
        let speed = effectiveDebugSpeedMetersPerSecond(
            forProgressDistance: debugTraveledDistance,
            totalDistance: totalDistance
        )
        return min(90, max(35, speed * 1.2))
    }

    private func catchUpStepIndexForDebugProgress() {
        guard isDebugDriving else { return }
        guard !stepEndDistancesAlongRoute.isEmpty else { return }
        let passMargin = max(10, debugTurnAnnouncementDistance() * 0.45)
        var hasAdvanced = false
        while stepIndex < stepEndDistancesAlongRoute.count {
            let remaining = stepEndDistancesAlongRoute[stepIndex] - debugTraveledDistance
            if remaining >= -passMargin {
                break
            }
            let instruction = steps.indices.contains(stepIndex)
                ? Self.normalizedInstructionText(steps[stepIndex].instructions)
                : "このまま直進"
            let spoken = speechInstruction(from: instruction)
            speakStepIfNeeded(step: stepIndex, stage: .turn, text: turnAnnouncementSpeech(from: spoken), force: true)
            stepIndex += 1
            hasAdvanced = true
        }
        if hasAdvanced {
            updateUpcomingGuidanceTexts()
        }
    }

    private func nearAnnouncementSpeech(distance: CLLocationDistance, instruction: String) -> String {
        let roundedMeters = Self.roundedAnnouncementDistanceMeters(distance)
        return "この先、\(roundedMeters)メートル、\(instruction)"
    }

    private func turnAnnouncementSpeech(from instruction: String) -> String {
        let cleaned = instruction.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("まもなく") {
            return cleaned
        }
        return "まもなく、\(cleaned)"
    }

    private func updateUpcomingGuidanceTexts() {
        guard isGuidanceActive else {
            upcomingInstructionText = "次の次の案内はありません"
            navigationGoalText = "目標: ルート確認"
            return
        }

        guard steps.indices.contains(stepIndex) else {
            upcomingInstructionText = "次の次の案内はありません"
            navigationGoalText = "目標: 目的地"
            return
        }

        let currentInstruction = Self.normalizedInstructionText(steps[stepIndex].instructions)
        navigationGoalText = Self.navigationGoalText(from: currentInstruction)

        let secondIndex = stepIndex + 1
        if steps.indices.contains(secondIndex) {
            let second = Self.normalizedInstructionText(steps[secondIndex].instructions)
            upcomingInstructionText = "次の次: \(second)"
        } else {
            upcomingInstructionText = "次の次の案内はありません"
        }
    }

    private func handleArrivalIfNeeded(_ location: CLLocation) -> Bool {
        if let firstWaypoint = waypoints.first {
            let waypointLocation = CLLocation(
                latitude: firstWaypoint.placemark.coordinate.latitude,
                longitude: firstWaypoint.placemark.coordinate.longitude
            )
            let waypointDistance = location.distance(from: waypointLocation)
            if waypointDistance <= 35 {
                var updated = waypoints
                let reached = updated.removeFirst()
                waypoints = updated
                stepIndex = max(stepIndex, steps.count)
                let reachedName = reached.name ?? "経由地"
                if waypoints.isEmpty {
                    setTransientStatus("経由地「\(reachedName)」に到着。目的地まで再ルート中...")
                } else {
                    setTransientStatus("経由地「\(reachedName)」に到着。次の経由地まで再ルート中...")
                }
                upcomingInstructionText = "次の次の案内はありません"
                navigationGoalText = "目標: 次の目的地"
                speak("経由地に到着しました。次の目的地へ向かいます")
                calculateRoute(reason: .destinationChanged, force: true)
                return true
            }
        }

        guard let destination else { return false }
        let destinationLocation = CLLocation(
            latitude: destination.placemark.coordinate.latitude,
            longitude: destination.placemark.coordinate.longitude
        )
        let destinationDistance = location.distance(from: destinationLocation)
        guard destinationDistance <= 35 else { return false }

        hasArrived = true
        stepIndex = max(stepIndex, steps.count)
        etaText = "0m"
        remainingDistanceText = "0m"
        arrivalTimeText = Self.arrivalClockFormatter.string(from: Date())
        arrivalRating = savedArrivalRating(for: destination)
        clearTransientStatus()
        nextInstruction = "お疲れ様でした。目的地に到着しました"
        upcomingInstructionText = "次の次の案内はありません"
        navigationGoalText = "目標: 到着"

        if !didSpeakArrival {
            speak("お疲れ様でした。目的地に到着しました")
            didSpeakArrival = true
        }
        return true
    }

    private func detectOffRoute(from location: CLLocation) {
        if !isGuidanceActive || hasArrived {
            return
        }
        guard let polyline = currentRoute?.polyline else { return }
        let distance = distanceFromRoute(location.coordinate, polyline: polyline)
        if distance > offRouteThreshold {
            setTransientStatus("ルート再計算中...")
            calculateRoute(reason: .offRoute)
        }
    }

    private func distanceFromRoute(_ coordinate: CLLocationCoordinate2D, polyline: MKPolyline) -> CLLocationDistance {
        guard polyline.pointCount > 1 else { return .greatestFiniteMagnitude }
        let point = MKMapPoint(coordinate)
        let latitudeScale = MKMetersPerMapPointAtLatitude(coordinate.latitude)
        let points = polyline.points()

        var minDistanceInMapPoints = Double.greatestFiniteMagnitude
        for index in 0..<(polyline.pointCount - 1) {
            let segmentDistance = distanceToSegment(point: point, a: points[index], b: points[index + 1])
            minDistanceInMapPoints = min(minDistanceInMapPoints, segmentDistance)
        }

        return minDistanceInMapPoints * latitudeScale
    }

    private func distanceToSegment(point: MKMapPoint, a: MKMapPoint, b: MKMapPoint) -> Double {
        let abx = b.x - a.x
        let aby = b.y - a.y
        if abx == 0, aby == 0 {
            return hypot(point.x - a.x, point.y - a.y)
        }

        let apx = point.x - a.x
        let apy = point.y - a.y
        let t = max(0, min(1, (apx * abx + apy * aby) / (abx * abx + aby * aby)))
        let projection = MKMapPoint(x: a.x + (t * abx), y: a.y + (t * aby))
        return hypot(point.x - projection.x, point.y - projection.y)
    }

    private func updateEtaFromCurrentPosition(_ location: CLLocation) {
        guard let route = currentRoute else { return }
        if hasArrived {
            etaText = "0m"
            remainingDistanceText = "0m"
            arrivalTimeText = Self.arrivalClockFormatter.string(from: Date())
            return
        }
        let remainingDistance = remainingDistanceAlongRoute(from: location.coordinate, route: route) ?? route.distance
        let remainingRatio = max(0, min(1, remainingDistance / max(route.distance, 1)))

        let mapBasedSeconds = max(1, route.expectedTravelTime * remainingRatio)
        let motionBasedSeconds: TimeInterval
        if isDebugDriving {
            let totalDistance = max(max(debugCumulativeDistances.last ?? route.distance, route.distance), 1)
            let progressDistance = max(0, min(totalDistance, totalDistance - remainingDistance))
            let simulatedSpeed = effectiveDebugSpeedMetersPerSecond(
                forProgressDistance: progressDistance,
                totalDistance: totalDistance
            )
            motionBasedSeconds = remainingDistance / max(0.3, simulatedSpeed)
        } else {
            let gpsSpeed = max(0, location.speed)
            if gpsSpeed > 1 {
                motionBasedSeconds = remainingDistance / gpsSpeed
            } else {
                motionBasedSeconds = mapBasedSeconds
            }
        }

        let rawSeconds = (mapBasedSeconds * 0.82) + (motionBasedSeconds * 0.18)
        let smoothed: TimeInterval
        if let previous = smoothedRemainingSeconds {
            smoothed = (previous * 0.7) + (rawSeconds * 0.3)
        } else {
            smoothed = rawSeconds
        }
        smoothedRemainingSeconds = smoothed

        let remainingSeconds = max(1, smoothed)
        etaText = Self.formatDuration(remainingSeconds)
        remainingDistanceText = Self.formatDistance(remainingDistance)
        arrivalTimeText = Self.arrivalClockFormatter.string(from: Date().addingTimeInterval(remainingSeconds))
        refreshExpresswayProgressEntries(for: route)
    }

    private func updateLiveDrivingStatus(with location: CLLocation) {
        if location.course >= 0 {
            lastHeadingDegrees = location.course
        }
        updateSpeedText(with: location)
        updateRoadText(with: location)
    }

    private func updateSpeedText(with location: CLLocation) {
        let speedKmh: Double
        if isDebugDriving {
            let routeDistance = debugCumulativeDistances.last ?? currentRoute?.distance ?? 0
            let totalDistance = max(max(routeDistance, debugTraveledDistance), 1)
            speedKmh = max(
                0,
                effectiveDebugSpeedMetersPerSecond(
                    forProgressDistance: debugTraveledDistance,
                    totalDistance: totalDistance
                ) * 3.6
            )
        } else {
            speedKmh = max(0, location.speed * 3.6)
        }
        currentSpeedText = "\(Int(speedKmh.rounded())) km/h"
    }

    private func updateRoadText(with location: CLLocation) {
        if let hint = roadHintFromCurrentStep() {
            currentRoadText = hint
        } else {
            currentRoadText = cachedRoadName
        }

        guard shouldRefreshRoadLookup(for: location) else { return }
        lastRoadLookupAt = Date()
        lastRoadLookupLocation = location

        geocoder.cancelGeocode()
        geocoder.reverseGeocodeLocation(location, preferredLocale: Locale(identifier: "ja_JP")) { [weak self] placemarks, _ in
            guard let self else { return }
            guard let placemark = placemarks?.first else { return }
            Task { @MainActor in
                guard let roadName = Self.roadName(from: placemark) else { return }
                self.cachedRoadName = roadName
                if self.roadHintFromCurrentStep() == nil {
                    self.currentRoadText = roadName
                }
            }
        }
    }

    private func resetTraveledPath(seedFromCurrentLocation: Bool) {
        traveledCoordinates.removeAll(keepingCapacity: true)
        traveledPolyline = nil
        guard seedFromCurrentLocation else { return }
        if let coordinate = isDebugDriving ? debugCoordinate : currentLocation?.coordinate {
            appendTraveledCoordinate(coordinate, force: true)
        }
    }

    private func appendTraveledCoordinate(_ coordinate: CLLocationCoordinate2D, force: Bool = false) {
        guard isGuidanceActive else { return }
        guard CLLocationCoordinate2DIsValid(coordinate) else { return }

        if let last = traveledCoordinates.last, !force {
            let moved = CLLocation(latitude: last.latitude, longitude: last.longitude)
                .distance(from: CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude))
            if moved < traveledPathMinSegment {
                return
            }
        }

        traveledCoordinates.append(coordinate)
        if traveledCoordinates.count > traveledPathMaxPointCount {
            traveledCoordinates.removeFirst(traveledPathTrimBatch)
        }

        guard traveledCoordinates.count > 1 else {
            traveledPolyline = nil
            return
        }
        traveledPolyline = MKPolyline(coordinates: traveledCoordinates, count: traveledCoordinates.count)
    }

    private func shouldRefreshRoadLookup(for location: CLLocation) -> Bool {
        if Date().timeIntervalSince(lastRoadLookupAt) < 7 {
            return false
        }
        if let lastRoadLookupLocation {
            let moved = location.distance(from: lastRoadLookupLocation)
            if moved < 80 {
                return false
            }
        }
        return true
    }

    private func roadHintFromCurrentStep() -> String? {
        guard isGuidanceActive, steps.indices.contains(stepIndex) else { return nil }
        let instruction = steps[stepIndex].instructions.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !instruction.isEmpty else { return nil }

        let patterns = [
            #"(?:国道|県道|府道|都道|市道)\s*[0-9０-９]+号(?:線)?[^\s、,。]*"#,
            #"[^\s、,。]*(?:自動車道|高速道路|街道|通り|道|線)[^\s、,。]*"#,
            #"[A-Za-z0-9\-\s]+(?:Expressway|Highway|Freeway|Road|Street|Avenue|Ave|St|Rd)\b"#
        ]

        for pattern in patterns {
            if let match = Self.firstRegexMatch(pattern: pattern, in: instruction) {
                return match.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        return nil
    }

    private func remainingDistanceAlongRoute(from coordinate: CLLocationCoordinate2D, route: MKRoute) -> CLLocationDistance? {
        let points = route.polyline.coordinates
        guard points.count > 1 else { return nil }

        var cumulative: [CLLocationDistance] = [0]
        cumulative.reserveCapacity(points.count)
        var total: CLLocationDistance = 0
        for index in 0..<(points.count - 1) {
            let a = CLLocation(latitude: points[index].latitude, longitude: points[index].longitude)
            let b = CLLocation(latitude: points[index + 1].latitude, longitude: points[index + 1].longitude)
            total += a.distance(from: b)
            cumulative.append(total)
        }

        let current = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        var bestDistance = CLLocationDistance.greatestFiniteMagnitude
        var progressDistance: CLLocationDistance = 0

        for index in 0..<(points.count - 1) {
            let a = points[index]
            let b = points[index + 1]
            let projection = projectedPoint(from: coordinate, onSegmentFrom: a, to: b)
            let projectedLocation = CLLocation(
                latitude: projection.coordinate.latitude,
                longitude: projection.coordinate.longitude
            )
            let distanceToRoute = current.distance(from: projectedLocation)
            if distanceToRoute < bestDistance {
                bestDistance = distanceToRoute
                let segmentLength = CLLocation(latitude: a.latitude, longitude: a.longitude)
                    .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
                progressDistance = cumulative[index] + (segmentLength * projection.t)
            }
        }

        return max(0, total - progressDistance)
    }

    private func projectedPoint(
        from point: CLLocationCoordinate2D,
        onSegmentFrom a: CLLocationCoordinate2D,
        to b: CLLocationCoordinate2D
    ) -> (coordinate: CLLocationCoordinate2D, t: Double) {
        let abLat = b.latitude - a.latitude
        let abLon = b.longitude - a.longitude
        let apLat = point.latitude - a.latitude
        let apLon = point.longitude - a.longitude
        let denominator = (abLat * abLat) + (abLon * abLon)

        if denominator <= .ulpOfOne {
            return (a, 0)
        }

        let rawT = ((apLat * abLat) + (apLon * abLon)) / denominator
        let t = max(0, min(1, rawT))
        return (
            CLLocationCoordinate2D(
                latitude: a.latitude + (abLat * t),
                longitude: a.longitude + (abLon * t)
            ),
            t
        )
    }

    private func refreshTollQuotes(for routes: [MKRoute], force: Bool = false) {
        for route in routes {
            refreshTollQuote(for: route, force: force)
        }
    }

    private func refreshTollQuote(for route: MKRoute, force: Bool = false) {
        let cacheKey = routeCacheKey(for: route)

        if !force, externalTollQuotes[cacheKey] != nil {
            return
        }
        if !force, tollQuoteTasks[cacheKey] != nil {
            return
        }

        let originCoordinate = route.polyline.coordinates.first
            ?? currentLocation?.coordinate
            ?? debugCoordinate
        let destinationCoordinate = activeRouteTarget()?.placemark.coordinate
            ?? route.polyline.lastCoordinate
        guard let originCoordinate, let destinationCoordinate else { return }

        let request = TollQuoteRequest(
            origin: originCoordinate,
            destination: destinationCoordinate,
            waypoints: waypoints.map { $0.placemark.coordinate },
            routeGeometry: route.polyline.coordinates,
            vehicleProfile: vehicleProfile
        )

        let task = Task { [weak self] in
            guard let self else { return }
            defer {
                Task { @MainActor in
                    self.tollQuoteTasks[cacheKey] = nil
                    self.tollLoadingRouteKeys.remove(cacheKey)
                }
            }

            do {
                if let quote = try await tollQuoteProvider.quote(for: request) {
                    await MainActor.run {
                        self.externalTollQuotes[cacheKey] = quote
                    }
                }
            } catch {
                return
            }
        }
        tollLoadingRouteKeys.insert(cacheKey)
        tollQuoteTasks[cacheKey] = task
    }

    private func pruneExternalTollQuotes(to routes: [MKRoute]) {
        let validKeys = Set(routes.map(routeCacheKey(for:)))
        externalTollQuotes = externalTollQuotes.filter { validKeys.contains($0.key) }
        tollLoadingRouteKeys = tollLoadingRouteKeys.filter { validKeys.contains($0) }
        tollQuoteTasks = tollQuoteTasks.filter { key, task in
            let keep = validKeys.contains(key)
            if !keep {
                task.cancel()
            }
            return keep
        }
    }

    private func clearExternalTollQuotes() {
        tollQuoteTasks.values.forEach { $0.cancel() }
        tollQuoteTasks.removeAll()
        externalTollQuotes.removeAll()
        tollLoadingRouteKeys.removeAll()
    }

    private static func makeDefaultTollQuoteProvider() -> any TollQuoteProvider {
        let apiKey = (Bundle.main.object(forInfoDictionaryKey: "HERE_API_KEY") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let environmentKey = ProcessInfo.processInfo.environment["HERE_API_KEY"]?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let configuredKeys: [String] = [apiKey, environmentKey].compactMap { $0 }
        let resolvedKey = configuredKeys.first(where: { !$0.isEmpty })
        return HereTollQuoteProvider(apiKey: resolvedKey)
    }

    private func externalTollQuote(for route: MKRoute) -> TollQuote? {
        externalTollQuotes[routeCacheKey(for: route)]
    }

    private func routeTollState(for route: MKRoute) -> RouteTollState {
        let key = routeCacheKey(for: route)
        return RouteTollState(
            quote: externalTollQuotes[key],
            isLoading: tollLoadingRouteKeys.contains(key)
        )
    }

    private func tollDisplayText(for quote: TollQuote) -> String {
        if let amount = quote.amount, let currencyCode = quote.currencyCode {
            return "料金目安 \(Self.formatCurrency(amount, currencyCode: currencyCode))"
        }
        if quote.hasTollRoad {
            return "有料道路を含みます"
        }
        return "料金なし"
    }

    private func routeCacheKey(for route: MKRoute) -> String {
        let signature = routeSignature(for: route)
        let distance = Int(signature.distance.rounded())
        let duration = Int(signature.expectedTravelTime.rounded())
        let samples = signature.samples.map {
            "\(String(format: "%.5f", $0.latitude)),\(String(format: "%.5f", $0.longitude))"
        }.joined(separator: "|")
        return "\(distance)|\(duration)|\(samples)"
    }

    private func refreshExpresswayProgressEntries(for route: MKRoute) {
        expresswayProgressEntries = buildExpresswayProgressEntries(for: route)
    }

    private func buildExpresswayProgressEntries(for route: MKRoute) -> [ExpresswayProgressEntry] {
        guard Self.expresswayDistance(in: route) > 0 else { return [] }
        let points = route.polyline.coordinates
        let cumulative = Self.buildCumulativeDistances(points: points)
        guard points.count > 1, cumulative.count == points.count else { return [] }

        let activeCoordinate = (isDebugDriving ? debugCoordinate : currentLocation?.coordinate)
        let progressDistance: CLLocationDistance
        if let activeCoordinate {
            progressDistance = projectedDistanceAlongPolyline(
                for: activeCoordinate,
                points: points,
                cumulative: cumulative,
                startSegmentIndex: 0
            ).distance
        } else {
            progressDistance = 0
        }

        typealias Candidate = (
            record: ExpresswayFacilityRecord,
            distanceAlongRoute: CLLocationDistance,
            distanceFromCurrent: CLLocationDistance,
            source: ExpresswayProgressSource
        )

        var candidates: [Candidate] = []
        for record in ExpresswayFacilitySeedDatabase.facilities {
            if let candidate = progressCandidate(
                for: record,
                routePoints: points,
                cumulative: cumulative,
                progressDistance: progressDistance,
                source: .bundled
            ) {
                candidates.append(candidate)
            }
        }

        for record in derivedExpresswayFacilities(from: route) {
            if let candidate = progressCandidate(
                for: record,
                routePoints: points,
                cumulative: cumulative,
                progressDistance: progressDistance,
                source: .derived
            ) {
                candidates.append(candidate)
            }
        }

        let sorted = candidates.sorted {
            if abs($0.distanceAlongRoute - $1.distanceAlongRoute) > 25 {
                return $0.distanceAlongRoute < $1.distanceAlongRoute
            }
            if $0.record.type.priorityWeight != $1.record.type.priorityWeight {
                return $0.record.type.priorityWeight < $1.record.type.priorityWeight
            }
            return $0.record.name < $1.record.name
        }

        var deduped: [Candidate] = []
        var seenKeys: [String: CLLocationDistance] = [:]
        for candidate in sorted {
            let key = Self.normalizedFacilityLookupKey(candidate.record.name)
            if let existingDistance = seenKeys[key], abs(existingDistance - candidate.distanceAlongRoute) < 450 {
                continue
            }
            seenKeys[key] = candidate.distanceAlongRoute
            deduped.append(candidate)
            if deduped.count >= 5 {
                break
            }
        }

        return deduped.map { candidate in
            ExpresswayProgressEntry(
                id: "\(candidate.record.id)|\(Int(candidate.distanceAlongRoute.rounded()))",
                name: candidate.record.name,
                type: candidate.record.type,
                roadName: candidate.record.roadName,
                distanceFromCurrent: candidate.distanceFromCurrent,
                services: candidate.record.services,
                source: candidate.source
            )
        }
    }

    private func progressCandidate(
        for record: ExpresswayFacilityRecord,
        routePoints: [CLLocationCoordinate2D],
        cumulative: [CLLocationDistance],
        progressDistance: CLLocationDistance,
        source: ExpresswayProgressSource
    ) -> (record: ExpresswayFacilityRecord, distanceAlongRoute: CLLocationDistance, distanceFromCurrent: CLLocationDistance, source: ExpresswayProgressSource)? {
        let projection = projectedDistanceAlongPolyline(
            for: record.coordinate,
            points: routePoints,
            cumulative: cumulative,
            startSegmentIndex: 0
        )
        guard let projectedCoordinate = Self.coordinate(
            at: projection.distance,
            points: routePoints,
            cumulative: cumulative
        ) else {
            return nil
        }

        let distanceToRoute = CLLocation(latitude: record.coordinate.latitude, longitude: record.coordinate.longitude)
            .distance(from: CLLocation(latitude: projectedCoordinate.latitude, longitude: projectedCoordinate.longitude))

        let tolerance: CLLocationDistance
        switch record.type {
        case .jct:
            tolerance = 1_600
        case .ic:
            tolerance = 1_250
        case .pa, .sa:
            tolerance = 1_450
        }

        guard distanceToRoute <= tolerance else { return nil }

        let distanceFromCurrent = projection.distance - progressDistance
        guard distanceFromCurrent >= -180 else { return nil }

        return (
            record: record,
            distanceAlongRoute: projection.distance,
            distanceFromCurrent: max(0, distanceFromCurrent),
            source: source
        )
    }

    private func derivedExpresswayFacilities(from route: MKRoute) -> [ExpresswayFacilityRecord] {
        var records: [ExpresswayFacilityRecord] = []
        var seen: Set<String> = []

        for (index, step) in route.steps.enumerated() {
            let instruction = step.instructions.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !instruction.isEmpty else { continue }
            guard let coordinate = step.polyline.lastCoordinate else { continue }

            for token in Self.extractPassageTokens(from: instruction) {
                guard let type = Self.detectFacilityType(in: token) else { continue }
                let normalizedName = Self.normalizedFacilityName(token, fallbackType: type)
                let key = Self.normalizedFacilityLookupKey(normalizedName)
                guard seen.insert(key).inserted else { continue }

                let roadName = Self.firstRegexMatch(
                    pattern: #"[^\s、,。]*(?:自動車道|高速道路|街道|通り|道|線)"#,
                    in: instruction
                ) ?? route.name

                records.append(
                    ExpresswayFacilityRecord(
                        id: "derived-\(index)-\(key)",
                        name: normalizedName,
                        type: type,
                        coordinate: coordinate,
                        roadName: roadName.trimmingCharacters(in: .whitespacesAndNewlines),
                        direction: nil,
                        services: [],
                        aliases: []
                    )
                )
            }
        }

        return records
    }

    private func routeSignature(for route: MKRoute) -> RouteSignature {
        let points = route.polyline.coordinates
        let samples: [CLLocationCoordinate2D] = [0.2, 0.5, 0.8].compactMap { fraction in
            sampledCoordinate(at: fraction, from: points)
        }
        return RouteSignature(
            expectedTravelTime: route.expectedTravelTime,
            distance: route.distance,
            samples: samples
        )
    }

    private func sampledCoordinate(at fraction: Double, from points: [CLLocationCoordinate2D]) -> CLLocationCoordinate2D? {
        guard !points.isEmpty else { return nil }
        if points.count == 1 { return points[0] }
        let clamped = min(max(fraction, 0), 1)
        let index = Int((Double(points.count - 1) * clamped).rounded())
        return points[min(max(index, 0), points.count - 1)]
    }

    private func bestMatchingRouteIndex(for signature: RouteSignature, in routes: [MKRoute]) -> Int? {
        guard !routes.isEmpty else { return nil }
        var bestIndex: Int?
        var bestScore = Double.greatestFiniteMagnitude

        for (index, route) in routes.enumerated() {
            let candidate = routeSignature(for: route)
            let score = routeSignatureScore(candidate, signature)

            if score < bestScore {
                bestScore = score
                bestIndex = index
            }
        }

        return bestIndex
    }

    private func routeSignatureScore(_ lhs: RouteSignature, _ rhs: RouteSignature) -> Double {
        let distanceRatio = abs(lhs.distance - rhs.distance) / max(rhs.distance, 1)
        let timeRatio = abs(lhs.expectedTravelTime - rhs.expectedTravelTime) / max(rhs.expectedTravelTime, 1)

        let comparedCount = min(lhs.samples.count, rhs.samples.count)
        var shapeDistance: CLLocationDistance = 0
        if comparedCount > 0 {
            for sampleIndex in 0..<comparedCount {
                let a = lhs.samples[sampleIndex]
                let b = rhs.samples[sampleIndex]
                shapeDistance += CLLocation(latitude: a.latitude, longitude: a.longitude)
                    .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
            }
            shapeDistance /= Double(comparedCount)
        }

        let shapeScore = shapeDistance / 1000.0
        return (distanceRatio * 3.2) + (timeRatio * 2.2) + shapeScore
    }

    private func routeDivergenceDistance(from currentRoute: MKRoute, to candidateRoute: MKRoute) -> CLLocationDistance? {
        let currentPoints = currentRoute.polyline.coordinates
        let candidatePoints = candidateRoute.polyline.coordinates
        guard currentPoints.count > 1, candidatePoints.count > 1 else { return nil }

        let currentCumulative = Self.buildCumulativeDistances(points: currentPoints)
        let candidateCumulative = Self.buildCumulativeDistances(points: candidatePoints)
        guard let currentTotal = currentCumulative.last, let candidateTotal = candidateCumulative.last else {
            return nil
        }

        let compareLimit = min(currentTotal, candidateTotal)
        if compareLimit <= 0 { return nil }

        let step: CLLocationDistance = 300
        var stableDiffCount = 0
        var distance: CLLocationDistance = 0
        while distance <= compareLimit {
            guard let currentCoord = Self.coordinate(at: distance, points: currentPoints, cumulative: currentCumulative),
                  let candidateCoord = Self.coordinate(at: distance, points: candidatePoints, cumulative: candidateCumulative) else {
                break
            }

            let gap = CLLocation(latitude: currentCoord.latitude, longitude: currentCoord.longitude)
                .distance(from: CLLocation(latitude: candidateCoord.latitude, longitude: candidateCoord.longitude))

            if gap >= 120 {
                stableDiffCount += 1
            } else {
                stableDiffCount = 0
            }
            if stableDiffCount >= 2 {
                return max(0, distance - step)
            }

            distance += step
        }
        return nil
    }

    private func updateCamera(for location: CLLocation, nextTurnDistance: CLLocationDistance?) {
        guard trackingMode != .free else { return }
        let now = Date()
        if now.timeIntervalSince(lastCameraUpdateAt) < 0.06 {
            return
        }
        lastCameraUpdateAt = now
        let shouldForceCenter = forceCenterOnNextCameraUpdate
        if shouldForceCenter {
            forceCenterOnNextCameraUpdate = false
        }

        let speedMetersPerSecond = isDebugDriving
            ? max(0, debugSpeedKmh / 3.6)
            : max(0, location.speed)

        let speedBasedMeters = min(max(1100 + (speedMetersPerSecond * 48), 1100), 3000)

        let targetMeters: CLLocationDistance
        if isGuidanceActive, let nextTurnDistance {
            let ratio = min(max(nextTurnDistance / 520, 0), 1)
            let turnBasedMeters = 520 + (ratio * 980)
            targetMeters = (turnBasedMeters * 0.65) + (speedBasedMeters * 0.35)
        } else {
            targetMeters = speedBasedMeters
        }

        let targetCenter: CLLocationCoordinate2D
        if shouldForceCenter {
            targetCenter = location.coordinate
        } else if isGuidanceActive,
           stepIndex < steps.count,
           let target = steps[stepIndex].polyline.lastCoordinate,
           let nextTurnDistance,
           nextTurnDistance <= cameraTurnFocusMaxDistance {
            let clampedDistance = min(max(nextTurnDistance, cameraTurnFocusMinDistance), cameraTurnFocusMaxDistance)
            let range = max(cameraTurnFocusMaxDistance - cameraTurnFocusMinDistance, 1)
            let ratio = (cameraTurnFocusMaxDistance - clampedDistance) / range
            let lookAhead = 0.06 + (ratio * 0.28)
            targetCenter = CLLocationCoordinate2D(
                latitude: location.coordinate.latitude + ((target.latitude - location.coordinate.latitude) * lookAhead),
                longitude: location.coordinate.longitude + ((target.longitude - location.coordinate.longitude) * lookAhead)
            )
        } else {
            targetCenter = location.coordinate
        }

        let center: CLLocationCoordinate2D
        if shouldForceCenter {
            center = targetCenter
        } else {
            center = smoothedCoordinate(previous: smoothedCameraCenter, target: targetCenter, alpha: 0.28)
        }
        smoothedCameraCenter = center
        let meters: CLLocationDistance
        if shouldForceCenter {
            meters = max(targetMeters, 800)
        } else {
            meters = smoothedValue(previous: smoothedCameraDistance, target: targetMeters, alpha: 0.22)
        }
        smoothedCameraDistance = meters
        let targetHeading = Self.normalizedHeading(lastHeadingDegrees)
        let heading: CLLocationDirection
        if shouldForceCenter {
            heading = targetHeading
        } else {
            heading = smoothedAngle(previous: smoothedCameraHeading, target: targetHeading, alpha: 0.22)
        }
        smoothedCameraHeading = heading

        if trackingMode == .followHeading {
            cameraPosition = .camera(
                MapCamera(
                    centerCoordinate: center,
                    distance: max(meters, 450),
                    heading: heading,
                    pitch: isGuidanceActive ? 50 : 40
                )
            )
        } else {
            cameraPosition = .region(
                MKCoordinateRegion(
                    center: center,
                    latitudinalMeters: meters,
                    longitudinalMeters: meters
                )
            )
        }
    }

    private func speak(_ text: String, force: Bool = false) {
        guard isVoiceGuidanceEnabled, isGuidanceActive else { return }
        let normalized = text
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return }
        let canonical = Self.canonicalSpeechKey(for: normalized)

        if !force {
            if lastSpokenText == normalized, Date().timeIntervalSince(lastSpokenAt) < 8 {
                return
            }
            if lastSpokenCanonicalText == canonical, Date().timeIntervalSince(lastSpokenCanonicalAt) < 6 {
                return
            }
        }
        configureAudioSessionIfNeeded()
        if speaker.isSpeaking {
            pendingSpeechText = normalized
            pendingSpeechForce = force
            if force {
                speaker.stopSpeaking(at: .immediate)
            }
            return
        }
        pendingSpeechText = nil
        pendingSpeechForce = false
        let speechText = Self.makeSpeechFriendlyText(normalized)
        let utterance = AVSpeechUtterance(string: speechText)
        let isUrgentPrompt = force || normalized.contains("まもなく") || normalized.contains("この先")
        utterance.voice = preferredSpeechVoice()
        utterance.rate = isUrgentPrompt ? 0.5 : 0.47
        utterance.pitchMultiplier = 1.0
        utterance.preUtteranceDelay = 0.01
        utterance.postUtteranceDelay = isUrgentPrompt ? 0.03 : 0.07
        utterance.volume = 1.0
        speaker.speak(utterance)
        lastSpokenText = normalized
        lastSpokenAt = Date()
        lastSpokenCanonicalText = canonical
        lastSpokenCanonicalAt = Date()
    }

    private func stopVoicePlayback() {
        speaker.stopSpeaking(at: .immediate)
        pendingSpeechText = nil
        pendingSpeechForce = false
    }

    private func setTransientStatus(_ message: String?) {
        transientStatusMessage = message?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func preferredSpeechVoice() -> AVSpeechSynthesisVoice? {
        if let preferredSpeechVoiceIdentifier,
           let cached = AVSpeechSynthesisVoice(identifier: preferredSpeechVoiceIdentifier) {
            return cached
        }

        let candidates = AVSpeechSynthesisVoice.speechVoices().filter {
            $0.language == "ja-JP" || $0.language.hasPrefix("ja")
        }
        if candidates.isEmpty {
            let fallback = AVSpeechSynthesisVoice(language: "ja-JP")
            preferredSpeechVoiceIdentifier = fallback?.identifier
            return fallback
        }

        func score(_ voice: AVSpeechSynthesisVoice) -> Int {
            let lowerIdentifier = voice.identifier.lowercased()
            let lowerName = voice.name.lowercased()
            var result = 0
            if voice.language == "ja-JP" {
                result += 100
            } else if voice.language.hasPrefix("ja") {
                result += 70
            }
            if lowerIdentifier.contains("premium") || lowerName.contains("premium") {
                result += 40
            }
            if lowerIdentifier.contains("enhanced") || lowerName.contains("enhanced") {
                result += 30
            }
            if lowerName.contains("kyoko") {
                result += 10
            }
            return result
        }

        let selected = candidates.max(by: { score($0) < score($1) }) ?? AVSpeechSynthesisVoice(language: "ja-JP")
        preferredSpeechVoiceIdentifier = selected?.identifier
        return selected
    }

    private func configureAudioSessionIfNeeded() {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        do {
            if !didConfigureAudioSession {
                try session.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers])
                didConfigureAudioSession = true
            }
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            didConfigureAudioSession = false
        }
        #endif
    }

    private func speakStepIfNeeded(step: Int, stage: SpeechStage, text: String, force: Bool = false) {
        let token = StepSpeechToken(step: step, stage: stage)
        guard !spokenStepTokens.contains(token) else { return }
        spokenStepTokens.insert(token)
        speak(text, force: force)
    }

    private func flushPendingSpeechIfNeeded() {
        guard let pendingSpeechText else { return }
        let force = pendingSpeechForce
        self.pendingSpeechText = nil
        self.pendingSpeechForce = false
        speak(pendingSpeechText, force: force)
    }

    private func speechInstruction(from instruction: String) -> String {
        let text = Self.normalizedInstructionText(instruction)
        let lower = text.lowercased()
        if text.isEmpty {
            return "このまま直進します"
        }

        if text.contains("Uターン") || lower.contains("u-turn") {
            return "Uターンします"
        }
        if text.contains("斜め右") || lower.contains("slight right") {
            return "斜め右へ進みます"
        }
        if text.contains("斜め左") || lower.contains("slight left") {
            return "斜め左へ進みます"
        }
        if text.contains("右折") || lower.contains("turn right") {
            return "右に曲がります"
        }
        if text.contains("左折") || lower.contains("turn left") {
            return "左に曲がります"
        }
        if text.contains("ロータリー") || lower.contains("roundabout") {
            return "ロータリーに進入します"
        }
        if text.contains("合流") || lower.contains("merge") {
            return "本線へ合流します"
        }
        if text.contains("ランプ") || lower.contains("ramp") {
            return "ランプへ進みます"
        }
        if text.contains("出口") || lower.contains("exit") {
            return "出口へ進みます"
        }
        if text.contains("道なり") || lower.contains("follow the route") {
            return "このまま道なりに進みます"
        }
        if text.contains("直進") || lower.contains("continue") || lower.contains("head") {
            return "このまま直進します"
        }
        return text
    }

    private static func normalizedInstructionText(_ instruction: String) -> String {
        let text = instruction.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return "このまま直進" }
        let lower = text.lowercased()

        if text.contains("次の案内に従って進みます")
            || text.contains("案内に従って進みます")
            || text.contains("次の指示に従って進みます")
            || lower.contains("follow the route")
            || lower.contains("continue to follow")
            || lower.contains("continue on the current road")
            || (lower.contains("continue on") && lower.contains("road")) {
            return "このまま道なりです"
        }

        if text.contains("目的地は前方")
            || lower.contains("destination is ahead")
            || lower.contains("destination ahead") {
            return "この先、目的地です"
        }

        return text
    }

    private static func navigationGoalText(from instruction: String) -> String {
        let text = instruction.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            return "目標: このまま直進"
        }

        if text.contains("信号") {
            return "目標: 次の信号"
        }
        if text.contains("交差点") {
            return "目標: 次の交差点"
        }
        if text.contains("出口") || text.lowercased().contains("exit") {
            return "目標: 次の出口"
        }
        if text.contains("IC") || text.contains("インター") {
            return "目標: 次のインター"
        }

        let patterns = [
            #"(?:国道|県道|府道|都道|市道)\s*[0-9０-９]+号(?:線)?"#,
            #"[^\s、,。]*(?:自動車道|高速道路|街道|通り|道|線)"#
        ]

        for pattern in patterns {
            if let match = firstRegexMatch(pattern: pattern, in: text) {
                return "目標: \(match)"
            }
        }

        return "目標: 次の案内地点"
    }

    private static func formatDuration(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite else { return "計算中" }
        let totalSeconds = max(0, Int(seconds.rounded()))
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60

        if hours > 0 {
            return "\(hours)hr \(minutes)m"
        }
        if minutes > 0 {
            return "\(minutes)m"
        }
        return "1m"
    }

    private static func roundedMinuteText(from seconds: TimeInterval) -> String {
        let minutes = max(1, Int((seconds / 60).rounded()))
        return "\(minutes)分"
    }

    private static func preciseDurationText(from seconds: TimeInterval) -> String {
        let totalSeconds = max(1, Int(seconds.rounded()))
        let minutes = totalSeconds / 60
        let remainSeconds = totalSeconds % 60
        if minutes == 0 {
            return "\(remainSeconds)秒"
        }
        if remainSeconds == 0 {
            return "\(minutes)分"
        }
        return "\(minutes)分\(remainSeconds)秒"
    }

    private static func formatDistance(_ meters: CLLocationDistance) -> String {
        if meters < 1000 {
            return "\(Int(meters.rounded()))m"
        }
        return String(format: "%.1fkm", meters / 1000.0)
    }

    private static func roundedAnnouncementDistanceMeters(_ meters: CLLocationDistance) -> Int {
        let clamped = max(0, meters)
        if clamped >= 200 {
            return Int((clamped / 50).rounded() * 50)
        }
        if clamped >= 80 {
            return Int((clamped / 10).rounded() * 10)
        }
        if clamped >= 30 {
            return Int((clamped / 5).rounded() * 5)
        }
        return Int(clamped.rounded())
    }

    private static func canonicalSpeechKey(for text: String) -> String {
        var key = text.lowercased()
        key = key.replacingOccurrences(of: #"^\d+\s*メートル先、"#, with: "", options: .regularExpression)
        key = key.replacingOccurrences(of: #"^\s*この先、"#, with: "", options: .regularExpression)
        key = key.replacingOccurrences(of: #"\s+"#, with: "", options: .regularExpression)
        key = key.replacingOccurrences(of: "（", with: "(")
        key = key.replacingOccurrences(of: "）", with: ")")
        return key
    }

    private static func makeSpeechFriendlyText(_ text: String) -> String {
        var output = text
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !output.isEmpty else { return text }

        output = output.replacingOccurrences(of: #"\(約[^\)]*\)"#, with: "", options: .regularExpression)
        output = output.replacingOccurrences(of: #"（約[^）]*）"#, with: "", options: .regularExpression)
        output = output.replacingOccurrences(of: #"\b([0-9]+(?:\.[0-9]+)?)\s*km\b"#, with: "$1キロ", options: .regularExpression)
        output = output.replacingOccurrences(of: #"\b([0-9]+)\s*m\b"#, with: "$1メートル", options: .regularExpression)
        output = output.replacingOccurrences(
            of: #"(国道|県道|府道|都道|市道)\s*([0-9０-９]+)号"#,
            with: "$1 $2 号",
            options: .regularExpression
        )
        output = output.replacingOccurrences(of: "IC", with: "インターチェンジ")
        output = output.replacingOccurrences(of: "JCT", with: "ジャンクション")
        output = output.replacingOccurrences(of: #"\bETC\b"#, with: "イーティーシー", options: .regularExpression)
        output = output.replacingOccurrences(of: "→", with: "から")
        output = output.replacingOccurrences(of: "/", with: "、")
        output = output.replacingOccurrences(of: "この先、", with: "この先、")
        output = output.replacingOccurrences(of: "まもなく、", with: "まもなく、")
        output = output.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        output = output.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !output.isEmpty else { return text }

        if let last = output.last, !"。！？!?".contains(last) {
            output.append("。")
        }
        return output
    }

    private static func roadName(from placemark: CLPlacemark) -> String? {
        let thoroughfare = placemark.thoroughfare?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let subThoroughfare = placemark.subThoroughfare?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !thoroughfare.isEmpty {
            if !subThoroughfare.isEmpty {
                return "\(thoroughfare) \(subThoroughfare)"
            }
            return thoroughfare
        }

        if let name = placemark.name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            return name
        }

        let locality = placemark.locality?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let subLocality = placemark.subLocality?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !locality.isEmpty || !subLocality.isEmpty {
            return [locality, subLocality]
                .filter { !$0.isEmpty }
                .joined(separator: " ")
        }
        return nil
    }

    private static func firstRegexMatch(pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return nil
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              let swiftRange = Range(match.range, in: text) else {
            return nil
        }
        return String(text[swiftRange])
    }

    private static func detectFacilityType(in text: String) -> ExpresswayFacilityType? {
        let lower = text.lowercased()
        if text.contains("JCT") || text.contains("ジャンクション") || lower.contains("junction") {
            return .jct
        }
        if text.contains("IC") || text.contains("インター") || lower.contains("interchange") {
            return .ic
        }
        if text.contains("SA") || text.contains("サービスエリア") || lower.contains("service area") {
            return .sa
        }
        if text.contains("PA") || text.contains("パーキングエリア") || lower.contains("parking area") {
            return .pa
        }
        return nil
    }

    private static func normalizedFacilityName(_ text: String, fallbackType: ExpresswayFacilityType) -> String {
        var output = text
            .replacingOccurrences(of: "インターチェンジ", with: "IC")
            .replacingOccurrences(of: "インター", with: "IC")
            .replacingOccurrences(of: "ジャンクション", with: "JCT")
            .replacingOccurrences(of: "サービスエリア", with: "SA")
            .replacingOccurrences(of: "パーキングエリア", with: "PA")
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !output.uppercased().contains(fallbackType.rawValue) {
            output += fallbackType.rawValue
        }
        return output
    }

    private static func normalizedFacilityLookupKey(_ text: String) -> String {
        text
            .lowercased()
            .replacingOccurrences(of: #"\s+"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: "インターチェンジ", with: "ic")
            .replacingOccurrences(of: "インター", with: "ic")
            .replacingOccurrences(of: "ジャンクション", with: "jct")
            .replacingOccurrences(of: "サービスエリア", with: "sa")
            .replacingOccurrences(of: "パーキングエリア", with: "pa")
    }

    private static func normalizedHeading(_ heading: CLLocationDirection) -> CLLocationDirection {
        var normalized = heading.truncatingRemainder(dividingBy: 360)
        if normalized < 0 {
            normalized += 360
        }
        return normalized
    }

    private func smoothedValue(previous: CLLocationDistance?, target: CLLocationDistance, alpha: Double) -> CLLocationDistance {
        guard let previous else { return target }
        return (previous * (1 - alpha)) + (target * alpha)
    }

    private func smoothedCoordinate(
        previous: CLLocationCoordinate2D?,
        target: CLLocationCoordinate2D,
        alpha: Double
    ) -> CLLocationCoordinate2D {
        guard let previous else { return target }
        return CLLocationCoordinate2D(
            latitude: previous.latitude + ((target.latitude - previous.latitude) * alpha),
            longitude: previous.longitude + ((target.longitude - previous.longitude) * alpha)
        )
    }

    private func smoothedAngle(previous: CLLocationDirection?, target: CLLocationDirection, alpha: Double) -> CLLocationDirection {
        guard let previous else { return target }
        var delta = target - previous
        if delta > 180 {
            delta -= 360
        } else if delta < -180 {
            delta += 360
        }
        return Self.normalizedHeading(previous + (delta * alpha))
    }

    private func setTrackingMode(_ mode: CameraTrackingMode) {
        trackingMode = mode
        isAutoFollowEnabled = (mode != .free)
        isHeadingTrackingEnabled = (mode == .followHeading)
        lastCameraUpdateAt = Date.distantPast
        if mode == .free {
            smoothedCameraCenter = nil
            smoothedCameraDistance = nil
            smoothedCameraHeading = nil
        }
    }

    private static func searchCandidateKey(for item: MKMapItem) -> String {
        let coordinate = item.placemark.coordinate
        return "\(item.name ?? "")|\(String(format: "%.5f", coordinate.latitude))|\(String(format: "%.5f", coordinate.longitude))"
    }

    private func handleDeferredRouteCalculationIfNeeded() {
        guard shouldCalculateRouteWhenLocationBecomesAvailable else { return }
        guard destination != nil, currentLocation != nil, inFlightRouteRequestID == nil else { return }
        shouldCalculateRouteWhenLocationBecomesAvailable = false
        calculateRoute(reason: .destinationChanged, force: true)
    }

    private func saveArrivalRating(_ rating: Int, for item: MKMapItem?) {
        guard let item else { return }
        var stored = storedArrivalRatings()
        stored[arrivalRatingLookupKey(for: item)] = rating
        UserDefaults.standard.set(stored, forKey: arrivalRatingStoreKey)
    }

    private func savedArrivalRating(for item: MKMapItem?) -> Int {
        guard let item else { return 0 }
        return storedArrivalRatings()[arrivalRatingLookupKey(for: item)] ?? 0
    }

    private func storedArrivalRatings() -> [String: Int] {
        let raw = UserDefaults.standard.dictionary(forKey: arrivalRatingStoreKey) ?? [:]
        var ratings: [String: Int] = [:]
        for (key, value) in raw {
            if let intValue = value as? Int {
                ratings[key] = intValue
            } else if let number = value as? NSNumber {
                ratings[key] = number.intValue
            }
        }
        return ratings
    }

    private func arrivalRatingLookupKey(for item: MKMapItem) -> String {
        let coordinate = item.placemark.coordinate
        let name = item.name?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        return "\(name)|\(String(format: "%.5f", coordinate.latitude))|\(String(format: "%.5f", coordinate.longitude))"
    }

    private static func samePlace(_ lhs: MKMapItem, _ rhs: MKMapItem?) -> Bool {
        guard let rhs else { return false }
        let a = lhs.placemark.coordinate
        let b = rhs.placemark.coordinate
        let distance = CLLocation(latitude: a.latitude, longitude: a.longitude)
            .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
        if distance <= 12 {
            return true
        }
        let leftName = lhs.name?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        let rightName = rhs.name?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        return !leftName.isEmpty && leftName == rightName && distance <= 80
    }

    private static func uniqueMapItems(_ items: [MKMapItem]) -> [MKMapItem] {
        var seen: Set<String> = []
        var unique: [MKMapItem] = []
        for item in items {
            let key = searchCandidateKey(for: item)
            if seen.insert(key).inserted {
                unique.append(item)
            }
        }
        return unique
    }

    private static func pointRect(for coordinate: CLLocationCoordinate2D) -> MKMapRect {
        let point = MKMapPoint(coordinate)
        return MKMapRect(x: point.x, y: point.y, width: 0, height: 0)
    }

    private static func expandedMapRect(_ rect: MKMapRect, scale: Double) -> MKMapRect {
        let width = rect.size.width * scale
        let height = rect.size.height * scale
        let x = rect.origin.x - ((width - rect.size.width) / 2)
        let y = rect.origin.y - ((height - rect.size.height) / 2)
        return MKMapRect(x: x, y: y, width: max(width, 500), height: max(height, 500))
    }

    private static func hasExplicitNoTollNotice(_ route: MKRoute) -> Bool {
        route.advisoryNotices.contains { notice in
            let lower = notice.lowercased()
            let compact = lower.replacingOccurrences(of: " ", with: "")
            return notice.contains("無料")
                || notice.contains("料金なし")
                || notice.contains("有料道路なし")
                || notice.contains("有料道路を含みません")
                || notice.contains("料金はかかりません")
                || compact.contains("notoll")
                || compact.contains("notolls")
                || compact.contains("withouttoll")
                || compact.contains("tollfree")
                || compact.contains("freeoftoll")
                || compact.contains("avoidtoll")
                || compact.contains("avoidtolls")
        }
    }

    private static func containsTollNotice(_ route: MKRoute) -> Bool {
        route.advisoryNotices.contains { notice in
            let lower = notice.lowercased()
            return notice.contains("有料")
                || (notice.contains("料金") && !notice.contains("料金なし"))
                || lower.contains("toll road")
                || lower.contains("tolls")
                || lower.contains("tolled")
                || lower.contains("has toll")
                || lower.contains("includes toll")
        }
    }

    private static func routeMayRequireToll(_ route: MKRoute) -> Bool {
        if hasExplicitNoTollNotice(route) {
            return false
        }
        if containsTollNotice(route) {
            return true
        }

        // MapKit が料金通知を返さないケースを補完する。
        let expresswayMeters = expresswayDistance(in: route)
        if expresswayMeters <= 0 {
            return false
        }
        let ratio = expresswayMeters / max(route.distance, 1)
        return ratio >= 0.08
    }

    private static func containsCongestionNotice(_ route: MKRoute) -> Bool {
        let texts = route.advisoryNotices + route.steps.map(\.instructions)
        return texts.contains { text in
            let lower = text.lowercased()
            return text.contains("渋滞")
                || text.contains("混雑")
                || text.contains("遅延")
                || text.contains("事故")
                || text.contains("工事")
                || text.contains("通行止め")
                || lower.contains("traffic")
                || lower.contains("congestion")
                || lower.contains("delay")
                || lower.contains("slow")
                || lower.contains("incident")
                || lower.contains("road closed")
                || lower.contains("closure")
        }
    }

    private static func expresswayDistance(in route: MKRoute) -> CLLocationDistance {
        if containsExpresswayKeyword(route.name) {
            return route.distance
        }
        var total: CLLocationDistance = 0
        for step in route.steps {
            if containsExpresswayKeyword(step.instructions) {
                total += step.distance
            }
        }
        return total
    }

    private static func containsExpresswayKeyword(_ text: String) -> Bool {
        let lower = text.lowercased()
        return text.contains("高速")
            || text.contains("自動車道")
            || text.contains("有料道路")
            || lower.contains("expressway")
            || lower.contains("highway")
            || lower.contains("motorway")
            || lower.contains("freeway")
            || lower.contains("interstate")
            || lower.contains("toll road")
    }

    private static func routePassagePoints(in route: MKRoute, maxCount: Int) -> [String] {
        guard maxCount > 0 else { return [] }
        var result: [String] = []
        var seen: Set<String> = []

        func append(_ token: String) {
            let cleaned = normalizePassageToken(token)
            guard !cleaned.isEmpty else { return }
            let key = cleaned.lowercased().replacingOccurrences(of: " ", with: "")
            guard seen.insert(key).inserted else { return }
            result.append(cleaned)
        }

        for token in extractPassageTokens(from: route.name) {
            append(token)
            if result.count >= maxCount { return result }
        }

        for step in route.steps {
            for token in extractPassageTokens(from: step.instructions) {
                append(token)
                if result.count >= maxCount { return result }
            }
        }

        if result.isEmpty {
            for step in route.steps {
                let text = step.instructions.trimmingCharacters(in: .whitespacesAndNewlines)
                if text.isEmpty { continue }
                append(text)
                if !result.isEmpty { break }
            }
        }

        return result
    }

    private static func extractPassageTokens(from text: String) -> [String] {
        let source = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !source.isEmpty else { return [] }

        let patterns: [String] = [
            #"(?:国道|県道|府道|都道|市道)\s*[0-9０-９]+号(?:線)?"#,
            #"[^\s、,。]{2,}(?:自動車道|高速道路|街道|通り)"#,
            #"[^\s、,。]{1,}(?:IC|JCT|インター|インターチェンジ|ジャンクション|出口)"#,
            #"[^\s、,。]{2,}(?:交差点|信号)"#
        ]

        var tokens: [String] = []
        for pattern in patterns {
            tokens.append(contentsOf: regexMatches(pattern: pattern, in: source))
        }

        if tokens.isEmpty {
            let englishPattern = #"[A-Za-z0-9\-\s]{2,}(?:Expressway|Highway|Freeway|Motorway|Interchange|Junction|Exit|Road|Street|Avenue)\b"#
            tokens.append(contentsOf: regexMatches(pattern: englishPattern, in: source))
        }

        if tokens.isEmpty && containsExpresswayKeyword(source) {
            tokens.append(source)
        }

        return tokens
    }

    private static func normalizePassageToken(_ token: String) -> String {
        var text = token
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        text = text.trimmingCharacters(in: CharacterSet(charactersIn: "。、,，（）()「」『』[]"))
        return text
    }

    private static func tollAmountText(in notices: [String]) -> String? {
        let text = notices.joined(separator: " ")
        let amounts = parsedTollAmounts(in: text)
        guard !amounts.isEmpty else { return nil }

        for currency in [TollCurrency.jpy, .usd, .eur, .gbp] {
            let sorted = amounts
                .filter { $0.currency == currency }
                .map(\.value)
                .sorted()
            guard let minValue = sorted.first, let maxValue = sorted.last else { continue }
            let minText = formattedTollAmount(minValue, currency: currency)
            if abs(maxValue - minValue) < 0.01 {
                return minText
            }
            let maxText = formattedTollAmount(maxValue, currency: currency)
            return "\(minText)〜\(maxText)"
        }

        return nil
    }

    private static func parsedTollAmounts(in text: String) -> [TollAmountValue] {
        let definitions: [(currency: TollCurrency, pattern: String)] = [
            (.jpy, #"[¥￥]?\s*([0-9]{1,3}(?:,[0-9]{3})*(?:\.[0-9]+)?)\s*円"#),
            (.usd, #"\$\s*([0-9]{1,3}(?:,[0-9]{3})*(?:\.[0-9]+)?)"#),
            (.eur, #"€\s*([0-9]{1,3}(?:,[0-9]{3})*(?:\.[0-9]+)?)"#),
            (.gbp, #"£\s*([0-9]{1,3}(?:,[0-9]{3})*(?:\.[0-9]+)?)"#)
        ]

        var results: [TollAmountValue] = []
        for definition in definitions {
            let captures = regexCaptureMatches(pattern: definition.pattern, captureGroup: 1, in: text)
            for capture in captures {
                let normalized = capture.replacingOccurrences(of: ",", with: "")
                guard let value = Double(normalized) else { continue }
                results.append(TollAmountValue(currency: definition.currency, value: value))
            }
        }
        return results
    }

    private static func displayPaymentMethodName(_ method: String) -> String {
        switch method.lowercased() {
        case "etc", "electronic toll collection":
            return "ETC"
        case "etc2.0", "etc20":
            return "ETC2.0"
        case "cash":
            return "現金"
        case "card", "creditcard", "credit card":
            return "カード"
        default:
            return method.uppercased()
        }
    }

    private static func formattedTollAmount(_ value: Double, currency: TollCurrency) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal

        switch currency {
        case .jpy:
            formatter.maximumFractionDigits = 0
            let amount = formatter.string(from: NSNumber(value: value.rounded())) ?? String(Int(value.rounded()))
            return "￥\(amount)"
        case .usd:
            formatter.maximumFractionDigits = value.rounded() == value ? 0 : 2
            let amount = formatter.string(from: NSNumber(value: value)) ?? "\(value)"
            return "$\(amount)"
        case .eur:
            formatter.maximumFractionDigits = value.rounded() == value ? 0 : 2
            let amount = formatter.string(from: NSNumber(value: value)) ?? "\(value)"
            return "€\(amount)"
        case .gbp:
            formatter.maximumFractionDigits = value.rounded() == value ? 0 : 2
            let amount = formatter.string(from: NSNumber(value: value)) ?? "\(value)"
            return "£\(amount)"
        }
    }

    private static func formatCurrency(_ amount: Decimal, currencyCode: String) -> String {
        let uppercased = currencyCode.uppercased()
        let decimalNumber = NSDecimalNumber(decimal: amount)
        switch uppercased {
        case "JPY":
            return formattedTollAmount(decimalNumber.doubleValue, currency: .jpy)
        case "USD":
            return formattedTollAmount(decimalNumber.doubleValue, currency: .usd)
        case "EUR":
            return formattedTollAmount(decimalNumber.doubleValue, currency: .eur)
        case "GBP":
            return formattedTollAmount(decimalNumber.doubleValue, currency: .gbp)
        default:
            let formatter = NumberFormatter()
            formatter.numberStyle = .currency
            formatter.currencyCode = uppercased
            if let formatted = formatter.string(from: decimalNumber) {
                return formatted
            }
            return "\(uppercased) \(decimalNumber.stringValue)"
        }
    }

    private static func regexMatches(pattern: String, in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return []
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, range: range).compactMap { result in
            guard let swiftRange = Range(result.range, in: text) else {
                return nil
            }
            return String(text[swiftRange])
        }
    }

    private static func regexCaptureMatches(pattern: String, captureGroup: Int, in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return []
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, range: range).compactMap { result in
            guard result.numberOfRanges > captureGroup else { return nil }
            let captureRange = result.range(at: captureGroup)
            guard let swiftRange = Range(captureRange, in: text) else { return nil }
            return String(text[swiftRange])
        }
    }

    func toggleDebugDrive() {
        if isDebugDriving {
            stopDebugDrive()
        } else {
            startDebugDrive()
        }
    }

    private func startGuidance() {
        guard destination != nil else {
            setTransientStatus("先に目的地を選択してください")
            return
        }
        guard currentRoute != nil else {
            setTransientStatus("ルート計算完了を待ってから案内開始してください")
            return
        }
        isGuidanceActive = true
        clearTransientStatus()
        #if os(iOS)
        if locationManager.authorizationStatus == .authorizedWhenInUse, !didRequestAlwaysAuthorization {
            didRequestAlwaysAuthorization = true
            locationManager.requestAlwaysAuthorization()
        }
        if #available(iOS 11.0, *) {
            locationManager.showsBackgroundLocationIndicator = true
        }
        #endif
        hasArrived = false
        arrivalRating = 0
        resetTraveledPath(seedFromCurrentLocation: true)
        stepIndex = bestStepIndex(for: steps, from: currentLocation)
        spokenStepTokens = []
        didSpeakArrival = false
        didSpeakNearArrival = false
        lastSpokenCanonicalText = ""
        lastSpokenCanonicalAt = Date.distantPast
        fasterRouteSuggestion = nil
        lastPeriodicRefreshRequestAt = Date()
        lastPeriodicRefreshLocation = currentLocation
        if let currentLocation {
            updateEtaFromCurrentPosition(currentLocation)
        }

        if let currentStep = steps.indices.contains(stepIndex) ? steps[stepIndex] : nil {
            let instruction = Self.normalizedInstructionText(currentStep.instructions)
            nextInstruction = instruction
            updateUpcomingGuidanceTexts()
            speak("案内を開始します。\(speechInstruction(from: instruction))")
        } else {
            nextInstruction = "案内を開始しました"
            upcomingInstructionText = "次の次の案内はありません"
            navigationGoalText = "目標: 目的地へ進みます"
            speak("案内を開始します")
        }
    }

    private func stopGuidance() {
        isGuidanceActive = false
        #if os(iOS)
        if #available(iOS 11.0, *) {
            locationManager.showsBackgroundLocationIndicator = false
        }
        #endif
        stopVoicePlayback()
        spokenStepTokens = []
        stepIndex = 0
        smoothedRemainingSeconds = nil
        fasterRouteSuggestion = nil
        hasArrived = false
        arrivalRating = 0
        didSpeakNearArrival = false
        didSpeakArrival = false
        lastPeriodicRefreshRequestAt = Date.distantPast
        lastPeriodicRefreshLocation = nil
        upcomingInstructionText = "次の次の案内はありません"
        navigationGoalText = "目標: ルート確認"
        if destination != nil, currentRoute != nil {
            setTransientStatus("案内を停止しました。再開するには「案内開始」を押してください")
            nextInstruction = "ルート確認OKなら「案内開始」を押してください"
        } else {
            setTransientStatus(nil)
            nextInstruction = "目的地を検索してください"
        }
    }

    private func startDebugDrive() {
        guard let route = currentRoute else {
            setTransientStatus("先にルートを作成してください")
            return
        }

        let points = route.polyline.coordinates
        guard points.count > 1 else {
            setTransientStatus("デバッグ走行を開始できません")
            return
        }

        debugRoutePoints = points
        debugCumulativeDistances = Self.buildCumulativeDistances(points: points)
        debugTraveledDistance = 0
        debugDriveLastTickAt = Date()
        isDebugDriving = true
        setTrackingMode(.followHeading)
        lastManualBrowsingAt = Date.distantPast
        locationManager.stopUpdatingLocation()
        moveDebugLocation(toDistance: 0)

        debugDriveTimer?.invalidate()
        let timer = Timer(timeInterval: debugDriveUpdateInterval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.advanceDebugDrive()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        debugDriveTimer = timer
    }

    private func stopDebugDrive() {
        isDebugDriving = false
        debugCoordinate = nil
        previousDebugCoordinateForHeading = nil
        debugDriveLastTickAt = Date.distantPast
        debugDriveTimer?.invalidate()
        debugDriveTimer = nil
        let status = locationManager.authorizationStatus
        if hasUsableLocationAuthorization(status) {
            locationManager.startUpdatingLocation()
        }
    }

    private func advanceDebugDrive() {
        guard isDebugDriving else { return }
        guard let totalDistance = debugCumulativeDistances.last else {
            stopDebugDrive()
            return
        }

        let now = Date()
        let elapsed: TimeInterval
        if debugDriveLastTickAt == Date.distantPast {
            elapsed = debugDriveUpdateInterval
        } else {
            let rawElapsed = now.timeIntervalSince(debugDriveLastTickAt)
            elapsed = min(max(rawElapsed, debugDriveMinTickInterval), debugDriveMaxTickInterval)
        }
        debugDriveLastTickAt = now

        let metersPerSecond = effectiveDebugSpeedMetersPerSecond(
            forProgressDistance: debugTraveledDistance,
            totalDistance: totalDistance
        )
        debugTraveledDistance += metersPerSecond * elapsed

        if debugTraveledDistance >= totalDistance {
            moveDebugLocation(toDistance: totalDistance)
            if !isGuidanceActive {
                setTransientStatus("デバッグ走行: 到着しました")
            }
            stopDebugDrive()
            return
        }

        moveDebugLocation(toDistance: debugTraveledDistance)
    }

    private func moveDebugLocation(toDistance distance: CLLocationDistance) {
        guard let coordinate = Self.coordinate(
            at: distance,
            points: debugRoutePoints,
            cumulative: debugCumulativeDistances
        ) else {
            return
        }

        let totalDistance = max(debugCumulativeDistances.last ?? distance, 1)
        let speedMetersPerSecond = effectiveDebugSpeedMetersPerSecond(
            forProgressDistance: distance,
            totalDistance: totalDistance
        )
        let lookAheadMeters = min(max(10, speedMetersPerSecond * 1.8), 55)
        let heading: CLLocationDirection
        if let routeHeading = debugHeading(atDistance: distance, lookAheadDistance: lookAheadMeters) {
            heading = routeHeading
        } else if let previous = previousDebugCoordinateForHeading {
            heading = Self.bearing(from: previous, to: coordinate)
        } else {
            heading = lastHeadingDegrees
        }
        if heading >= 0 {
            lastHeadingDegrees = heading
        }

        let location = CLLocation(
            coordinate: coordinate,
            altitude: 0,
            horizontalAccuracy: 4,
            verticalAccuracy: 8,
            course: heading,
            speed: speedMetersPerSecond,
            timestamp: Date()
        )
        previousDebugCoordinateForHeading = coordinate
        currentLocation = location
        lastLocationUpdateAt = Date()
        debugCoordinate = coordinate
        appendTraveledCoordinate(coordinate)
        updateLiveDrivingStatus(with: location)
        restoreDebugAutoFollowIfNeeded()
        requestPeriodicRefreshFromLocationUpdate(location)
        detectOffRoute(from: location)
        let nextTurnDistance = updateGuidance(with: location)
        updateEtaFromCurrentPosition(location)
        updateCamera(for: location, nextTurnDistance: nextTurnDistance)
    }

    private func restoreDebugAutoFollowIfNeeded() {
        guard isDebugDriving, isGuidanceActive else { return }
        guard trackingMode == .free else { return }
        let elapsed = Date().timeIntervalSince(lastManualBrowsingAt)
        guard elapsed >= debugAutoFollowResumeDelay else { return }
        setTrackingMode(.followHeading)
    }

    private func effectiveDebugSpeedMetersPerSecond(
        forProgressDistance progressDistance: CLLocationDistance,
        totalDistance: CLLocationDistance
    ) -> CLLocationSpeed {
        let baseSpeed = max(0.3, debugSpeedKmh / 3.6)
        guard isGuidanceActive else { return baseSpeed }

        var factor = 1.0
        if stepIndex < stepEndDistancesAlongRoute.count {
            let nextTurnDistance = max(0, stepEndDistancesAlongRoute[stepIndex] - progressDistance)
            if nextTurnDistance < debugTurnApproachDistance {
                let ratio = min(max(nextTurnDistance / debugTurnApproachDistance, 0), 1)
                factor = min(factor, 0.45 + (ratio * 0.55))
            }
        }

        let remainDistance = max(0, totalDistance - progressDistance)
        if remainDistance < debugArrivalApproachDistance {
            let ratio = min(max(remainDistance / debugArrivalApproachDistance, 0), 1)
            factor = min(factor, 0.35 + (ratio * 0.65))
        }

        let minSpeed = min(baseSpeed, 0.8)
        return max(minSpeed, baseSpeed * factor)
    }

    private func debugHeading(
        atDistance distance: CLLocationDistance,
        lookAheadDistance: CLLocationDistance
    ) -> CLLocationDirection? {
        guard debugRoutePoints.count > 1 else { return nil }
        guard debugCumulativeDistances.count == debugRoutePoints.count else { return nil }
        guard let totalDistance = debugCumulativeDistances.last else { return nil }

        let backward = max(0, distance - min(6, lookAheadDistance * 0.45))
        let forward = min(totalDistance, distance + lookAheadDistance)
        guard let start = Self.coordinate(at: backward, points: debugRoutePoints, cumulative: debugCumulativeDistances),
              let end = Self.coordinate(at: forward, points: debugRoutePoints, cumulative: debugCumulativeDistances) else {
            return nil
        }

        let span = CLLocation(latitude: start.latitude, longitude: start.longitude)
            .distance(from: CLLocation(latitude: end.latitude, longitude: end.longitude))
        guard span >= 0.7 else { return nil }
        return Self.bearing(from: start, to: end)
    }

    private func buildStepEndDistancesAlongRoute(for route: MKRoute, steps: [MKRoute.Step]) -> [CLLocationDistance] {
        guard !steps.isEmpty else { return [] }
        let points = route.polyline.coordinates
        let cumulative = Self.buildCumulativeDistances(points: points)
        guard points.count > 1, cumulative.count == points.count else { return [] }
        let totalDistance = cumulative.last ?? route.distance

        var distances: [CLLocationDistance] = []
        distances.reserveCapacity(steps.count)
        var startSegmentIndex = 0
        var fallbackDistance: CLLocationDistance = 0
        for step in steps {
            if let target = step.polyline.lastCoordinate {
                let projection = projectedDistanceAlongPolyline(
                    for: target,
                    points: points,
                    cumulative: cumulative,
                    startSegmentIndex: startSegmentIndex
                )
                let clampedDistance = min(max(projection.distance, 0), totalDistance)
                fallbackDistance = max(fallbackDistance, clampedDistance)
                startSegmentIndex = max(0, min(points.count - 2, projection.segmentIndex - 2))
            } else {
                let estimated = min(totalDistance, fallbackDistance + max(step.distance, 0))
                fallbackDistance = max(fallbackDistance, estimated)
            }
            if let last = distances.last {
                distances.append(max(last, fallbackDistance))
            } else {
                distances.append(fallbackDistance)
            }
        }
        return distances
    }

    private func progressDistanceAlongRoute(
        from coordinate: CLLocationCoordinate2D,
        route: MKRoute
    ) -> CLLocationDistance? {
        let points = route.polyline.coordinates
        let cumulative = Self.buildCumulativeDistances(points: points)
        guard points.count > 1, cumulative.count == points.count else { return nil }

        let projection = projectedDistanceAlongPolyline(
            for: coordinate,
            points: points,
            cumulative: cumulative,
            startSegmentIndex: 0
        )
        let totalDistance = cumulative.last ?? projection.distance
        return min(max(projection.distance, 0), totalDistance)
    }

    private func projectedDistanceAlongPolyline(
        for coordinate: CLLocationCoordinate2D,
        points: [CLLocationCoordinate2D],
        cumulative: [CLLocationDistance],
        startSegmentIndex: Int
    ) -> (distance: CLLocationDistance, segmentIndex: Int) {
        let lastSegment = points.count - 2
        guard lastSegment >= 0, cumulative.count == points.count else {
            return (0, 0)
        }

        let clampedStart = max(0, min(startSegmentIndex, lastSegment))
        let targetLocation = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        var bestDistance = CLLocationDistance.greatestFiniteMagnitude
        var bestProgress: CLLocationDistance = 0
        var bestSegment = clampedStart

        func evaluate(_ index: Int) {
            let a = points[index]
            let b = points[index + 1]
            let projection = projectedPoint(from: coordinate, onSegmentFrom: a, to: b)
            let projectedLocation = CLLocation(
                latitude: projection.coordinate.latitude,
                longitude: projection.coordinate.longitude
            )
            let distanceToSegment = targetLocation.distance(from: projectedLocation)
            guard distanceToSegment < bestDistance else { return }
            let segmentLength = CLLocation(latitude: a.latitude, longitude: a.longitude)
                .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
            bestDistance = distanceToSegment
            bestProgress = cumulative[index] + (segmentLength * projection.t)
            bestSegment = index
        }

        for index in clampedStart...lastSegment {
            evaluate(index)
        }
        if clampedStart > 0 {
            for index in 0..<(clampedStart) {
                evaluate(index)
            }
        }
        return (bestProgress, bestSegment)
    }

    private static func buildCumulativeDistances(points: [CLLocationCoordinate2D]) -> [CLLocationDistance] {
        guard !points.isEmpty else { return [] }
        var cumulative: [CLLocationDistance] = [0]
        var total: CLLocationDistance = 0
        for index in 0..<(points.count - 1) {
            let a = CLLocation(latitude: points[index].latitude, longitude: points[index].longitude)
            let b = CLLocation(latitude: points[index + 1].latitude, longitude: points[index + 1].longitude)
            total += a.distance(from: b)
            cumulative.append(total)
        }
        return cumulative
    }

    private static func coordinate(
        at distance: CLLocationDistance,
        points: [CLLocationCoordinate2D],
        cumulative: [CLLocationDistance]
    ) -> CLLocationCoordinate2D? {
        guard points.count > 1, cumulative.count == points.count else { return nil }
        if distance <= 0 { return points[0] }
        guard let totalDistance = cumulative.last else { return nil }
        if distance >= totalDistance { return points[points.count - 1] }

        for index in 0..<(cumulative.count - 1) {
            let start = cumulative[index]
            let end = cumulative[index + 1]
            if distance >= start && distance <= end {
                let segment = max(end - start, 0.0001)
                let t = (distance - start) / segment
                let a = points[index]
                let b = points[index + 1]
                return CLLocationCoordinate2D(
                    latitude: a.latitude + (b.latitude - a.latitude) * t,
                    longitude: a.longitude + (b.longitude - a.longitude) * t
                )
            }
        }
        return points[points.count - 1]
    }

    private static func bearing(from start: CLLocationCoordinate2D, to end: CLLocationCoordinate2D) -> CLLocationDirection {
        let lat1 = start.latitude * .pi / 180
        let lon1 = start.longitude * .pi / 180
        let lat2 = end.latitude * .pi / 180
        let lon2 = end.longitude * .pi / 180
        let dLon = lon2 - lon1

        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        let radians = atan2(y, x)
        let degrees = radians * 180 / .pi
        return normalizedHeading(degrees)
    }

    private func bestStepIndex(for routeSteps: [MKRoute.Step], from location: CLLocation?) -> Int {
        guard !routeSteps.isEmpty, let location else { return 0 }

        if let route = currentRoute,
           stepEndDistancesAlongRoute.count == routeSteps.count,
           let progressDistance = progressDistanceAlongRoute(from: location.coordinate, route: route) {
            let tolerance: CLLocationDistance = 18
            for (index, endDistance) in stepEndDistancesAlongRoute.enumerated() {
                if endDistance + tolerance >= progressDistance {
                    return index
                }
            }
            return max(routeSteps.count - 1, 0)
        }

        var bestIndex = 0
        var bestDistance = CLLocationDistance.greatestFiniteMagnitude
        for (index, step) in routeSteps.enumerated() {
            guard let target = step.polyline.lastCoordinate else { continue }
            let stepLocation = CLLocation(latitude: target.latitude, longitude: target.longitude)
            let distance = location.distance(from: stepLocation)
            if distance < bestDistance {
                bestDistance = distance
                bestIndex = index
            }
        }
        return bestIndex
    }
}

extension MapNavigationEngine: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            let status = manager.authorizationStatus
            if hasUsableLocationAuthorization(status) {
                clearLocationPermissionStatusIfNeeded()
                ensureRuntimeActive(aggressive: true)
                handleDeferredRouteCalculationIfNeeded()
            } else if status == .notDetermined {
                refreshLocationAuthorizationState(requestIfNeeded: false, surfaceStatus: true)
            } else if status == .denied || status == .restricted {
                refreshLocationAuthorizationState(requestIfNeeded: false, surfaceStatus: isGuidanceActive || currentLocation == nil)
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in
            if isDebugDriving {
                return
            }
            clearLocationPermissionStatusIfNeeded()
            debugCoordinate = nil
            currentLocation = location
            lastLocationUpdateAt = Date()
            handleDeferredRouteCalculationIfNeeded()
            appendTraveledCoordinate(location.coordinate)
            updateLiveDrivingStatus(with: location)
            requestPeriodicRefreshFromLocationUpdate(location)
            detectOffRoute(from: location)
            let nextTurnDistance = updateGuidance(with: location)
            updateEtaFromCurrentPosition(location)
            updateCamera(for: location, nextTurnDistance: nextTurnDistance)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            self.handleLocationFailure(error)
        }
    }
}

extension MapNavigationEngine: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.flushPendingSpeechIfNeeded()
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.flushPendingSpeechIfNeeded()
        }
    }
}

private enum RerouteReason {
    case destinationChanged
    case periodicRefresh
    case offRoute
    case routeSelected
    case manualRefresh
}

private enum SpeechStage: Hashable {
    case near
    case turn
}

private struct StepSpeechToken: Hashable {
    let step: Int
    let stage: SpeechStage
}

private struct SearchAttempt {
    let query: String
    let useNearbyRegion: Bool
}

private struct SearchCandidateMetric {
    let distance: CLLocationDistance
    let expectedTravelTime: TimeInterval?
}

private struct RouteTollState {
    let quote: TollQuote?
    let isLoading: Bool
}

private protocol TollQuoteProvider {
    func quote(for request: TollQuoteRequest) async throws -> TollQuote?
}

private struct TollQuoteRequest {
    let origin: CLLocationCoordinate2D
    let destination: CLLocationCoordinate2D
    let waypoints: [CLLocationCoordinate2D]
    let routeGeometry: [CLLocationCoordinate2D]
    let vehicleProfile: VehicleProfile
}

private struct VehicleProfile {
    let hasETC: Bool
    let hasETC20: Bool
    let vehicleClass: VehicleClass

    static let standardPassengerCar = VehicleProfile(
        hasETC: true,
        hasETC20: false,
        vehicleClass: .passengerCar
    )
}

private enum VehicleClass: String {
    case passengerCar
}

private struct TollQuote {
    let amount: Decimal?
    let currencyCode: String?
    let paymentMethods: [String]
    let tollBooths: [TollBooth]
    let hasTollRoad: Bool
    let source: TollQuoteSource
}

private struct TollBooth {
    let name: String
    let coordinate: CLLocationCoordinate2D?
    let amount: Decimal?
    let currencyCode: String?
    let paymentMethods: [String]
}

private enum TollQuoteSource {
    case here
}

private enum TollCurrency {
    case jpy
    case usd
    case eur
    case gbp
}

private struct TollAmountValue {
    let currency: TollCurrency
    let value: Double
}

private struct RouteSignature {
    let expectedTravelTime: TimeInterval
    let distance: CLLocationDistance
    let samples: [CLLocationCoordinate2D]
}

private struct FasterRouteSuggestion {
    let routeIndex: Int
    let gainSeconds: TimeInterval
    let reason: String
    let divergenceDistance: CLLocationDistance?
}

private struct HereTollQuoteProvider: TollQuoteProvider {
    let apiKey: String?

    func quote(for request: TollQuoteRequest) async throws -> TollQuote? {
        guard let apiKey, !apiKey.isEmpty else { return nil }

        var components = URLComponents(string: "https://router.hereapi.com/v8/routes")
        var queryItems = [
            URLQueryItem(name: "transportMode", value: "car"),
            URLQueryItem(name: "routingMode", value: "fast"),
            URLQueryItem(name: "origin", value: "\(request.origin.latitude),\(request.origin.longitude)"),
            URLQueryItem(name: "destination", value: "\(request.destination.latitude),\(request.destination.longitude)"),
            URLQueryItem(name: "return", value: "summary,tolls"),
            URLQueryItem(name: "lang", value: "ja"),
            URLQueryItem(name: "apikey", value: apiKey)
        ]

        if !request.waypoints.isEmpty {
            for waypoint in request.waypoints {
                queryItems.append(
                    URLQueryItem(name: "via", value: "\(waypoint.latitude),\(waypoint.longitude)")
                )
            }
        }
        components?.queryItems = queryItems

        guard let url = components?.url else { return nil }
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            return nil
        }

        let decoded = try JSONDecoder().decode(HereRoutesResponse.self, from: data)
        guard let route = decoded.routes.first else { return nil }

        let tolls = route.sections.flatMap(\.tolls)
        guard !tolls.isEmpty else {
            return TollQuote(
                amount: nil,
                currencyCode: nil,
                paymentMethods: [],
                tollBooths: [],
                hasTollRoad: false,
                source: .here
            )
        }

        let prioritizedFares = tolls.compactMap { toll in
            preferredFare(from: toll.fares, vehicleProfile: request.vehicleProfile).map { fare in
                (toll, fare)
            }
        }

        let totalAmount = prioritizedFares.reduce(Decimal.zero) { partial, item in
            partial + item.1.price.decimalValue
        }
        let currencyCode = prioritizedFares.first?.1.price.currency
        let allPaymentMethods = Array(Set(prioritizedFares.flatMap { $0.1.paymentMethods })).sorted()
        let tollBooths = prioritizedFares.map { toll, fare in
            TollBooth(
                name: toll.name,
                coordinate: toll.position?.coordinate,
                amount: fare.price.decimalValue,
                currencyCode: fare.price.currency,
                paymentMethods: fare.paymentMethods
            )
        }

        return TollQuote(
            amount: currencyCode == nil ? nil : totalAmount,
            currencyCode: currencyCode,
            paymentMethods: allPaymentMethods,
            tollBooths: tollBooths,
            hasTollRoad: true,
            source: .here
        )
    }

    private func preferredFare(
        from fares: [HereTollFare],
        vehicleProfile: VehicleProfile
    ) -> HereTollFare? {
        guard !fares.isEmpty else { return nil }

        func score(_ fare: HereTollFare) -> Int {
            let methods = Set(fare.paymentMethods.map { $0.lowercased() })
            var result = 0
            if vehicleProfile.hasETC20 && (methods.contains("etc2.0") || methods.contains("etc20")) {
                result += 120
            }
            if vehicleProfile.hasETC && methods.contains("etc") {
                result += 100
            }
            if methods.contains("cash") {
                result += 60
            }
            if methods.contains("card") {
                result += 40
            }
            return result
        }

        return fares.max(by: { score($0) < score($1) }) ?? fares.first
    }
}

private struct HereRoutesResponse: Decodable {
    let routes: [HereRoute]
}

private struct HereRoute: Decodable {
    let sections: [HereSection]
}

private struct HereSection: Decodable {
    let tolls: [HereToll]
}

private struct HereToll: Decodable {
    let name: String
    let position: HereCoordinate?
    let fares: [HereTollFare]
}

private struct HereTollFare: Decodable {
    let paymentMethods: [String]
    let price: HereTollPrice
}

private struct HereTollPrice: Decodable {
    let currency: String
    let value: Double

    var decimalValue: Decimal {
        Decimal(string: String(value)) ?? Decimal(value)
    }
}

private struct HereCoordinate: Decodable {
    let lat: Double
    let lng: Double

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: lat, longitude: lng)
    }
}

enum NavigationPresentationMode {
    case idle
    case preview
    case guiding
    case arrived
}

private enum CameraTrackingMode {
    case free
    case followNorthUp
    case followHeading
}

private extension MKPolyline {
    var lastCoordinate: CLLocationCoordinate2D? {
        guard pointCount > 0 else { return nil }
        var coordinates = Array(repeating: kCLLocationCoordinate2DInvalid, count: pointCount)
        getCoordinates(&coordinates, range: NSRange(location: 0, length: pointCount))
        return coordinates.last
    }

    var coordinates: [CLLocationCoordinate2D] {
        guard pointCount > 0 else { return [] }
        var coordinates = Array(repeating: kCLLocationCoordinate2DInvalid, count: pointCount)
        getCoordinates(&coordinates, range: NSRange(location: 0, length: pointCount))
        return coordinates
    }
}
