/*
仕様:
- 役割: `Science Club One2` 原本の `EnhancedOpenWorldGameView` を macOS 向けに移植したオープンワールド画面。
- 主な型: `EnhancedOpenWorldGameView`, `GameEnhancedGameScene`, `GameGraphicsSettings`.
- 編集ポイント: 原本の Open World 表現やグラフィック設定を戻すときに触る。
*/

import SwiftUI
import SceneKit
import simd
import Combine

#if os(macOS)
import AppKit
private typealias OpenWorldPlatformColor = NSColor
private typealias OpenWorldPlatformViewRepresentable = NSViewRepresentable
private typealias OpenWorldSceneScalar = CGFloat
#else
import UIKit
private typealias OpenWorldPlatformColor = UIColor
private typealias OpenWorldPlatformViewRepresentable = UIViewRepresentable
private typealias OpenWorldSceneScalar = Float
#endif

enum GameGraphicsQuality: String, CaseIterable {
    case low = "低"
    case medium = "中"
    case high = "高"
    case ultra = "最高"
}

final class GameGraphicsSettings: ObservableObject {
    @Published var quality: GameGraphicsQuality = .high
    @Published var shadows: Bool = true
    @Published var antiAliasing: Bool = true
    @Published var particleEffects: Bool = true
    @Published var fog: Bool = true
    @Published var bloom: Bool = true
    @Published var renderDistance: Int = 3
    @Published var fpsLimit: Int = 60

    func gameApplyToScene(_ sceneView: SCNView) {
        sceneView.antialiasingMode = antiAliasing ? .multisampling4X : .none
        sceneView.preferredFramesPerSecond = fpsLimit

        switch quality {
        case .low:
            sceneView.antialiasingMode = .none
            sceneView.rendersContinuously = false
        case .medium:
            sceneView.antialiasingMode = .multisampling2X
        case .high, .ultra:
            sceneView.antialiasingMode = .multisampling4X
        }
    }
}

final class GameEnhancedGameScene: ObservableObject {
    let gameScene: SCNScene
    let gamePlayerNode: SCNNode
    let gameCameraNode: SCNNode
    var gameSettings: GameGraphicsSettings

    private let gameMoveSpeed: Float = 0.3
    private let gameTurnSpeed: OpenWorldSceneScalar = .pi / 30
    private let gameChunkSize: Int = 20
    private var gameViewDistance: Int = 3

    private var gameLoadedChunks: [ChunkCoordinate: SCNNode] = [:]
    private var gamePlayerChunk: ChunkCoordinate = ChunkCoordinate(x: 0, z: 0)
    private var gameSunNode: SCNNode!

    @Published var gameCollectedItems: Int = 0
    @Published var gameDiscoveredLocations: Set<ChunkCoordinate> = []

    init(settings: GameGraphicsSettings) {
        self.gameSettings = settings
        self.gameViewDistance = settings.renderDistance
        self.gameScene = SCNScene()
        self.gamePlayerNode = SCNNode()
        self.gameCameraNode = SCNNode()

        gameSetupSkybox()

        gamePlayerNode.position = SCNVector3(x: 0, y: 2, z: 5)
        gameScene.rootNode.addChildNode(gamePlayerNode)

        gameCameraNode.camera = SCNCamera()
        gameCameraNode.position = SCNVector3(x: 0, y: 1.6, z: 0)

        if let camera = gameCameraNode.camera {
            camera.wantsHDR = true
            camera.wantsExposureAdaptation = true
            camera.bloomIntensity = gameSettings.bloom ? 0.5 : 0
            camera.bloomThreshold = 0.8
            camera.vignettingIntensity = 0.3
            camera.vignettingPower = 0.5
            camera.colorFringeIntensity = 0.5
            camera.colorFringeStrength = 0.3
            camera.zFar = Double(gameViewDistance * gameChunkSize * 2)
        }

        gamePlayerNode.addChildNode(gameCameraNode)
        gameSetupLighting()

        if gameSettings.fog {
            gameSetupFog()
        }

        gameUpdateChunks()
    }

    private func gameSetupSkybox() {
        let skyColor = OpenWorldPlatformColor(red: 0.5, green: 0.7, blue: 1.0, alpha: 1.0)
        let horizonColor = OpenWorldPlatformColor(red: 0.8, green: 0.9, blue: 1.0, alpha: 1.0)
        gameScene.background.contents = [skyColor, horizonColor, skyColor, skyColor, skyColor, skyColor]
    }

    private func gameSetupLighting() {
        let ambientLight = SCNNode()
        ambientLight.light = SCNLight()
        ambientLight.light?.type = .ambient
        ambientLight.light?.color = OpenWorldPlatformColor(white: 0.3, alpha: 1.0)
        ambientLight.light?.intensity = 300
        gameScene.rootNode.addChildNode(ambientLight)

        gameSunNode = SCNNode()
        gameSunNode.light = SCNLight()
        gameSunNode.light?.type = .directional
        gameSunNode.light?.color = OpenWorldPlatformColor(red: 1.0, green: 0.95, blue: 0.8, alpha: 1.0)
        gameSunNode.light?.intensity = 2000
        gameSunNode.light?.castsShadow = gameSettings.shadows
        gameSunNode.eulerAngles = SCNVector3(x: -OpenWorldSceneScalar.pi / 4, y: OpenWorldSceneScalar.pi / 4, z: 0)

        if gameSettings.shadows, let light = gameSunNode.light {
            light.shadowMode = .deferred
            light.shadowRadius = 3.0

            switch gameSettings.quality {
            case .low:
                light.shadowMapSize = CGSize(width: 512, height: 512)
                light.shadowSampleCount = 4
            case .medium:
                light.shadowMapSize = CGSize(width: 1024, height: 1024)
                light.shadowSampleCount = 8
            case .high:
                light.shadowMapSize = CGSize(width: 2048, height: 2048)
                light.shadowSampleCount = 16
            case .ultra:
                light.shadowMapSize = CGSize(width: 4096, height: 4096)
                light.shadowSampleCount = 32
            }
        }

        gameScene.rootNode.addChildNode(gameSunNode)
    }

    private func gameSetupFog() {
        gameScene.fogStartDistance = CGFloat(gameViewDistance * gameChunkSize) * 0.6
        gameScene.fogEndDistance = CGFloat(gameViewDistance * gameChunkSize) * 1.2
        gameScene.fogColor = OpenWorldPlatformColor(white: 0.8, alpha: 1.0)
        gameScene.fogDensityExponent = 1.5
    }

    func gameUpdateSettings(_ newSettings: GameGraphicsSettings) {
        gameSettings = newSettings
        gameViewDistance = newSettings.renderDistance

        gameSunNode.light?.castsShadow = newSettings.shadows
        gameCameraNode.camera?.bloomIntensity = newSettings.bloom ? 0.5 : 0

        if newSettings.fog {
            gameSetupFog()
        } else {
            gameScene.fogStartDistance = 0
            gameScene.fogEndDistance = 0
        }

        if newSettings.shadows, let light = gameSunNode.light {
            switch newSettings.quality {
            case .low:
                light.shadowMapSize = CGSize(width: 512, height: 512)
                light.shadowSampleCount = 4
            case .medium:
                light.shadowMapSize = CGSize(width: 1024, height: 1024)
                light.shadowSampleCount = 8
            case .high:
                light.shadowMapSize = CGSize(width: 2048, height: 2048)
                light.shadowSampleCount = 16
            case .ultra:
                light.shadowMapSize = CGSize(width: 4096, height: 4096)
                light.shadowSampleCount = 32
            }
        }

        gameUpdateChunks()
    }

    func gameMoveForward() {
        let direction = gamePlayerNode.simdWorldFront
        gamePlayerNode.simdPosition += direction * gameMoveSpeed
        gameUpdateChunks()
        gameCheckForCollectibles()
    }

    func gameMoveBackward() {
        let direction = gamePlayerNode.simdWorldFront
        gamePlayerNode.simdPosition -= direction * gameMoveSpeed
        gameUpdateChunks()
    }

    func gameMoveLeft() {
        let direction = gamePlayerNode.simdWorldFront
        let leftDirection = simd_float3(-direction.z, 0, direction.x)
        gamePlayerNode.simdPosition += simd_normalize(leftDirection) * gameMoveSpeed
        gameUpdateChunks()
    }

    func gameMoveRight() {
        let direction = gamePlayerNode.simdWorldFront
        let rightDirection = simd_float3(direction.z, 0, -direction.x)
        gamePlayerNode.simdPosition += simd_normalize(rightDirection) * gameMoveSpeed
        gameUpdateChunks()
    }

    func gameTurnLeft() {
        gamePlayerNode.eulerAngles.y += gameTurnSpeed
    }

    func gameTurnRight() {
        gamePlayerNode.eulerAngles.y -= gameTurnSpeed
    }

    func gameJump() {
        let jumpHeight: CGFloat = 1.5
        let jumpDuration: TimeInterval = 0.4
        let jumpUp = SCNAction.moveBy(x: 0, y: jumpHeight, z: 0, duration: jumpDuration / 2)
        let jumpDown = SCNAction.moveBy(x: 0, y: -jumpHeight, z: 0, duration: jumpDuration / 2)
        gamePlayerNode.runAction(.sequence([jumpUp, jumpDown]))
    }

    private func gameUpdateChunks() {
        let currentChunk = gameGetChunkCoordinate(from: gamePlayerNode.position)

        if currentChunk != gamePlayerChunk {
            gamePlayerChunk = currentChunk
            gameDiscoveredLocations.insert(currentChunk)
        }

        for dx in -gameViewDistance...gameViewDistance {
            for dz in -gameViewDistance...gameViewDistance {
                let chunkCoord = ChunkCoordinate(x: currentChunk.x + dx, z: currentChunk.z + dz)
                if gameLoadedChunks[chunkCoord] == nil {
                    gameGenerateChunk(at: chunkCoord)
                }
            }
        }

        let chunksToRemove = gameLoadedChunks.keys.filter { chunk in
            abs(chunk.x - currentChunk.x) > gameViewDistance ||
            abs(chunk.z - currentChunk.z) > gameViewDistance
        }

        for chunk in chunksToRemove {
            gameLoadedChunks[chunk]?.removeFromParentNode()
            gameLoadedChunks.removeValue(forKey: chunk)
        }
    }

    private func gameGenerateChunk(at coord: ChunkCoordinate) {
        let chunkNode = SCNNode()
        let seed = coord.x * 73856093 ^ coord.z * 19349663

        for x in 0..<gameChunkSize {
            for z in 0..<gameChunkSize {
                let worldX = coord.x * gameChunkSize + x
                let worldZ = coord.z * gameChunkSize + z

                let height = gameGenerateHeight(x: worldX, z: worldZ, seed: seed)
                let biome = gameGetBiome(x: worldX, z: worldZ, seed: seed)

                for y in 0...height {
                    let block = gameCreateEnhancedBlock(
                        at: SCNVector3(Float(worldX), Float(y), Float(worldZ)),
                        biome: biome,
                        isTop: y == height
                    )
                    chunkNode.addChildNode(block)
                }

                if gameSettings.particleEffects && gamePseudoRandom(seed: seed + worldX + worldZ) < 0.05 {
                    chunkNode.addChildNode(
                        gameCreateEnhancedCollectible(at: SCNVector3(Float(worldX), Float(height + 1), Float(worldZ)))
                    )
                }

                if gamePseudoRandom(seed: seed + worldX * 3 + worldZ * 5) < 0.1 {
                    chunkNode.addChildNode(
                        gameCreatePlant(at: SCNVector3(Float(worldX), Float(height), Float(worldZ)), biome: biome)
                    )
                }

                if gamePseudoRandom(seed: seed + worldX * 2 + worldZ * 3) < 0.01 {
                    chunkNode.addChildNode(
                        gameCreateEnhancedTower(at: SCNVector3(Float(worldX), Float(height), Float(worldZ)))
                    )
                }
            }
        }

        gameLoadedChunks[coord] = chunkNode
        gameScene.rootNode.addChildNode(chunkNode)
    }

    private func gameCreateEnhancedBlock(at position: SCNVector3, biome: Biome, isTop: Bool) -> SCNNode {
        let box = SCNBox(width: 1, height: 1, length: 1, chamferRadius: 0.02)
        let material = SCNMaterial()

        switch biome {
        case .grassland:
            material.diffuse.contents = isTop ? OpenWorldPlatformColor.systemGreen : OpenWorldPlatformColor.brown
            if isTop {
                material.roughness.contents = 0.8
                material.metalness.contents = 0.0
            }
        case .desert:
            material.diffuse.contents = OpenWorldPlatformColor(red: 0.93, green: 0.79, blue: 0.48, alpha: 1.0)
            material.roughness.contents = 0.9
        case .snow:
            material.diffuse.contents = OpenWorldPlatformColor.white
            material.roughness.contents = 0.1
            material.metalness.contents = 0.3
        }

        material.lightingModel = .physicallyBased
        box.materials = [material]

        let node = SCNNode(geometry: box)
        node.position = position
        node.castsShadow = gameSettings.shadows
        return node
    }

    private func gameCreateEnhancedCollectible(at position: SCNVector3) -> SCNNode {
        let sphere = SCNSphere(radius: 0.3)
        let material = SCNMaterial()
        material.diffuse.contents = OpenWorldPlatformColor.systemOrange
        material.emission.contents = OpenWorldPlatformColor.orange
        material.lightingModel = .physicallyBased
        material.metalness.contents = 0.8
        material.roughness.contents = 0.2
        sphere.materials = [material]

        let node = SCNNode(geometry: sphere)
        node.position = position
        node.name = "collectible"
        node.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 2)))

        let float = SCNAction.moveBy(x: 0, y: 0.3, z: 0, duration: 1)
        node.runAction(.repeatForever(.sequence([float, float.reversed()])))

        if gameSettings.particleEffects {
            let particles = SCNParticleSystem()
            particles.particleColor = OpenWorldPlatformColor.orange
            particles.particleColorVariation = SCNVector4(0.2, 0.2, 0, 0)
            particles.particleSize = 0.05
            particles.birthRate = 50
            particles.particleLifeSpan = 1.0
            particles.emitterShape = sphere
            particles.particleVelocity = 0.5
            particles.spreadingAngle = 180
            particles.particleAngularVelocity = 100
            node.addParticleSystem(particles)
        }

        return node
    }

    private func gameCreatePlant(at position: SCNVector3, biome: Biome) -> SCNNode {
        let plantNode = SCNNode()
        let stem = SCNCylinder(radius: 0.05, height: 0.5)
        let material = SCNMaterial()

        switch biome {
        case .grassland:
            material.diffuse.contents = OpenWorldPlatformColor.systemGreen
        case .desert:
            material.diffuse.contents = OpenWorldPlatformColor(red: 0.4, green: 0.6, blue: 0.3, alpha: 1.0)
        case .snow:
            material.diffuse.contents = OpenWorldPlatformColor(white: 0.9, alpha: 1.0)
        }

        stem.materials = [material]
        let stemNode = SCNNode(geometry: stem)
        stemNode.position = SCNVector3(position.x, position.y + 0.75, position.z)
        plantNode.addChildNode(stemNode)
        return plantNode
    }

    private func gameCreateEnhancedTower(at position: SCNVector3) -> SCNNode {
        let towerNode = SCNNode()

        for i in 0..<7 {
            let box = SCNBox(width: 1.5, height: 1, length: 1.5, chamferRadius: 0.05)
            let material = SCNMaterial()
            material.diffuse.contents = OpenWorldPlatformColor.systemGray
            material.metalness.contents = 0.5
            material.roughness.contents = 0.7
            material.lightingModel = .physicallyBased
            box.materials = [material]

            let blockNode = SCNNode(geometry: box)
            blockNode.position = SCNVector3(position.x, position.y + OpenWorldSceneScalar(i + 1), position.z)
            blockNode.castsShadow = gameSettings.shadows
            towerNode.addChildNode(blockNode)
        }

        let marker = SCNSphere(radius: 0.5)
        let markerMaterial = SCNMaterial()
        markerMaterial.diffuse.contents = OpenWorldPlatformColor.systemRed
        markerMaterial.emission.contents = OpenWorldPlatformColor.red
        markerMaterial.lightingModel = .constant
        marker.materials = [markerMaterial]

        let markerNode = SCNNode(geometry: marker)
        markerNode.position = SCNVector3(position.x, position.y + 8, position.z)
        towerNode.addChildNode(markerNode)

        if gameSettings.particleEffects {
            let pulse = SCNAction.sequence([
                .scale(to: 1.2, duration: 0.5),
                .scale(to: 1.0, duration: 0.5)
            ])
            markerNode.runAction(.repeatForever(pulse))
        }

        return towerNode
    }

    private func gameCheckForCollectibles() {
        let playerPos = gamePlayerNode.position
        gameScene.rootNode.enumerateChildNodes { node, _ in
            guard node.name == "collectible" else { return }
            let distance = sqrt(
                pow(node.position.x - playerPos.x, 2) +
                pow(node.position.y - playerPos.y, 2) +
                pow(node.position.z - playerPos.z, 2)
            )
            if distance < 2.0 {
                node.removeFromParentNode()
                self.gameCollectedItems += 1
            }
        }
    }

    private func gameGenerateHeight(x: Int, z: Int, seed: Int) -> Int {
        let noise = gameSimplexNoise(x: Float(x) * 0.05, z: Float(z) * 0.05, seed: seed)
        return Int((noise + 1.0) * 2.5)
    }

    private func gameGetBiome(x: Int, z: Int, seed: Int) -> Biome {
        let biomeNoise = gameSimplexNoise(x: Float(x) * 0.02, z: Float(z) * 0.02, seed: seed * 2)
        if biomeNoise < -0.3 {
            return .desert
        } else if biomeNoise < 0.3 {
            return .grassland
        } else {
            return .snow
        }
    }

    private func gameSimplexNoise(x: Float, z: Float, seed: Int) -> Float {
        let s = Float(seed)
        let value = sin(x * 12.9898 + z * 78.233 + s) * 43758.5453
        return value - floor(value) - 0.5
    }

    private func gamePseudoRandom(seed: Int) -> Float {
        let hash = seed &* 1103515245 &+ 12345
        return Float((hash / 65536) % 32768) / 32768.0
    }

    private func gameGetChunkCoordinate(from position: SCNVector3) -> ChunkCoordinate {
        let chunkX = Int(floor(position.x / OpenWorldSceneScalar(gameChunkSize)))
        let chunkZ = Int(floor(position.z / OpenWorldSceneScalar(gameChunkSize)))
        return ChunkCoordinate(x: chunkX, z: chunkZ)
    }
}

struct ChunkCoordinate: Hashable {
    let x: Int
    let z: Int
}

enum Biome {
    case grassland
    case desert
    case snow
}

struct EnhancedOpenWorldGameView: View {
    @StateObject private var gameSettings: GameGraphicsSettings
    @StateObject private var gameScene: GameEnhancedGameScene
    @State private var showSettings = false

    init() {
        let settings = GameGraphicsSettings()
        let scene = GameEnhancedGameScene(settings: settings)
        _gameSettings = StateObject(wrappedValue: settings)
        _gameScene = StateObject(wrappedValue: scene)
    }

    var body: some View {
        ZStack {
            EnhancedSceneViewWrapper(scene: gameScene.gameScene, settings: gameSettings)
                .ignoresSafeArea()

            VStack {
                HStack {
                    VStack(alignment: .leading, spacing: 8) {
                        worldStat("アイテム", "\(gameScene.gameCollectedItems)")
                        worldStat("発見", "\(gameScene.gameDiscoveredLocations.count)ヶ所")
                        worldStat("描画", "\(gameSettings.fpsLimit) FPS")
                    }

                    Spacer()

                    Button {
                        showSettings.toggle()
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundColor(.white)
                            .padding(14)
                            .background(Color.black.opacity(0.72))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding()

                Spacer()

                VStack(spacing: 18) {
                    Button(action: gameScene.gameMoveForward) {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 60))
                            .foregroundColor(.white)
                    }
                    .buttonStyle(.plain)

                    HStack(spacing: 36) {
                        iconButton("arrow.left.circle.fill", color: .white, action: gameScene.gameTurnLeft)
                        iconButton("arrow.up.circle", color: .yellow, action: gameScene.gameJump)
                        iconButton("arrow.right.circle.fill", color: .white, action: gameScene.gameTurnRight)
                    }

                    HStack(spacing: 36) {
                        iconButton("arrow.left.circle", color: .white, size: 50, action: gameScene.gameMoveLeft)
                        iconButton("arrow.down.circle.fill", color: .white, action: gameScene.gameMoveBackward)
                        iconButton("arrow.right.circle", color: .white, size: 50, action: gameScene.gameMoveRight)
                    }
                }
                .padding(.bottom, 40)
            }

            if showSettings {
                GameGraphicsSettingsView(settings: gameSettings, gameScene: gameScene, isPresented: $showSettings)
            }
        }
        .navigationTitle("Open World")
    }

    private func worldStat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white.opacity(0.78))
            Text(value)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)
        }
        .padding(10)
        .background(Color.black.opacity(0.72))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func iconButton(_ systemName: String, color: Color, size: CGFloat = 60, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size))
                .foregroundColor(color)
                .shadow(radius: 10)
        }
        .buttonStyle(.plain)
    }
}

struct GameGraphicsSettingsView: View {
    @ObservedObject var settings: GameGraphicsSettings
    var gameScene: GameEnhancedGameScene
    @Binding var isPresented: Bool

    var body: some View {
        ZStack {
            Color.black.opacity(0.42)
                .ignoresSafeArea()
                .onTapGesture {
                    isPresented = false
                }

            VStack(spacing: 20) {
                HStack {
                    Text("グラフィック設定")
                        .font(.title2.bold())
                    Spacer()
                    Button {
                        isPresented = false
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("画質")
                                .font(.headline)
                            Picker("画質", selection: $settings.quality) {
                                ForEach(GameGraphicsQuality.allCases, id: \.self) { quality in
                                    Text(quality.rawValue).tag(quality)
                                }
                            }
                            .pickerStyle(.segmented)
                            .onChange(of: settings.quality) { _, _ in
                                gameScene.gameUpdateSettings(settings)
                            }
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("描画距離")
                                    .font(.headline)
                                Spacer()
                                Text("\(settings.renderDistance) チャンク")
                                    .foregroundColor(.secondary)
                            }
                            Slider(
                                value: Binding(
                                    get: { Double(settings.renderDistance) },
                                    set: { settings.renderDistance = Int($0) }
                                ),
                                in: 2...5,
                                step: 1
                            )
                            .onChange(of: settings.renderDistance) { _, _ in
                                gameScene.gameUpdateSettings(settings)
                            }
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("FPS上限")
                                    .font(.headline)
                                Spacer()
                                Text("\(settings.fpsLimit) FPS")
                                    .foregroundColor(.secondary)
                            }
                            Picker("FPS", selection: $settings.fpsLimit) {
                                Text("30 FPS").tag(30)
                                Text("60 FPS").tag(60)
                                Text("120 FPS").tag(120)
                            }
                            .pickerStyle(.segmented)
                            .onChange(of: settings.fpsLimit) { _, _ in
                                gameScene.gameUpdateSettings(settings)
                            }
                        }

                        Group {
                            Toggle("影の描画", isOn: $settings.shadows)
                            Toggle("アンチエイリアシング", isOn: $settings.antiAliasing)
                            Toggle("パーティクルエフェクト", isOn: $settings.particleEffects)
                            Toggle("フォグ（霧）", isOn: $settings.fog)
                            Toggle("ブルームエフェクト", isOn: $settings.bloom)
                        }
                        .onChange(of: settings.shadows) { _, _ in gameScene.gameUpdateSettings(settings) }
                        .onChange(of: settings.antiAliasing) { _, _ in gameScene.gameUpdateSettings(settings) }
                        .onChange(of: settings.particleEffects) { _, _ in gameScene.gameUpdateSettings(settings) }
                        .onChange(of: settings.fog) { _, _ in gameScene.gameUpdateSettings(settings) }
                        .onChange(of: settings.bloom) { _, _ in gameScene.gameUpdateSettings(settings) }
                    }
                }

                Button("閉じる") {
                    isPresented = false
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(24)
            .frame(width: 520, height: 620)
            .background(Color.appCanvasBackground)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(radius: 20)
        }
    }
}

struct EnhancedSceneViewWrapper: OpenWorldPlatformViewRepresentable {
    let scene: SCNScene
    @ObservedObject var settings: GameGraphicsSettings

#if os(macOS)
    func makeNSView(context: Context) -> SCNView {
        let sceneView = SCNView()
        sceneView.scene = scene
        sceneView.allowsCameraControl = false
        sceneView.autoenablesDefaultLighting = false
        sceneView.backgroundColor = .black
        settings.gameApplyToScene(sceneView)
        return sceneView
    }

    func updateNSView(_ nsView: SCNView, context: Context) {
        settings.gameApplyToScene(nsView)
    }
#else
    func makeUIView(context: Context) -> SCNView {
        let sceneView = SCNView()
        sceneView.scene = scene
        sceneView.allowsCameraControl = false
        sceneView.autoenablesDefaultLighting = false
        sceneView.backgroundColor = .black
        settings.gameApplyToScene(sceneView)
        return sceneView
    }

    func updateUIView(_ uiView: SCNView, context: Context) {
        settings.gameApplyToScene(uiView)
    }
#endif
}
