/*
仕様:
- 役割: 保護者認証を行い、設定画面や保護者専用操作の入口にする。
- 主な型: `ParentalLoginView`.
- 編集ポイント: 認証UI、失敗時メッセージ、ロック導線を変えるときに触る。
*/
//
// ParentalLoginView.swift (修正版)
// 既存コードとの互換性を維持しながらエラーを修正
//

import SwiftUI

struct ParentalLoginView: View {
    @ObservedObject var settings: ParentalSettingsManager
    @State private var password: String = ""
    @State private var showError: Bool = false
    @State private var errorMessage: String = ""
    @State private var isLockedOut: Bool = false
    @State private var lockoutMessage: String = ""
    @Binding var isAuthenticated: Bool

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("保護者認証")) {
                    SecureField("パスワード", text: $password)
                        .textContentType(.password)

                    if isLockedOut {
                        Text(lockoutMessage)
                            .foregroundColor(.red)
                            .font(.caption)
                    }

                    if showError {
                        Text(errorMessage)
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                }

                Section {
                    Button(action: {
                        authenticate()
                    }) {
                        HStack {
                            Spacer()
                            Text("ログイン")
                                .fontWeight(.semibold)
                            Spacer()
                        }
                    }
                    .disabled(password.isEmpty || isLockedOut)
                }
            }
            .navigationTitle("保護者設定")
        }
        #if os(iOS)
        .navigationViewStyle(StackNavigationViewStyle())
        #endif
    }

    private func authenticate() {
        // ログイン試行制限チェック
        let attemptCheck = LoginAttemptManager.shared.canAttemptLogin()

        guard attemptCheck.allowed else {
            if let remaining = attemptCheck.remainingTime {
                let minutes = Int(ceil(remaining / 60))
                lockoutMessage = "試行回数が上限に達しました。\(minutes)分後に再試行してください"
                isLockedOut = true
            }
            return
        }

        // パスワード検証
        let isValid = settings.verifyPassword(password)

        if isValid {
            // 成功時はロックアウト状態を解除
            LoginAttemptManager.shared.reset()
            // ログイン成功
            isAuthenticated = true
            showError = false
            errorMessage = ""
            isLockedOut = false
            lockoutMessage = ""
        } else {
            // ログイン失敗
            showError = true
            errorMessage = "パスワードが間違っています"
            password = ""

            // 試行回数を記録
            LoginAttemptManager.shared.recordAttempt()

            // ロックアウトチェック
            let newCheck = LoginAttemptManager.shared.canAttemptLogin()
            if !newCheck.allowed {
                if let remaining = newCheck.remainingTime {
                    let minutes = Int(ceil(remaining / 60))
                    lockoutMessage = "試行回数超過。\(minutes)分後に再試行してください"
                    isLockedOut = true
                    showError = false // ロックアウトメッセージを優先
                }
            }
        }
    }
    
    // UserDefaults に保存された親用パスワードと比較（ハッシュ/平文両対応）
    private func verifyPasswordLocally(input: String) -> Bool {
        // ParentalSettingsManagerでKeychain格納されたハッシュと照合
        if settings.verifyPassword(input) { return true }

        // 旧方式でUserDefaultsに平文/ハッシュが残っている場合の後方互換
        let defaults = UserDefaults.standard
        let legacyPlainKeys = ["parentalPassword", "parent_password", "ParentalPassword"]
        for key in legacyPlainKeys {
            if let saved = defaults.string(forKey: key), saved == input { return true }
        }
        return false
    }
}

// プレビュー用
struct ParentalLoginView_Previews: PreviewProvider {
    static var previews: some View {
        ParentalLoginView(
            settings: ParentalSettingsManager.shared,
            isAuthenticated: .constant(false)
        )
    }
}
