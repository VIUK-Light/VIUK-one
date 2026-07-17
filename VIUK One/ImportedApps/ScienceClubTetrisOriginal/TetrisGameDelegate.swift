import Foundation
import Combine
import SwiftUI

@MainActor
protocol TetrisGameDelegate: AnyObject {
    func gameDidUpdate()
    func linesWereCleared(lines: [Int])
    func pieceDidHardDrop()
}

@MainActor
class TetrisGameManager: ObservableObject {
    struct GameState {
        var score: Int = 0
        var lines: Int = 0
        var level: Int = 1
        var ren: Int = -1
        var lastMoveDescription: String = ""
    }

    @Published var gameState = GameState()
    @Published var nextPiece: TetroMino?
    @Published var holdPiece: TetroMino?
    @Published var canHold = true
    @Published var isGameOver = false
    @Published var isPaused = false
    @Published var showLevelUpAnimation = false
    var isNewPiece = false
    
    let specialMovePublisher = PassthroughSubject<String, Never>()

    weak var delegate: TetrisGameDelegate?
    
    private let audioManager = AudioManager.shared

    var board: [[Block?]] = Array(repeating: Array(repeating: nil, count: 10), count: 20)
    var currentPiece: TetroMino?

    private var dropTimer: Timer?
    private var bag: [TetroMino.PieceType] = []
    private var gameRunning = true
    private var backToBackActive = false
    private var lastAction: LastAction = .none

    enum LastAction { case none, move, rotate, hardDrop, softDrop }
    enum Direction { case left, right, down }
    enum TSpinType { case none, mini, full }

    init() {
        startGame()
    }
    
    func startGame() {
        resetGameState()
        setupGame()
        startDropTimer()
        audioManager.startBackgroundMusic()
    }

    func restartGame() {
        resetGameState()
        setupGame()
        startDropTimer()
        scheduleUpdate()
    }

    func pauseGame() {
        isPaused = true
        dropTimer?.invalidate()
        audioManager.stopBackgroundMusic()
    }

    func resumeGame() {
        isPaused = false
        startDropTimer()
        audioManager.startBackgroundMusic()
    }

    func endGame() {
        gameRunning = false
        isGameOver = true
        dropTimer?.invalidate()
        audioManager.stopBackgroundMusic()
        audioManager.playSound(.gameOver)
        saveHighScore()
    }
    
    private func startDropTimer() {
        let interval = max(0.1, 1.0 - Double(gameState.level - 1) * 0.05)
        dropTimer?.invalidate()
        dropTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.movePiece(direction: .down)
            }
        }
    }

    private func resetGameState() {
        gameState = GameState()
        canHold = true
        isGameOver = false
        isPaused = false
        showLevelUpAnimation = false
        gameRunning = true
        backToBackActive = false
        lastAction = .none
        board = Array(repeating: Array(repeating: nil, count: 10), count: 20)
        currentPiece = nil
        nextPiece = nil
        holdPiece = nil
        bag.removeAll()
    }

    func movePiece(direction: Direction) {
        guard !isPaused && gameRunning && !isGameOver, var current = currentPiece else { return }

        switch direction {
        case .left: current.x -= 1
        case .right: current.x += 1
        case .down: current.y += 1
        }

        if !isColliding(piece: current) {
            self.currentPiece = current
            lastAction = (direction == .down) ? .softDrop : .move
            if direction != .down { audioManager.playSound(.move) }
            scheduleUpdate()
        } else if direction == .down {
            lockPiece()
        }
    }
    
    func rotatePiece(clockwise: Bool = true) {
        guard !isPaused && gameRunning && !isGameOver, let current = currentPiece else { return }
        
        let fromRotation = current.rotation
        let toRotation = (fromRotation + (clockwise ? 1 : 3)) % 4
        let offsets = getSRSOffsets(piece: current, fromRotation: fromRotation, toRotation: toRotation)

        var rotatedPiece = current
        rotatedPiece.rotation = toRotation

        for (_, offset) in offsets.enumerated() {
            var testPiece = rotatedPiece
            testPiece.x += offset.x
            testPiece.y -= offset.y
            
            if !isColliding(piece: testPiece) {
                self.currentPiece = testPiece
                lastAction = .rotate
                audioManager.playSound(.rotate)
                scheduleUpdate()
                return
            }
        }
    }

    func hardDrop() {
        guard !isPaused && gameRunning && !isGameOver, var current = currentPiece else { return }

        let dropY = getHardDropPosition()
        gameState.score += (dropY - current.y) * 2
        current.y = dropY
        self.currentPiece = current
        lastAction = .hardDrop
        audioManager.playSound(.drop)
        
        delegate?.pieceDidHardDrop()
        
        lockPiece()
    }
    
    func useHoldPiece() {
        guard !isPaused && gameRunning && !isGameOver, canHold, let current = currentPiece else { return }

        let heldType = holdPiece?.type
        holdPiece = TetroMino(type: current.type, rotation: 0, x: 0, y: 0)
        currentPiece = (heldType != nil) ? createNewPiece(type: heldType!) : createNewPiece()
        canHold = false
        audioManager.playSound(.hold)
        scheduleUpdate()
    }

    private func lockPiece() {
        guard let current = currentPiece else { return }
        
        let shape = getRotatedShape(shape: TetroMino.shapes[current.type]!, rotation: current.rotation)
        
        for r in 0..<shape.count {
            for c in 0..<shape[r].count where shape[r][c] == 1 {
                let boardX = current.x + c
                let boardY = current.y + r
                if boardY >= 0 && boardY < 20 && boardX >= 0 && boardX < 10 {
                    board[boardY][boardX] = Block(color: TetroMino.colors[current.type]!)
                }
            }
        }

        let tSpinType = detectTSpin(piece: current)
        let clearedLines = clearLines()

        if clearedLines.count > 0 {
            gameState.ren += 1
            calculateScore(clearedLines: clearedLines.count, tSpinType: tSpinType)
            delegate?.linesWereCleared(lines: clearedLines)
        } else if tSpinType != .none {
            calculateScore(clearedLines: 0, tSpinType: tSpinType)
        } else {
            gameState.ren = -1
        }
        
        spawnNextPiece()
    }

    private func calculateScore(clearedLines: Int, tSpinType: TSpinType) {
        var baseScore = 0
        var moveDescription = ""
        let isTSpin = tSpinType != .none

        if isTSpin {
            audioManager.playSound(.tspin)
            switch (clearedLines, tSpinType) {
            case (0, .full): baseScore = 400; moveDescription = "T-Spin"
            case (0, .mini): baseScore = 100; moveDescription = "T-Spin Mini"
            case (1, .full): baseScore = 800; moveDescription = "T-Spin Single"
            case (1, .mini): baseScore = 200; moveDescription = "T-Spin Mini Single"
            case (2, .full): baseScore = 1200; moveDescription = "T-Spin Double"
            case (3, _): baseScore = 1600; moveDescription = "T-Spin Triple"
            default: break
            }
        } else {
            switch clearedLines {
            case 1: baseScore = 100; moveDescription = "Single"; audioManager.playSound(.lineClear)
            case 2: baseScore = 300; moveDescription = "Double"; audioManager.playSound(.lineClear)
            case 3: baseScore = 500; moveDescription = "Triple"; audioManager.playSound(.lineClear)
            case 4: baseScore = 800; moveDescription = "Tetris!"; audioManager.playSound(.tetris)
            default: break
            }
        }

        let isDifficultMove = (isTSpin && clearedLines > 0) || clearedLines == 4
        if isDifficultMove && backToBackActive {
            baseScore = Int(Double(baseScore) * 1.5)
            moveDescription = "Back to Back\n" + moveDescription
        }

        var renBonus = 0
        if gameState.ren > 0 {
            renBonus = [0, 50, 100, 150, 200, 250, 300, 350, 400, 450, 500, 500][min(gameState.ren, 11)]
            moveDescription += " (\(gameState.ren + 1) REN)"
        }

        if !moveDescription.isEmpty {
            specialMovePublisher.send(moveDescription)
        }

        gameState.lastMoveDescription = moveDescription
        gameState.score += (baseScore + renBonus) * gameState.level
        gameState.lines += clearedLines

        if clearedLines > 0 {
            backToBackActive = isDifficultMove
        }
        
        let newLevel = min(15, (gameState.lines / 10) + 1)
        if newLevel > gameState.level {
            gameState.level = newLevel
            audioManager.playSound(.levelUp)
            withAnimation { showLevelUpAnimation = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                withAnimation { self.showLevelUpAnimation = false }
            }
            startDropTimer()
        }
    }
    
    private func detectTSpin(piece: TetroMino) -> TSpinType {
        guard piece.type == .T, lastAction == .rotate else { return .none }
        
        let x = piece.x, y = piece.y
        let corners: [(Int, Int)] = [(x, y), (x + 2, y), (x, y + 2), (x + 2, y + 2)]
        let filledCorners = corners.filter { isCornerFilled(x: $0.0, y: $0.1) }.count

        guard filledCorners >= 3 else { return .none }

        if isTSpinMini(piece: piece) {
            return .mini
        }
        return .full
    }
    
    private func isTSpinMini(piece: TetroMino) -> Bool {
        let (x,y) = (piece.x, piece.y)
        let frontCorners: [(Int,Int)]
        switch piece.rotation {
        case 0: frontCorners = [(x, y), (x + 2, y)]
        case 1: frontCorners = [(x + 2, y), (x + 2, y + 2)]
        case 2: frontCorners = [(x, y + 2), (x + 2, y + 2)]
        case 3: frontCorners = [(x, y), (x, y + 2)]
        default: return false
        }
        
        let filledFrontCorners = frontCorners.filter{ isCornerFilled(x: $0.0, y: $0.1)}.count
        return filledFrontCorners < 2
    }

    private func setupGame() {
        fillBag()
        nextPiece = createNewPiece()
        spawnNextPiece()
    }
    
    private func fillBag() {
        bag = TetroMino.PieceType.allCases.shuffled()
    }
    
    private func createNewPiece(type: TetroMino.PieceType? = nil) -> TetroMino {
        if let specifiedType = type {
            return TetroMino(type: specifiedType, rotation: 0, x: 3, y: -1)
        }

        if bag.isEmpty {
            fillBag()
        }
        
        let pieceType = bag.removeFirst()
        return TetroMino(type: pieceType, rotation: 0, x: 3, y: -1)
    }

    private func spawnNextPiece() {
        currentPiece = nextPiece
        nextPiece = createNewPiece()
        canHold = true
        isNewPiece = true

        if isColliding(piece: currentPiece!) {
            endGame()
            return
        }
        scheduleUpdate()
    }
    
    func getHardDropPosition() -> Int {
        guard let current = currentPiece else { return 0 }
        var testY = current.y
        var testPiece = current
        while true {
            testPiece.y = testY + 1
            if isColliding(piece: testPiece) {
                return testY
            }
            testY += 1
        }
    }

    private func clearLines() -> [Int] {
        let fullLinesIndices = board.enumerated().filter { $1.allSatisfy { $0 != nil } }.map { $0.0 }
        if !fullLinesIndices.isEmpty {
            board.remove(atOffsets: IndexSet(fullLinesIndices))
            for _ in 0..<fullLinesIndices.count {
                board.insert(Array(repeating: nil, count: 10), at: 0)
            }
        }
        return fullLinesIndices
    }

    func isColliding(piece: TetroMino) -> Bool {
        let shape = getRotatedShape(shape: TetroMino.shapes[piece.type]!, rotation: piece.rotation)
        for r in 0..<shape.count {
            for c in 0..<shape[r].count where shape[r][c] == 1 {
                let boardX = piece.x + c
                let boardY = piece.y + r
                if boardX < 0 || boardX >= 10 || boardY >= 20 { return true }
                if boardY >= 0 && board[boardY][boardX] != nil { return true }
            }
        }
        return false
    }

    func getRotatedShape(shape: [[Int]], rotation: Int) -> [[Int]] {
        guard rotation > 0 else { return shape }
        var currentShape = shape
        for _ in 0..<(rotation % 4) {
            currentShape = rotateMatrix(matrix: currentShape)
        }
        return currentShape
    }

    private func rotateMatrix(matrix: [[Int]]) -> [[Int]] {
        let n = matrix.count
        var result = Array(repeating: Array(repeating: 0, count: n), count: n)
        for i in 0..<n {
            for j in 0..<n {
                result[j][n-1-i] = matrix[i][j]
            }
        }
        return result
    }
    
    private func saveHighScore() {
        let currentScore = gameState.score
        var highScores = UserDefaults.standard.array(forKey: "HighScores") as? [Int] ?? []
        highScores.append(currentScore)
        highScores.sort(by: >)
        UserDefaults.standard.set(Array(highScores.prefix(10)), forKey: "HighScores")
    }

    private func scheduleUpdate() {
        DispatchQueue.main.async {
            self.delegate?.gameDidUpdate()
        }
    }
    
    private func isCornerFilled(x: Int, y: Int) -> Bool {
        if x < 0 || x >= 10 || y >= 20 { return true }
        if y < 0 { return false }
        return board[y][x] != nil
    }

    private func getSRSOffsets(piece: TetroMino, fromRotation: Int, toRotation: Int) -> [(x: Int, y: Int)] {
        if piece.type == .O { return [(0, 0)] }
        let kicks = (piece.type == .I) ? iPieceKicks : standardKicks
        return kicks[fromRotation]?[toRotation] ?? [(0, 0)]
    }

    private let standardKicks: [Int: [Int: [(Int, Int)]]] = [
        0: [1:[(0,0),(-1,0),(-1,1),(0,-2),(-1,-2)], 3:[(0,0),(1,0),(1,1),(0,-2),(1,-2)]],
        1: [0:[(0,0),(1,0),(1,-1),(0,2),(1,2)],   2:[(0,0),(1,0),(1,-1),(0,2),(1,2)]],
        2: [1:[(0,0),(1,0),(1,1),(0,-2),(1,-2)],   3:[(0,0),(-1,0),(-1,1),(0,-2),(-1,-2)]],
        3: [0:[(0,0),(-1,0),(-1,-1),(0,2),(-1,2)], 2:[(0,0),(-1,0),(-1,-1),(0,2),(-1,2)]]
    ]

    private let iPieceKicks: [Int: [Int: [(Int, Int)]]] = [
        0: [1:[(0,0),(-2,0),(1,0),(-2,-1),(1,2)],   3:[(0,0),(1,0),(-2,0),(1,2),(-2,-1)]],
        1: [0:[(0,0),(2,0),(-1,0),(2,1),(-1,-2)],   2:[(0,0),(-1,0),(2,0),(-1,-2),(2,1)]],
        2: [1:[(0,0),(-1,0),(2,0),(-1,2),(2,1)],   3:[(0,0),(2,0),(-1,0),(2,1),(-1,-2)]],
        3: [0:[(0,0),(-2,0),(1,0),(-2,-1),(1,2)],   2:[(0,0),(2,0),(-1,0),(2,-1),(-1,2)]]
    ]
}
