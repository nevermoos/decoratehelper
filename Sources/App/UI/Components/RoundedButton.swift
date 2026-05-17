import SwiftUI

/// 圆角主按钮。
struct RoundedButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding()
                .background(DesignTokens.primary)
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.radiusButton, style: .continuous))
        }
    }
}
