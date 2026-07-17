import SwiftUI

/// ゲームプレイ画面全体を構成するメインのView。
struct GameView: View {
    // MARK: - Properties
    
    /// ゲームのロジック、状態（スコア、レベル、ゲームボードなど）、操作を管理するオブジェクト。
    /// `@StateObject`プロパティラッパーを使用することで、`GameView`のライフサイクル（生成から破棄まで）と`gameManager`インスタンスのライフサイクルが連動します。
    /// これにより、Viewが再描画されても`gameManager`の状態は維持されます。
    @StateObject private var gameManager = TetrisGameManager()
    
    /// アプリ全体の設定（グラフィック、サウンドのオン/オフなど）を管理するシングルトンインスタンス。
    /// `@StateObject`でラップすることで、このViewは`SettingsManager`の`@Published`プロパティの変更を監視し、
    /// 変更があればUI（例えば背景の見た目など）を自動的に更新します。
    @StateObject private var settingsManager = SettingsManager.shared
    
    /// サウンド再生を管理するシングルトンインスタンス。
    /// このView内で効果音やBGMを再生するために使用します。`@StateObject`は不要です。なぜなら、
    /// `AudioManager`はシングルトンであり、アプリの生存期間中ずっと存在し続けるため、Viewのライフサイクルに紐付ける必要がないからです。
    private let audioManager = AudioManager.shared
    
    /// T-SpinやTetrisなどの特別なムーブが決まった際に、画面にテキストを一時的に表示するための状態変数。
    /// `@State`プロパティラッパーは、この値が変更されるとViewの一部（このテキストを表示する部分）が再描画されることをSwiftUIに伝えます。
    @State private var specialMoveText: String?
    
    /// SwiftUIの環境変数。`presentationMode`を通じて、現在のViewを閉じて前の画面に戻る操作（dismiss）が可能になります。
    /// ホーム画面に戻るボタンの実装に使用します。
    @Environment(\.dismiss) private var dismiss

    // MARK: - Body
    
    /// Viewの本体。画面に表示されるUI要素の階層構造を定義します。
    var body: some View {
        // `GeometryReader`は、親Viewが利用可能なサイズや座標空間を提供するコンテナViewです。
        // これにより、デバイスの画面サイズに応じたレスポンシブなレイアウトを構築できます。
        GeometryReader { geometry in
            // `ZStack`は、ビューをZ軸方向（手前-奥）に重ねて配置するためのコンテナです。
            // 背景、メインのゲームUI、オーバーレイ（ポーズ画面など）を重ねて表示するために使用します。
            ZStack {
                // MARK: Background
                // 設定に応じて背景を動的に切り替えます。
                if settingsManager.isAdvancedGraphicsEnabled {
                    // 高度なグラフィックが有効な場合、オーロラ風のアニメーション背景を表示します。
                    AnimatedAuroraBackground().ignoresSafeArea()
                } else {
                    // 無効な場合は、シンプルなグラデーション背景を表示します。
                    LinearGradient(
                        gradient: Gradient(colors: [Color(white: 1.0), Color(white: 0.95), Color(white: 1.0)]),
                        startPoint: .top,
                        endPoint: .bottom
                    ).ignoresSafeArea() // セーフエリア（ノッチやホームインジケータ部分）を無視して画面全体に広げます。
                }

                // MARK: Main Layout
                // ゲームの主要なUI要素（スコア、ゲームボード、操作ボタンなど）を配置します。
                mainLayout(geometry: geometry)
                
                // MARK: Overlays
                // ゲームの状態に応じて、ポーズ画面やゲームオーバー画面などのオーバーレイを表示します。
                overlays
            }
            // MARK: - View Modifiers & Lifecycle
            .navigationBarBackButtonHidden(true) // 標準の「戻る」ボタンを非表示にします。
            .toolbar {
                // ナビゲーションバーの左側にカスタムの「ホーム」ボタンを配置します。
                ToolbarItem(placement: toolbarLeadingPlacement) {
                    Button {
                        // ボタンがタップされたら、この画面を閉じて前の画面（ホーム）に戻ります。
                        dismiss()
                    } label: {
                        HStack {
                            Image(systemName: "chevron.left")
                                .font(.headline.bold())
                            Text("ホーム")
                        }
                    }
                    .foregroundColor(.primary)
                }

                // ナビゲーションバーの右側に「ポーズ/再開」ボタンを配置します。
                ToolbarItem(placement: toolbarTrailingPlacement) {
                    Button(gameManager.isPaused ? "再開" : "ポーズ") {
                        // `withAnimation`ブロックで囲むことで、状態変更に伴うUIの変化（例：ぼかし効果）がアニメーションします。
                        withAnimation(.spring()) {
                            if gameManager.isPaused {
                                gameManager.resumeGame()
                                audioManager.startBackgroundMusic() // ゲーム再開時にBGMも再開します。
                            } else {
                                gameManager.pauseGame()
                                audioManager.stopBackgroundMusic() // ゲームポーズ時にBGMを停止します。
                            }
                        }
                    }
                    .foregroundColor(.blue)
                    .bold()
                }
            }
            .onReceive(gameManager.specialMovePublisher, perform: showSpecialMove) // GameManagerからのイベント（Publisher）を購読し、イベント発生時に`showSpecialMove`関数を実行します。
            
            // MARK: State Observers for Sound
            // `.onChange`モディファイアは、指定した値の変化を監視し、変化があった場合にクロージャを実行します。
            // ゲームの状態変化に応じてサウンドを再生するのに最適です。
            .onChange(of: gameManager.isGameOver) { _, isGameOver in
                if isGameOver {
                    audioManager.stopBackgroundMusic() // ゲームオーバーになったらBGMを停止します。
                    audioManager.playSound(.gameOver)  // ゲームオーバーの効果音を再生します。
                }
            }
            .onChange(of: gameManager.showLevelUpAnimation) { _, showAnimation in
                if showAnimation {
                    audioManager.playSound(.levelUp) // レベルアップアニメーションが表示されるタイミングで効果音を再生します。
                }
            }
            
            // MARK: View Lifecycle for Music
            .onAppear {
                // このViewが画面に表示されたときに一度だけ実行されます。BGMの再生開始に最適な場所です。
                audioManager.startBackgroundMusic()
            }
            .onDisappear {
                // このViewが画面から消えたときに一度だけ実行されます。BGMの停止（リソース解放）に最適な場所です。
                audioManager.stopBackgroundMusic()
            }
        }
    }

    #if os(macOS)
    private var toolbarLeadingPlacement: ToolbarItemPlacement { .navigation }
    private var toolbarTrailingPlacement: ToolbarItemPlacement { .automatic }
    #else
    private var toolbarLeadingPlacement: ToolbarItemPlacement { .navigationBarLeading }
    private var toolbarTrailingPlacement: ToolbarItemPlacement { .navigationBarTrailing }
    #endif

    // MARK: - Layouts
    
    /// ゲームのメインレイアウトを定義するプライベート関数。
    /// - Parameter geometry: `GeometryProxy`を受け取り、画面サイズに基づいたレイアウト計算を行います。
    /// - Returns: レイアウトされたView。
    private func mainLayout(geometry: GeometryProxy) -> some View {
        VStack(spacing: 0) {
            statsView
                .padding(.horizontal)
                .padding(.top, 10)

            HStack(alignment: .center, spacing: 10) {
                sidePanelView(title: "HOLD", piece: gameManager.holdPiece, canUse: gameManager.canHold)
                TetrisGameView(gameManager: gameManager)
                    .aspectRatio(0.5, contentMode: .fit) // 幅に対する高さの比率を1:2に保ちます。
                    .background(Color.black.opacity(0.85))
                    .cornerRadius(12)
                    .shadow(color: .black.opacity(0.2), radius: 8, y: 4)
                sidePanelView(title: "NEXT", piece: gameManager.nextPiece)
            }
            .frame(maxHeight: geometry.size.height * 0.6) // 画面の高さの60%を最大高として制限します。

            Spacer() // 利用可能な残りのスペースをすべて埋めることで、下の操作ボタンを画面下部に押しやります。
            iPhoneControlButtons
                .padding(.bottom, geometry.safeAreaInsets.bottom > 0 ? 0 : 15) // ホームインジケータがあるデバイスではパディングを調整します。
        }
        .padding(.horizontal, 10)
        // ゲームがポーズ中またはゲームオーバーの時に、背景のメインレイアウトにぼかし効果を適用します。
        .blur(radius: gameManager.isPaused || gameManager.isGameOver ? 15 : 0)
    }

    // MARK: - UI Components
    
    /// スコア、レベル、ライン数を表示する上部の情報パネル。
    private var statsView: some View {
        HStack {
            InfoCard(title: "SCORE", value: "\(gameManager.gameState.score)")
            InfoCard(title: "LEVEL", value: "\(gameManager.gameState.level)")
            InfoCard(title: "LINES", value: "\(gameManager.gameState.lines)")
        }
        .frame(height: 70)
    }

    /// HOLDとNEXTのテトロミノを表示するサイドパネル。
    private func sidePanelView(title: String, piece: TetroMino?, canUse: Bool = true) -> some View {
        VStack(spacing: 5) {
            Text(title)
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(.secondary)

            ZStack {
                if let p = piece {
                    TetroMinoView(tetromino: p, blockSize: 15)
                }
            }
            .frame(width: 80, height: 80)
            .background(Color.appElevatedBackground)
            .cornerRadius(10)
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color.appBorder.opacity(0.14), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.1), radius: 3, y: 2)
            .opacity(canUse ? 1.0 : 0.4) // ホールドが使用不可の場合、半透明にします。
        }
    }

    /// 画面下部に表示される操作ボタン群。
    private var iPhoneControlButtons: some View {
        HStack(alignment: .bottom, spacing: 10) {
            // 左側：移動と回転ボタン
            VStack(spacing: 10) {
                HStack(spacing: 60) {
                    GameControlButton(icon: "arrow.counterclockwise", color: .blue, action: {
                        gameManager.rotatePiece(clockwise: false)
                        audioManager.playSound(.rotate) // 回転と同時に効果音を再生
                    })
                    GameControlButton(icon: "arrow.clockwise", color: .blue, action: {
                        gameManager.rotatePiece(clockwise: true)
                        audioManager.playSound(.rotate) // 回転と同時に効果音を再生
                    })
                }
                HStack(spacing: 10) {
                    GameControlButton(icon: "arrow.left", color: .gray, action: {
                        gameManager.movePiece(direction: .left)
                        audioManager.playSound(.move) // 移動と同時に効果音を再生
                    })
                    GameControlButton(icon: "arrow.down", color: .gray, action: {
                        gameManager.movePiece(direction: .down)
                        audioManager.playSound(.move) // 移動と同時に効果音を再生
                    })
                    GameControlButton(icon: "arrow.right", color: .gray, action: {
                        gameManager.movePiece(direction: .right)
                        audioManager.playSound(.move) // 移動と同時に効果音を再生
                    })
                }
            }
            
            Spacer()
            
            // 右側：ハードドロップとホールドボタン
            VStack(spacing: 15) {
                Button(action: {
                    gameManager.useHoldPiece()
                    audioManager.playSound(.hold) // ホールドと同時に効果音を再生
                }) {
                    Text("HOLD")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .frame(width: 80, height: 60)
                        .background(Color.orange.gradient)
                        .cornerRadius(12)
                        .shadow(color: .black.opacity(0.2), radius: 5, y: 3)
                }
                .opacity(gameManager.canHold ? 1.0 : 0.5)
                .disabled(!gameManager.canHold)
                
                GameControlButton(icon: "arrow.down.to.line", color: .red, action: {
                    gameManager.hardDrop()
                    audioManager.playSound(.drop) // ハードドロップと同時に効果音を再生
                })
            }
        }
        .padding(.horizontal)
    }

    // MARK: - Overlays
    
    /// ゲームの状態に応じて表示されるオーバーレイビューをまとめたプロパティ。
    /// `@ViewBuilder` を付けることで、if文を使って条件に応じた複数のビューを返却できます。
    @ViewBuilder
    private var overlays: some View {
        if gameManager.isPaused { pauseMenuOverlay }
        if gameManager.isGameOver { gameOverOverlay }
        if gameManager.showLevelUpAnimation { levelUpOverlay }
        specialMoveOverlay
    }

    /// ポーズ中に表示されるオーバーレイ。
    private var pauseMenuOverlay: some View {
        ZStack {
            Rectangle()
                .fill(.regularMaterial)
                .ignoresSafeArea()
            Text("PAUSED")
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .foregroundColor(.primary)
        }
    }

    /// レベルアップ時に一時的に表示されるオーバーレイ。
    private var levelUpOverlay: some View {
        Text("LEVEL UP!")
            .font(.system(size: 40, weight: .bold, design: .rounded))
            .foregroundColor(.yellow)
            .shadow(color: .black.opacity(0.5), radius: 5)
            .transition(.asymmetric(insertion: .scale.combined(with: .opacity), removal: .opacity))
            .zIndex(1) // 他のUI要素より手前に表示
    }

    /// ゲームオーバー時に表示されるオーバーレイ。
    private var gameOverOverlay: some View {
        VStack(spacing: 20) {
            Text("GAME OVER")
                .font(.system(size: 50, weight: .bold, design: .rounded))
                .foregroundColor(.red)

            VStack {
                Text("SCORE: \(gameManager.gameState.score)")
                Text("LINES: \(gameManager.gameState.lines)")
                Text("LEVEL: \(gameManager.gameState.level)")
            }
            .font(.title2)
            .foregroundColor(.primary)

            HStack(spacing: 20) {
                Button("もう一度") {
                    gameManager.restartGame()
                    audioManager.startBackgroundMusic() // 新しいゲームを開始するのでBGMも再生開始
                }.buttonStyle(GameOverButton(color: .green))
                
                Button("ホームに戻る") {
                    dismiss()
                }.buttonStyle(GameOverButton(color: .blue))
            }
        }
        .padding(40)
        .background(.regularMaterial) // 半透明のすりガラス効果
        .cornerRadius(20)
        .shadow(radius: 10)
        .transition(.scale) // 表示/非表示時にスケールアニメーション
    }

    /// 特別なムーブ（Tetrisなど）が決まった時にテキストを表示するオーバーレイ。
    @ViewBuilder
    private var specialMoveOverlay: some View {
        if let text = specialMoveText {
            Text(text)
                .font(.system(size: 35, weight: .heavy, design: .rounded))
                .multilineTextAlignment(.center)
                .foregroundStyle(LinearGradient(colors: [.yellow, .orange, .red], startPoint: .top, endPoint: .bottom))
                .shadow(color: .black.opacity(0.4), radius: 3, y: 3)
                .transition(.asymmetric(insertion: .scale(scale: 0.5).combined(with: .opacity), removal: .opacity.combined(with: .offset(y: -50))))
                .id(text + "\(Date())") // IDをユニークにして、同じテキストが連続しても再描画されるようにする
                .zIndex(2) // 最前面に表示
        }
    }

    // MARK: - Game Events
    
    /// 特殊なムーブ（ライン消去など）が発生した際に呼び出され、UIとサウンドを更新します。
    /// この関数は`onReceive(gameManager.specialMovePublisher, ...)`によってトリガーされます。
    private func showSpecialMove(text: String) {
        // 表示されるテキストの内容に応じて、再生するサウンドを決定します。
        if text.contains("Tetris") {
            audioManager.playSound(.tetris)
            #if !os(macOS)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            #endif
        } else if text.contains("T-Spin") {
            audioManager.playSound(.tspin)
            #if !os(macOS)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            #endif
        } else {
            // 上記以外（1〜3ラインの通常クリアなど）の場合
            audioManager.playSound(.lineClear)
        }
        
        // バネのようなアニメーションでテキストを表示します。
        withAnimation(.spring(response: 0.3, dampingFraction: 0.4, blendDuration: 0)) {
            self.specialMoveText = text
        }
        
        // 1.5秒後にテキストを非表示にするための非同期処理。
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation(.easeOut(duration: 0.8)) {
                self.specialMoveText = nil
            }
        }
    }

    // MARK: - Reusable Views
    
    /// 情報を表示するための再利用可能なカードビュー。
    struct InfoCard: View {
        let title: String
        let value: String

        var body: some View {
            VStack(spacing: 4) {
                Text(title)
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundColor(.secondary)
                Text(value)
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5) // テキストがはみ出す場合に自動で縮小
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.appElevatedBackground)
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.appBorder.opacity(0.14), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.08), radius: 5, y: 3)
        }
    }

    /// ゲームの操作ボタンとして再利用可能なビュー。
    struct GameControlButton: View {
        let icon: String
        let color: Color
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                Image(systemName: icon)
                    .font(.system(size: 28, weight: .medium))
                    .foregroundColor(color)
                    .frame(width: 75, height: 75)
                    .background(
                        Circle()
                            .fill(Color.appElevatedBackground)
                            .overlay(
                                Circle()
                                    .stroke(Color.appBorder.opacity(0.14), lineWidth: 1)
                            )
                            .shadow(color: .black.opacity(0.15), radius: 5, y: 4)
                    )
            }
        }
    }

    /// ゲームオーバー画面のボタンに適用するカスタムスタイル。
    struct GameOverButton: ButtonStyle {
        let color: Color
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .padding()
                .background(color)
                .foregroundColor(.white)
                .cornerRadius(10)
                // ボタンが押されている(`isPressed`)ときに少し小さくなるアニメーション効果
                .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
        }
    }
}
