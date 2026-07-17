import SwiftUI
import SpriteKit
import Combine // Combineフレームワークをインポートします
#if os(macOS)
import AppKit
typealias PlatformColor = NSColor
#else
import UIKit
typealias PlatformColor = UIColor
#endif

@MainActor
struct TetrisGameView: PlatformTetrisViewRepresentable {
    let gameManager: TetrisGameManager

    #if os(macOS)
    func makeNSView(context: Context) -> SKView {
        let view = SKView()
        let scene = TetrisGameScene(gameManager: gameManager, settingsManager: SettingsManager.shared, audioManager: AudioManager.shared)
        scene.size = CGSize(width: 300, height: 600)
        scene.scaleMode = .aspectFit
        view.presentScene(scene)
        gameManager.delegate = scene
        return view
    }

    func updateNSView(_ nsView: SKView, context: Context) {
        // No update needed from SwiftUI
    }
    #else
    func makeUIView(context: Context) -> SKView {
        let view = SKView()
        // AudioManagerの共有インスタンスをシーンに渡します
        let scene = TetrisGameScene(gameManager: gameManager, settingsManager: SettingsManager.shared, audioManager: AudioManager.shared)
        scene.size = CGSize(width: 300, height: 600)
        scene.scaleMode = .aspectFit
        view.presentScene(scene)
        gameManager.delegate = scene
        return view
    }

    func updateUIView(_ uiView: SKView, context: Context) {
        // No update needed from SwiftUI
    }
    #endif

    class TetrisGameScene: SKScene, TetrisGameDelegate {
        let gameManager: TetrisGameManager
        let settingsManager: SettingsManager
        let audioManager: AudioManager // AudioManagerのインスタンスを保持します
        private let blockSize: CGFloat = 30.0
        
        private let gameContainer = SKNode()
        private var cancellables = Set<AnyCancellable>() // Combineの購読を管理するためのセット

        // イニシャライザを更新してAudioManagerを受け取るようにします
        init(gameManager: TetrisGameManager, settingsManager: SettingsManager, audioManager: AudioManager) {
            self.gameManager = gameManager
            self.settingsManager = settingsManager
            self.audioManager = audioManager
            super.init(size: CGSize(width: 300, height: 600))
            self.backgroundColor = .clear
        }

        required init?(coder aDecoder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func didMove(to view: SKView) {
            super.didMove(to: view)
            addChild(gameContainer)
            drawBoard()
            setupSoundObservers() // サウンド再生のためのオブザーバーを設定します
        }
        
        // MARK: - Sound Handling
        
        /// ゲームの状態変化を監視し、適切なサウンドを再生するためのオブザーバーを設定します。
        private func setupSoundObservers() {
            // 特殊なムーブ（ラインクリア、テトリス、Tスピン）を監視します
            gameManager.specialMovePublisher
                .sink { [weak self] text in
                    if text.contains("Tetris") {
                        self?.audioManager.playSound(.tetris)
                    } else if text.contains("T-Spin") {
                        self?.audioManager.playSound(.tspin)
                    } else {
                        self?.audioManager.playSound(.lineClear)
                    }
                }
                .store(in: &cancellables)
            
            // ゲームオーバーを監視します
            gameManager.$isGameOver
                .dropFirst() // 初期値は無視します
                .filter { $0 == true } // trueになった時のみ実行します
                .sink { [weak self] _ in
                    self?.audioManager.playSound(.gameOver)
                }
                .store(in: &cancellables)
                
            // レベルアップを監視します
            gameManager.$showLevelUpAnimation
                .dropFirst()
                .filter { $0 == true }
                .sink { [weak self] _ in
                    self?.audioManager.playSound(.levelUp)
                }
                .store(in: &cancellables)
        }

        // MARK: - TetrisGameDelegate
        func gameDidUpdate() {
            drawBoard()
        }

        func linesWereCleared(lines: [Int]) {
            // サウンドは `specialMovePublisher` でより正確に処理されるため、ここでは再生しません。
            for node in gameContainer.children {
                if let nodeName = node.name, nodeName.starts(with: "block") {
                    let components = nodeName.split(separator: "-")
                    if components.count == 3, let row = Int(components[1]), lines.contains(row) {
                        let scaleDown = SKAction.scale(to: 0, duration: 0.25)
                        let fadeOut = SKAction.fadeOut(withDuration: 0.25)
                        let group = SKAction.group([scaleDown, fadeOut])
                        let remove = SKAction.removeFromParent()
                        node.run(SKAction.sequence([group, remove]))
                    }
                }
            }

            if settingsManager.isAdvancedGraphicsEnabled {
                let particleFileName = lines.count >= 4 ? "TetrisEffect" : "LineClearEffect"
                
                if let particleEmitterTemplate = SKEmitterNode(fileNamed: particleFileName) {
                    for lineIndex in lines {
                        let emitter = particleEmitterTemplate.copy() as! SKEmitterNode
                        emitter.position = position(col: 5, row: lineIndex)
                        emitter.numParticlesToEmit = lines.count * 50
                        
                        let removeAction = SKAction.sequence([
                            SKAction.wait(forDuration: 2.0),
                            SKAction.removeFromParent()
                        ])
                        
                        addChild(emitter)
                        emitter.run(removeAction)
                    }
                }
            }
        }
        
        func pieceDidHardDrop() {
            audioManager.playSound(.drop) // ハードドロップの効果音を再生します
            
            let moveLeft = SKAction.moveBy(x: -5, y: 0, duration: 0.05)
            let moveRight = SKAction.moveBy(x: 10, y: 0, duration: 0.05)
            let moveBack = SKAction.moveBy(x: -5, y: 0, duration: 0.05)
            let sequence = SKAction.sequence([moveLeft, moveRight, moveBack])
            
            gameContainer.run(sequence)
        }

        // MARK: - Drawing
        private func drawBoard() {
            gameContainer.removeAllChildren()
            drawGrid()

            for (r, row) in gameManager.board.enumerated() {
                for (c, block) in row.enumerated() {
                    if let b = block {
                        let node = createBlockNode(color: b.color)
                        node.position = position(col: c, row: r)
                        node.name = "block-\(r)-\(c)"
                        node.zPosition = 1
                        gameContainer.addChild(node)
                    }
                }
            }

            if let piece = gameManager.currentPiece {
                if settingsManager.isAdvancedGraphicsEnabled {
                    drawShadows(for: piece)
                } else {
                    drawGhostPiece(for: piece)
                }
                
                let shape = gameManager.getRotatedShape(shape: TetroMino.shapes[piece.type]!, rotation: piece.rotation)
                let color = TetroMino.colors[piece.type]!
                
                for (r, row) in shape.enumerated() {
                    for (c, block) in row.enumerated() where block == 1 {
                        let node = createBlockNode(color: color)
                        node.position = position(col: piece.x + c, row: piece.y + r)
                        node.zPosition = 10
                        
                        if gameManager.isNewPiece {
                            node.setScale(0)
                            let scaleUp = SKAction.scale(to: 1.0, duration: 0.2)
                            scaleUp.timingMode = .easeOut
                            node.run(scaleUp)
                        }
                        
                        gameContainer.addChild(node)
                    }
                }
                gameManager.isNewPiece = false
            }
        }

        private func drawGrid() {
            let gridColor = PlatformColor.lightGray.withAlphaComponent(0.2)
            for i in 0...10 {
                let path = CGMutablePath()
                path.move(to: CGPoint(x: CGFloat(i) * blockSize, y: 0))
                path.addLine(to: CGPoint(x: CGFloat(i) * blockSize, y: size.height))
                let shapeNode = SKShapeNode(path: path)
                shapeNode.strokeColor = gridColor
                shapeNode.lineWidth = 1.0
                shapeNode.zPosition = -1
                gameContainer.addChild(shapeNode)
            }
            for i in 0...20 {
                let path = CGMutablePath()
                path.move(to: CGPoint(x: 0, y: CGFloat(i) * blockSize))
                path.addLine(to: CGPoint(x: size.width, y: CGFloat(i) * blockSize))
                let shapeNode = SKShapeNode(path: path)
                shapeNode.strokeColor = gridColor
                shapeNode.lineWidth = 1.0
                shapeNode.zPosition = -1
                gameContainer.addChild(shapeNode)
            }
        }
        
        // <<< 変更点: 影の生成ロジックをより安定した方法に修正 >>>
        private func drawShadows(for piece: TetroMino) {
            let dropY = gameManager.getHardDropPosition()
            let shape = gameManager.getRotatedShape(shape: TetroMino.shapes[piece.type]!, rotation: piece.rotation)
            
            // ぼかし効果を適用するためのエフェクトノード
            let effectNode = SKEffectNode()
            effectNode.shouldEnableEffects = true
            if let filter = CIFilter(name: "CIGaussianBlur") {
                filter.setValue(4.0, forKey: kCIInputRadiusKey) // ぼかしの強さ
                effectNode.filter = filter
            }
            
            // 影の各ブロックをエフェクトノードの子として追加
            for r in 0..<shape.count {
                for c in 0..<shape[r].count where shape[r][c] == 1 {
                    let shadowBlock = SKShapeNode(rectOf: CGSize(width: blockSize, height: blockSize), cornerRadius: 4.0)
                    shadowBlock.fillColor = .black
                    shadowBlock.strokeColor = .clear
                    shadowBlock.position = position(col: piece.x + c, row: dropY + r)
                    effectNode.addChild(shadowBlock)
                }
            }
            
            effectNode.alpha = 0.35
            effectNode.zPosition = 5
            gameContainer.addChild(effectNode)
        }
        
        private func drawGhostPiece(for piece: TetroMino) {
            let shape = gameManager.getRotatedShape(shape: TetroMino.shapes[piece.type]!, rotation: piece.rotation)
            let color = TetroMino.colors[piece.type]!
            let dropY = gameManager.getHardDropPosition()

            for (r, row) in shape.enumerated() {
                for (c, block) in row.enumerated() where block == 1 {
                    let ghostNode = createGhostBlockNode(color: color)
                    ghostNode.position = position(col: piece.x + c, row: dropY + r)
                    ghostNode.zPosition = 0
                    gameContainer.addChild(ghostNode)
                }
            }
        }

        // MARK: - Node Creation
        private func position(col: Int, row: Int) -> CGPoint {
            let x = CGFloat(col) * blockSize + blockSize / 2
            let y = size.height - (CGFloat(row) * blockSize + blockSize / 2)
            return CGPoint(x: x, y: y)
        }

        private func createBlockNode(color: PlatformColor) -> SKNode {
            return settingsManager.isAdvancedGraphicsEnabled ? createAdvancedBlockNode(color: color) : createStandardBlockNode(color: color)
        }

        private func createStandardBlockNode(color: PlatformColor) -> SKNode {
            let node = SKShapeNode(rectOf: CGSize(width: blockSize - 1.0, height: blockSize - 1.0), cornerRadius: 4.0)
            node.fillColor = color
            node.strokeColor = .black.withAlphaComponent(0.2)
            node.lineWidth = 2.0
            return node
        }

        private func createAdvancedBlockNode(color: PlatformColor) -> SKNode {
            let size = CGSize(width: blockSize - 1.0, height: blockSize - 1.0)
            let cornerRadius: CGFloat = 5.0
            let container = SKNode()

            let base = SKShapeNode(rectOf: size, cornerRadius: cornerRadius)
            base.fillColor = color.darker(by: 40) ?? color
            base.strokeColor = .black.withAlphaComponent(0.5)
            base.lineWidth = 1
            container.addChild(base)
            
            let inset: CGFloat = 2.0
            let faceSize = CGSize(width: size.width - inset, height: size.height - inset)
            let face = SKShapeNode(rectOf: faceSize, cornerRadius: cornerRadius - 1.0)
            face.fillColor = color
            face.strokeColor = .clear
            face.position = CGPoint(x: 0, y: inset / 2)
            container.addChild(face)

            let highlightSize = CGSize(width: faceSize.width, height: faceSize.height * 0.5)
            let highlight = SKShapeNode(rectOf: highlightSize, cornerRadius: cornerRadius - 2.0)

            let highlightTop = CIColor(color: PlatformColor.white.withAlphaComponent(0.6)) ?? CIColor(red: 1, green: 1, blue: 1, alpha: 0.6)
            let highlightBottom = CIColor(color: PlatformColor.white.withAlphaComponent(0.0)) ?? CIColor(red: 1, green: 1, blue: 1, alpha: 0.0)
            let gradient = SKTexture(size: highlightSize, color1: highlightTop, color2: highlightBottom)
            highlight.fillTexture = gradient
            highlight.fillColor = .white
            highlight.strokeColor = .clear
            highlight.position = CGPoint(x: 0, y: faceSize.height * 0.25)
            face.addChild(highlight)
            
            let topShine = SKShapeNode(rectOf: CGSize(width: faceSize.width, height: 1.5))
            topShine.fillColor = (color.lighter(by: 40) ?? color).withAlphaComponent(0.8)
            topShine.strokeColor = .clear
            topShine.position = CGPoint(x: 0, y: faceSize.height / 2)
            face.addChild(topShine)

            return container
        }
        
        private func createGhostBlockNode(color: PlatformColor) -> SKShapeNode {
            let node = SKShapeNode(rectOf: CGSize(width: self.blockSize - 1.0, height: self.blockSize - 1.0), cornerRadius: 4.0)
            node.fillColor = .clear
            node.strokeColor = color.withAlphaComponent(0.7)
            node.lineWidth = 2.0
            return node
        }
    }
}

#if os(macOS)
typealias PlatformTetrisViewRepresentable = NSViewRepresentable
#else
typealias PlatformTetrisViewRepresentable = UIViewRepresentable
#endif

// MARK: - Helpers
extension PlatformColor {
    func lighter(by percentage: CGFloat = 30.0) -> PlatformColor? {
        return self.adjust(by: abs(percentage))
    }

    func darker(by percentage: CGFloat = 30.0) -> PlatformColor? {
        return self.adjust(by: -1 * abs(percentage))
    }

    private func adjust(by percentage: CGFloat) -> PlatformColor? {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        #if os(macOS)
        guard let rgbColor = usingColorSpace(.deviceRGB) else { return nil }
        rgbColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        #else
        guard self.getRed(&red, green: &green, blue: &blue, alpha: &alpha) else { return nil }
        #endif

        return PlatformColor(
            red: min(red + percentage / 100, 1.0),
            green: min(green + percentage / 100, 1.0),
            blue: min(blue + percentage / 100, 1.0),
            alpha: alpha
        )
    }
}

extension SKTexture {
    convenience init(size: CGSize, color1: CIColor, color2: CIColor, direction: CGVector = CGVector(dx: 0, dy: 1)) {
        let context = CIContext()
        if let filter = CIFilter(name: "CILinearGradient") {
            filter.setValue(CIVector(x: size.width * (0.5 - direction.dx * 0.5), y: size.height * (0.5 - direction.dy * 0.5)), forKey: "inputPoint0")
            filter.setValue(CIVector(x: size.width * (0.5 + direction.dx * 0.5), y: size.height * (0.5 + direction.dy * 0.5)), forKey: "inputPoint1")
            filter.setValue(color1, forKey: "inputColor0")
            filter.setValue(color2, forKey: "inputColor1")
            
            if let outputImage = filter.outputImage, let cgImage = context.createCGImage(outputImage, from: CGRect(origin: .zero, size: size)) {
                self.init(cgImage: cgImage)
                return
            }
        }
        self.init()
    }
}
