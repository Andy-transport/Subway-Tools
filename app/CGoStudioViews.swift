import SwiftUI

// MARK: - Central Go 设计工作室 (native replica, phase 1)
//
// Native SwiftUI re-implementation of the Central Go design studio
// (centralgo.site/vitool/index.html), built from the site's public
// layout/features only — no site code is used. Phase 1 ships the
// toolbox entry, the studio home page, and framework pages for the
// three available designers （导向标志 / 墙面标志 / 站名站牌）; the
// four designers the original site has not opened yet （线路通长 /
// 导向工程管理器 / 报站屏幕 / 导向设计台） are shown greyed out,
// exactly as on the original home page. Core editing lands in later
// phases. Strings are hard-coded Chinese: the original studio UI is
// Chinese-only.

// MARK: - Designer kinds

enum CGoDesignerKind: String, Hashable, CaseIterable {
    case mainsign   // 导向标志设计器
    case wall       // 墙面标志设计器
    case stasign    // 站名站牌设计器

    var name: String {
        switch self {
        case .mainsign: return "导向标志设计器"
        case .wall: return "墙面标志设计器"
        case .stasign: return "站名站牌设计器"
        }
    }
    var intro: String {
        switch self {
        case .mainsign: return "设计横向排版的主要导向标志"
        case .wall: return "设计安装在墙面的辅助导向标志"
        case .stasign: return "设计站内站名站牌和车站灯箱"
        }
    }
    var glyph: String {
        switch self {
        case .mainsign: return "arrow.right.square.fill"
        case .wall: return "rectangle.portrait.fill"
        case .stasign: return "signpost.right.fill"
        }
    }
    /// Top toolbar items, mirroring the original editors.
    var toolbarItems: [String] {
        switch self {
        case .mainsign: return ["画板尺寸", "配色", "导入车站", "AI识图", "文件", "更多"]
        case .wall: return ["牌体规格", "配色", "导入车站", "文件", "更多"]
        case .stasign: return ["AI识图", "文件", "更多"]
        }
    }
    /// Left material-panel categories (mainsign / wall).
    var materialCategories: [String] {
        switch self {
        case .mainsign:
            return ["经典线路标 / 车头标", "色带线路标 / 色带信息", "方向指示",
                    "车站设施", "字母与其他", "文本与布局", "预置与导入"]
        case .wall:
            return ["方向箭头", "大线路号", "小线路号", "车站设施", "出口信息", "文本框"]
        case .stasign:
            return []
        }
    }
}

// MARK: - Palette (original studio: light grey page, white cards,
// blue #2563eb accent, purple #6353b8 header gradient)

enum CGoPalette {
    static let accent = Color(hex: "#2563eb")
    static let accentSoft = Color(hex: "#378ef0")
    static let purple = Color(hex: "#6353b8")
    static let purpleDeep = Color(hex: "#4b3b8c")
    static let green = Color(hex: "#22c55e")
    static let pageLight = Color(hex: "#f3f5f8")
    static let mutedText = Color(hex: "#64748b")
    static let border = Color(hex: "#e2e8f0")
}

// MARK: - Studio home

struct CGoStudioHomeView: View {
    @Environment(\.colorScheme) private var scheme

    private var pageBG: Color { scheme == .dark ? Color.black : CGoPalette.pageLight }
    private var cardBG: Color { scheme == .dark ? Color(hex: "#1c1c1e") : Color.white }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                headerBanner
                featureCards
                toolsSection
                recentSection
                footerNote
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .background(pageBG)
        .navigationTitle("Central Go 设计工作室")
        .navigationBarTitleDisplayMode(.inline)
    }

    // Header banner: studio title + welcome line (original home top).
    private var headerBanner: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Central Go 设计工作室")
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(.white)
            Text("Central Go Design Studio")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.white.opacity(0.75))
            Text("欢迎使用 Central Go 设计工作室")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)
                .padding(.top, 8)
            Text("轨道交通导向标志一体化在线设计中心 · 支持自动识别本地设计文件")
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.85))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(
            LinearGradient(colors: [CGoPalette.purple, CGoPalette.purpleDeep],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // v5.0 新功能 cards (original home: 智能文件识别 / AI 实拍识图）.
    private var featureCards: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("v5.0 新功能")
            HStack(spacing: 10) {
                featureCard(title: "智能文件识别与 v2 设计规范",
                            body: "直接打开或拖入 CGoVi 文件，或任意受支持的 ZIP / JSON，自动识别所属设计器并一键跳转还原编辑。",
                            glyph: "doc.badge.gearshape.fill")
                featureCard(title: "AI 实拍识图与三维预览",
                            body: "上传站内实拍导向照片即可自动还原矢量排版，支持一键焕新与 GLB / USDZ 导出。",
                            glyph: "camera.viewfinder")
            }
        }
    }

    private func featureCard(title: String, body: String, glyph: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: glyph)
                .font(.system(size: 20))
                .foregroundColor(CGoPalette.accent)
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.primary)
            Text(body)
                .font(.system(size: 12))
                .foregroundColor(CGoPalette.mutedText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(cardBG)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(CGoPalette.border.opacity(scheme == .dark ? 0.25 : 1), lineWidth: 1))
    }

    // 快速打开设计工具： 3 available designers + 4 not-yet-open.
    private var toolsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("快速打开设计工具")
            Text("选择独立设计器，或点击「新建」按规格参数起步")
                .font(.system(size: 13))
                .foregroundColor(CGoPalette.mutedText)
            VStack(spacing: 10) {
                ForEach(CGoDesignerKind.allCases, id: \.self) { kind in
                    NavigationLink(value: SettingsRoute.cgoDesigner(kind: kind)) {
                        toolCard(name: kind.name, intro: kind.intro, glyph: kind.glyph, enabled: true)
                    }
                    .buttonStyle(.plain)
                }
                toolCard(name: "线路通长设计器", intro: "横向与纵向版本的线路通长标志",
                         glyph: "rectangle.split.3x1.fill", enabled: false)
                toolCard(name: "导向工程管理器", intro: "导向标志工程统一管理台",
                         glyph: "folder.fill", enabled: false)
                toolCard(name: "报站屏幕设计器", intro: "地铁列车车门上方 LCD 报站屏幕设计与模拟运行器",
                         glyph: "tv.fill", enabled: false)
                toolCard(name: "导向设计台", intro: "AI 导向设计桌面",
                         glyph: "sparkles", enabled: false)
            }
        }
    }

    private func toolCard(name: String, intro: String, glyph: String, enabled: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: glyph)
                .font(.system(size: 22))
                .foregroundColor(enabled ? CGoPalette.accent : CGoPalette.mutedText)
                .frame(width: 44, height: 44)
                .background((enabled ? CGoPalette.accent : CGoPalette.mutedText).opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 3) {
                Text(name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(enabled ? .primary : CGoPalette.mutedText)
                Text(intro)
                    .font(.system(size: 13))
                    .foregroundColor(CGoPalette.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if enabled {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(CGoPalette.mutedText)
            } else {
                Text("暂未开放")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(CGoPalette.mutedText)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(CGoPalette.mutedText.opacity(0.15))
                    .clipShape(Capsule())
            }
        }
        .padding(12)
        .background(cardBG)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(CGoPalette.border.opacity(scheme == .dark ? 0.25 : 1), lineWidth: 1))
        .opacity(enabled ? 1 : 0.65)
    }

    // 最近使用项： filter chips + empty state (original home shows 0).
    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                sectionTitle("最近使用项")
                Text("0")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(CGoPalette.mutedText)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(["全部", "导向标志", "墙面标志", "站名站牌", "线路通长", "报站屏幕", "导向工程"], id: \.self) { tab in
                        Text(tab)
                            .font(.system(size: 13, weight: tab == "全部" ? .semibold : .regular))
                            .foregroundColor(tab == "全部" ? .white : CGoPalette.mutedText)
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(tab == "全部" ? CGoPalette.accent : CGoPalette.mutedText.opacity(0.12))
                            .clipShape(Capsule())
                    }
                }
            }
            VStack(spacing: 8) {
                Image(systemName: "tray")
                    .font(.system(size: 28))
                    .foregroundColor(CGoPalette.mutedText)
                Text("暂无最近使用项")
                    .font(.system(size: 14))
                    .foregroundColor(CGoPalette.mutedText)
                Text("在设计器中打开或新建的设计文件会显示在这里")
                    .font(.system(size: 12))
                    .foregroundColor(CGoPalette.mutedText)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 22)
            .background(cardBG)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(CGoPalette.border.opacity(scheme == .dark ? 0.25 : 1), lineWidth: 1))
        }
    }

    private var footerNote: some View {
        Text("集成横向导向标志、墙面辅助导向、站名站牌灯箱、线路通长标志及工程管理于一体的轨道交通视觉设计套件。")
            .font(.system(size: 12))
            .foregroundColor(CGoPalette.mutedText)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 4)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 17, weight: .bold))
            .foregroundColor(.primary)
    }
}

// MARK: - Designer framework page (phase 1 skeleton)

struct CGoDesignerView: View {
    let kind: CGoDesignerKind
    @Environment(\.colorScheme) private var scheme
    @State private var panelTab = 0          // 0 素材 / 1 属性
    @State private var wallModule = 0        // wall: 模块1/2/3
    @State private var staStep = 0           // stasign: 起步/本站/导向
    @State private var showLaterAlert = false

    private var pageBG: Color { scheme == .dark ? Color.black : CGoPalette.pageLight }
    private var cardBG: Color { scheme == .dark ? Color(hex: "#1c1c1e") : Color.white }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            canvas
            panelArea
            statusBar
        }
        .background(pageBG)
        .navigationTitle(kind.name)
        .navigationBarTitleDisplayMode(.inline)
        .alert("后续版本提供", isPresented: $showLaterAlert) {
            Button("好", role: .cancel) {}
        } message: {
            Text("该功能将在后续版本中提供。")
        }
    }

    // Top toolbar, mirroring each original editor's top bar.
    private var toolbar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(kind.toolbarItems, id: \.self) { item in
                    Button {
                        showLaterAlert = true
                    } label: {
                        Text(item)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.primary)
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .background(cardBG)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(CGoPalette.border.opacity(scheme == .dark ? 0.25 : 1), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
        }
    }

    // Grid canvas with a placeholder sign board.
    private var canvas: some View {
        ZStack {
            CGoGridBackground()
            placeholderBoard
        }
        .frame(height: 240)
        .clipped()
        .overlay(alignment: .bottomTrailing) {
            HStack(spacing: 6) {
                zoomButton("minus.magnifyingglass")
                Text("100%").font(.system(size: 12, weight: .medium))
                zoomButton("plus.magnifyingglass")
            }
            .padding(8)
        }
    }

    private func zoomButton(_ glyph: String) -> some View {
        Button { showLaterAlert = true } label: {
            Image(systemName: glyph)
                .font(.system(size: 14))
                .foregroundColor(.primary)
                .frame(width: 30, height: 30)
                .background(cardBG)
                .clipShape(Circle())
                .overlay(Circle().stroke(CGoPalette.border.opacity(scheme == .dark ? 0.25 : 1), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var placeholderBoard: some View {
        Group {
            switch kind {
            case .mainsign:
                VStack(spacing: 8) {
                    HStack(spacing: 10) {
                        Image(systemName: "arrow.right")
                            .font(.system(size: 26, weight: .bold))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("换乘 2号线").font(.system(size: 20, weight: .bold))
                            Text("Transfer to Line 2").font(.system(size: 12))
                        }
                    }
                    .foregroundColor(.white)
                }
                .frame(width: 300, height: 96)
                .background(Color(hex: "#092f52"))
                .clipShape(RoundedRectangle(cornerRadius: 6))
            case .wall:
                VStack(spacing: 0) {
                    ForEach(0..<3, id: \.self) { i in
                        Rectangle()
                            .fill(i == wallModule ? CGoPalette.accent.opacity(0.25) : Color(hex: "#092f52"))
                            .frame(width: 120, height: 52)
                            .overlay(
                                Text(["箭头", "信息", "底部"][i])
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(.white)
                            )
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 6))
            case .stasign:
                VStack(spacing: 6) {
                    Text("苹果园").font(.system(size: 30, weight: .bold))
                    Text("PINGGUOYUAN").font(.system(size: 13, weight: .medium))
                    Rectangle().fill(Color(hex: "#c23a30")).frame(height: 6)
                    Text("下一站：古城").font(.system(size: 13))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 24).padding(.vertical, 16)
                .background(Color(hex: "#092f52"))
                .clipShape(RoundedRectangle(cornerRadius: 6))
            }
        }
        .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
    }

    // Panel area: 素材 / 属性 tabs; stasign shows the 3-step wizard.
    private var panelArea: some View {
        VStack(spacing: 0) {
            if kind == .wall {
                Picker("", selection: $wallModule) {
                    Text("模块1 箭头").tag(0)
                    Text("模块2 信息").tag(1)
                    Text("模块3 底部").tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 12).padding(.top, 10)
            }
            if kind == .stasign {
                stasignWizard
            } else {
                Picker("", selection: $panelTab) {
                    Text("素材").tag(0)
                    Text("属性").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 12).padding(.top, 10)
                if panelTab == 0 {
                    materialList
                } else {
                    propertyPlaceholder
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var materialList: some View {
        List {
            Section {
                ForEach(kind.materialCategories, id: \.self) { cat in
                    Button { showLaterAlert = true } label: {
                        HStack {
                            Text(cat).foregroundColor(.primary)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(CGoPalette.mutedText)
                        }
                    }
                }
            } header: {
                Text("素材库")
            }
        }
        .listStyle(.insetGrouped)
    }

    private var propertyPlaceholder: some View {
        VStack(spacing: 8) {
            Image(systemName: "slider.horizontal.3")
                .font(.system(size: 26))
                .foregroundColor(CGoPalette.mutedText)
            Text("选中画布上的元素后在这里调整属性")
                .font(.system(size: 13))
                .foregroundColor(CGoPalette.mutedText)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 28)
    }

    // stasign 3-step wizard skeleton: 起步 → 本站 → 导向.
    private var stasignWizard: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                ForEach(["1 起步", "2 本站", "3 导向"], id: \.self) { step in
                    let idx = ["1 起步", "2 本站", "3 导向"].firstIndex(of: step) ?? 0
                    Text(step)
                        .font(.system(size: 13, weight: staStep == idx ? .semibold : .regular))
                        .foregroundColor(staStep == idx ? .white : CGoPalette.mutedText)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(staStep == idx ? CGoPalette.accent : CGoPalette.mutedText.opacity(0.12))
                        .clipShape(Capsule())
                        .onTapGesture { staStep = idx }
                }
            }
            .padding(.top, 12)
            List {
                switch staStep {
                case 0:
                    Section("起步") {
                        wizardRow("城市模板", value: "北京地铁")
                        wizardRow("导入车站", value: "")
                    }
                case 1:
                    Section("本站") {
                        wizardRow("中文站名", value: "苹果园")
                        wizardRow("英文站名", value: "Pingguoyuan")
                        wizardRow("主线路色", value: "")
                        wizardRow("终点站", value: "否")
                    }
                default:
                    Section("导向") {
                        wizardRow("下一站", value: "古城")
                        wizardRow("方向", value: "")
                    }
                }
            }
            .listStyle(.insetGrouped)
        }
    }

    private func wizardRow(_ title: String, value: String) -> some View {
        Button { showLaterAlert = true } label: {
            HStack {
                Text(title).foregroundColor(.primary)
                Spacer()
                if !value.isEmpty {
                    Text(value).foregroundColor(CGoPalette.mutedText)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(CGoPalette.mutedText)
            }
        }
    }

    // Bottom status bar: 游客 / 尺寸 / 配色 / 缩放 (original editors).
    private var statusBar: some View {
        HStack(spacing: 14) {
            statusItem("person.crop.circle", "游客")
            statusItem("aspectratio", "自动尺寸")
            statusItem("paintpalette", "默认配色")
            Spacer()
            statusItem("magnifyingglass", "100%")
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(cardBG)
        .overlay(Rectangle().frame(height: 1).foregroundColor(CGoPalette.border.opacity(scheme == .dark ? 0.25 : 1)), alignment: .top)
    }

    private func statusItem(_ glyph: String, _ text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: glyph).font(.system(size: 12))
            Text(text).font(.system(size: 12))
        }
        .foregroundColor(CGoPalette.mutedText)
    }
}

// Grid backdrop for the designer canvas.
struct CGoGridBackground: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Canvas { ctx, size in
            let step: CGFloat = 24
            let line = Color.gray.opacity(scheme == .dark ? 0.22 : 0.16)
            var path = Path()
            var x: CGFloat = 0
            while x <= size.width {
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
                x += step
            }
            var y: CGFloat = 0
            while y <= size.height {
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
                y += step
            }
            ctx.stroke(path, with: .color(line), lineWidth: 1)
        }
        .background(scheme == .dark ? Color(hex: "#101012") : Color(hex: "#eef2f7"))
    }
}
