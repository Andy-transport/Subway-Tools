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
    // 2026-12-06 乘车页动作行四钮（一卡通/附近车站/Apple Pay/
    // 集结点）用户反馈「不太透明」：.regular 玻璃材质本身偏
    // 磨砂，浅色再叠白染色，白底上显得像实色。这两个参数让
    // 单个控件把染色强度打折（tintScale）、并把 .clear 玻璃
    // 的滑杆阈值抬高（clearUntil，滑杆过此值才切 .regular），
    // 仍跟随全局滑杆。默认值 = 原行为，其他控件不受影响。
    var tintScale: CGFloat = 1
    var clearUntil: CGFloat = 0.001

    func body(content: Content) -> some View {
        // 中性磨砂方向（2026-12-04 用户：「推动拉杆是深色
        // 不应该是加透明度的模糊吗？」）：深色模式用中性灰
        // 不是黑，推高更磨砂/更不透明，不变深。
        let base: Color = scheme == .dark ? Color(white: 0.5) : .white
        let color = base.opacity(Double(GlassSettings.maxTintAlpha * model.tint * tintScale))
        // 0% 时 .clear 全透明；推高切 .regular，用材质本身
        // 的磨砂/不透明度呈现（与 AppDelegate 通用面一致）。
        // Glass 类型 iOS 26+ 才有，样式选择必须留在可用性块内。
        if #available(iOS 26.0, *) {
            if model.tint <= clearUntil {
                if interactive {
                    content
                        .glassEffect(.clear.tint(color).interactive(), in: shape)
                        .animation(.smooth(duration: 0.2), value: model.tint)
                } else {
                    content
                        .glassEffect(.clear.tint(color), in: shape)
                        .animation(.smooth(duration: 0.2), value: model.tint)
                }
            } else {
                if interactive {
                    content
                        .glassEffect(.regular.tint(color).interactive(), in: shape)
                        .animation(.smooth(duration: 0.2), value: model.tint)
                } else {
                    content
                        .glassEffect(.regular.tint(color), in: shape)
                        .animation(.smooth(duration: 0.2), value: model.tint)
                }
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
    /// tintScale/clearUntil 见 AdjustableGlass 注释，默认原行为。
    func adjustableGlass<S: Shape>(in shape: S, interactive: Bool = false,
                                   tintScale: CGFloat = 1, clearUntil: CGFloat = 0.001) -> some View {
        modifier(AdjustableGlass(shape: shape, interactive: interactive,
                                 tintScale: tintScale, clearUntil: clearUntil))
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
