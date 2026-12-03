import SwiftUI
import Combine

// 依赖 LiquidGlassSettings.swift 里的 GlassSettings / .glassTintChanged

// MARK: - 全局可观察模型（滑块值变化时，所有用到的 SwiftUI 视图自动刷新）

@MainActor
final class GlassTintModel: ObservableObject {
    static let shared = GlassTintModel()

    @Published var tint: CGFloat = GlassSettings.tint
    private var bag = Set<AnyCancellable>()

    private init() {
        NotificationCenter.default.publisher(for: .glassTintChanged)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.tint = GlassSettings.tint }
            .store(in: &bag)
    }
}

// MARK: - 替代 .glassEffect(...) 的修饰器

struct AdjustableGlass<S: Shape>: ViewModifier {
    @ObservedObject private var model = GlassTintModel.shared
    @Environment(\.colorScheme) private var scheme

    let shape: S
    let interactive: Bool

    func body(content: Content) -> some View {
        let base: Color = scheme == .dark ? .black : .white
        let color = base.opacity(Double(GlassSettings.maxTintAlpha * model.tint))

        if #available(iOS 26.0, *) {
            if interactive {
                content
                    .glassEffect(Glass.clear.tint(color).interactive(), in: shape)
                    .animation(.smooth(duration: 0.2), value: model.tint)
            } else {
                content
                    .glassEffect(Glass.clear.tint(color), in: shape)
                    .animation(.smooth(duration: 0.2), value: model.tint)
            }
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .background(color, in: shape)
        }
    }
}

extension View {
    /// 用法：把 .glassEffect(.regular, in: X) 换成 .adjustableGlass(in: X)
    func adjustableGlass<S: Shape>(in shape: S, interactive: Bool = false) -> some View {
        modifier(AdjustableGlass(shape: shape, interactive: interactive))
    }

    /// 默认胶囊形
    func adjustableGlass(interactive: Bool = false) -> some View {
        modifier(AdjustableGlass(shape: Capsule(), interactive: interactive))
    }
}

// MARK: - SwiftUI 版滑块（可直接放进你的设置页）

struct GlassTintSlider: View {
    @ObservedObject private var model = GlassTintModel.shared

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "square.on.square")
                .foregroundStyle(.secondary)
            Slider(
                value: Binding(
                    get: { Double(model.tint) },
                    set: { GlassSettings.tint = CGFloat($0) }   // 同时通知 UIKit 的 GlassBackgroundView
                ),
                in: 0...1
            )
            Image(systemName: "square.on.square.fill")
                .foregroundStyle(.secondary)
            Text("\(Int((model.tint * 100).rounded()))%")
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 52, alignment: .trailing)
        }
    }
}
