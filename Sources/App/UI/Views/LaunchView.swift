import SwiftUI

struct LaunchView: View {
    let onStart: (RoomTool) -> Void
    let onDemo: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                header
                VStack(spacing: 12) {
                    startButton(tool: .sunlight, title: "扫描房间与日照",
                                detail: "标定窗户，试试不同日期的阳光和家具布局。",
                                accent: DesignTokens.sunlight)
                    startButton(tool: .furniture, title: "直接摆家具",
                                detail: "使用相机扫描地面，无需定位。",
                                accent: DesignTokens.accent)
                }

                Button(action: onDemo) {
                    HStack(spacing: 12) {
                        Image(systemName: "square.dashed")
                        VStack(alignment: .leading, spacing: 3) {
                            Text("试用日照示例").font(.headline)
                            Text("用示例房间体验日期、时间与投影").font(.subheadline)
                                .foregroundStyle(DesignTokens.textSecondary)
                        }
                        Spacer()
                        Image(systemName: "arrow.up.right")
                    }
                    .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("sunlight.example")
                .foregroundStyle(DesignTokens.textPrimary)
            }
            .frame(maxWidth: 600)
            .padding(.horizontal, 24)
            .padding(.top, 36)
            .padding(.bottom, 28)
            .frame(maxWidth: .infinity)
        }
        .background(DesignTokens.background.ignoresSafeArea())
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 18) {
            Image(systemName: "sun.max")
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(DesignTokens.sunlight)
                .frame(width: 66, height: 66)
                .background(DesignTokens.sunlight.opacity(0.12), in: RoundedRectangle(cornerRadius: 22))
                .accessibilityHidden(true)
            Text("装修助手").font(.system(.largeTitle, design: .rounded, weight: .bold))
                .foregroundStyle(DesignTokens.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text("在同一个房间里，先看阳光，再试家具。")
                .font(.title3)
                .foregroundStyle(DesignTokens.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func startButton(tool: RoomTool, title: String, detail: String, accent: Color) -> some View {
        Button { onStart(tool) } label: {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: tool.symbol)
                    .font(.title3)
                    .foregroundStyle(accent)
                    .frame(width: 42, height: 42)
                    .background(accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.headline).foregroundStyle(DesignTokens.textPrimary)
                    Text(detail).font(.subheadline).foregroundStyle(DesignTokens.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(accent)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DesignTokens.surface, in: RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("room.start.\(tool.rawValue)")
    }
}
