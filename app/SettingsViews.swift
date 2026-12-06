import SwiftUI
import PhotosUI
import UIKit
import WebKit
import SafariServices
import LinkPresentation

// MARK: - Native Settings pages (SDK 27.2 Apple UI, SwiftUI) — 26H08 sync
//
// Structure mirrors the test-line 26H06 web Settings (#moreSheet):
// account card first, then ONE fused card — 切换城市 → 通用 → 定位 →
// 隐私政策 → 功能介绍 → 即将开通 → 里程排名 → 客流 → 简报 → 车型检索 →
// 预留检索 → 关于. Every row is a real NavigationLink push (the web's fake-push
// stacking bug cannot occur here). Row icons are the test line's own
// tile artwork (web/seticon-*.b64, decoded by build.sh to
// SetIcon*.png); the formal-line glyph PNGs (SettingsIcon*) remain
// only as a fallback for a row without a seticon. City rows use the
// city logos. Nothing is redrawn. All strings come from
// SettingsStrings (the web I18N triples, verbatim).

extension Color {
    init(hex: String) {
        var h = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if h.hasPrefix("#") { h.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: h).scanHexInt64(&v)
        let r = Double((v >> 16) & 0xFF) / 255, g = Double((v >> 8) & 0xFF) / 255, b = Double(v & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
    /// White or black text on a hex background (same luminance rule as the web's lineTextColor).
    static func textOn(hex: String) -> Color {
        var h = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if h.hasPrefix("#") { h.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: h).scanHexInt64(&v)
        let lum = (0.299 * Double((v >> 16) & 0xFF) + 0.587 * Double((v >> 8) & 0xFF) + 0.114 * Double(v & 0xFF)) / 255
        return lum > 0.6 ? .black : .white
    }
}

/// Format a flow number the way JS prints it (no trailing zeros).
func flowNum(_ v: Double?) -> String {
    guard let v = v else { return "" }
    if v == v.rounded() && abs(v) < 1e15 { return String(Int(v)) }
    var s = String(format: "%.4f", v)
    while s.hasSuffix("0") { s.removeLast() }
    if s.hasSuffix(".") { s.removeLast() }
    return s
}

struct CityLogoImage: View {
    let imageName: String
    var size: CGFloat = 28

    var body: some View {
        if let img = UIImage(named: imageName) {
            Image(uiImage: img)
                .resizable().scaledToFit().frame(width: size, height: size)
                .clipShape(Circle())
        } else {
            Circle().fill(Color.secondary.opacity(0.25))
                .frame(width: size, height: size)
                .overlay(Text("M").font(.system(size: size * 0.45, weight: .semibold)).foregroundColor(.secondary))
        }
    }
}

/// Test-line tile icon (web/seticon-*.b64 -> SetIcon*.png, 28pt,
/// 7pt corner radius like the web's .more-row-icon). Falls back to
/// the formal-line glyph template (SettingsIcon*) when no tile
/// exists for the row. `darkName` swaps by colour scheme.
struct SetIcon: View {
    @Environment(\.colorScheme) private var scheme
    let name: String
    var darkName: String? = nil
    var fallbackGlyph: String? = nil
    var size: CGFloat = 28
    var body: some View {
        let imgName = (scheme == .dark ? (darkName ?? name) : name)
        if let img = UIImage(named: imgName) {
            Image(uiImage: img).resizable().scaledToFit()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: 7))
        } else if let fb = fallbackGlyph, let img = UIImage(named: fb) {
            Image(uiImage: img).renderingMode(.template)
                .resizable().scaledToFit().frame(width: size, height: size)
                .foregroundColor(scheme == .dark ? Color(hex: "#e9e9ee") : Color(hex: "#3a3a3c"))
        } else {
            Color.clear.frame(width: size, height: size)
        }
    }
}

/// BETA pill (web .beta-badge).
struct BetaBadge: View {
    var body: some View {
        Text("BETA")
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 5).padding(.vertical, 1)
            .background(Color.orange)
            .clipShape(Capsule())
    }
}

// MARK: - Home

struct SettingsHomeView: View {
    @EnvironmentObject var store: SettingsStore
    @StateObject private var briefing = BriefingStore()

    var body: some View {
        List {
            // Fused card — row order identical to web 26H06.
            Section {
                NavigationLink(value: SettingsRoute.city) {
                    HStack(spacing: 12) {
                        CityLogoImage(imageName: SettingsData.cities.first(where: { $0.key == store.city })?.logoImageName ?? "BeijingLogo")
                        Text(SettingsData.cityName(store.city, lang: store.effectiveLanguage))
                    }
                }
                NavigationLink(value: SettingsRoute.general) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconGeneral", fallbackGlyph: "SettingsIconGeneral")
                        Text(store.t("more.general"))
                    }
                }
                NavigationLink(value: SettingsRoute.location) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconLocation")
                        Text(store.t("more.loc")).foregroundColor(.primary)
                        Spacer()
                        Text(store.locationStatusText()).foregroundColor(.secondary)
                    }
                }
                NavigationLink(value: SettingsRoute.privacy) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconPrivacy")
                        Text(store.t("more.privacy"))
                    }
                }
                NavigationLink(value: SettingsRoute.whatsNew) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconFeatures", fallbackGlyph: "SettingsIconWhatsNew")
                        Text(store.t("more.whatsnew.title")).foregroundColor(.primary)
                        Spacer()
                        Text(store.shortVersion).foregroundColor(.secondary)
                    }
                }
                NavigationLink(value: SettingsRoute.upcoming) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconUpcoming", fallbackGlyph: "SettingsIconUpcoming")
                        Text(store.t("more.upcoming")).foregroundColor(.primary)
                        Spacer()
                        Text(store.t("more.upcoming.count", vars: ["n": "\(SettingsData.upcoming(for: store.city).count)"]))
                            .foregroundColor(.secondary)
                    }
                }
                NavigationLink(value: SettingsRoute.ranking) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconMileage", fallbackGlyph: "SettingsIconRanking")
                        Text(store.t("more.ranking"))
                    }
                }
                NavigationLink(value: SettingsRoute.flow) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconFlow")
                        Text(store.t("more.flow"))
                    }
                }
                NavigationLink(value: SettingsRoute.briefing) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconBriefing", fallbackGlyph: "SettingsIconBriefing")
                        Text(store.t("more.briefing")).foregroundColor(.primary)
                        Spacer()
                        Text(briefing.updated).foregroundColor(.secondary)
                    }
                }
                NavigationLink(value: SettingsRoute.trains) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconTrains", fallbackGlyph: "SettingsIconTrains")
                        Text(store.t("more.trains"))
                    }
                }
                // 2026-12-02 (user): 预留检索 moved out of the Toolbox
                // to here, right under 车型检索.
                NavigationLink(value: SettingsRoute.reserved) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconReserved", darkName: "SetIconReservedDark")
                        Text(store.t("more.reserved")).foregroundColor(.primary)
                    }
                }
                // 2026-12-06 (user): 联系我们 right above 关于; all
                // contact channels live on its page (moved out of
                // About's second group the same day).
                NavigationLink(value: SettingsRoute.contact) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconContact")
                        Text(store.t("more.contact"))
                    }
                }
                NavigationLink(value: SettingsRoute.about) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconAbout", fallbackGlyph: "SettingsIconAbout")
                        Text(store.t("more.about"))
                    }
                }
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    if store.locationStatus == .denied || store.locationStatus == .restricted {
                        Text(store.t("more.loc.hint")).font(.footnote)
                    }
                }
            }
            // 2026-12-02: the fused card gained the 预留检索 row
            // (12 rows now); tighten row insets so the home still
            // fits one screen without scrolling (user 2026-11-29
            // 「不要上下滑动」).
            .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 20))
        }
        .navigationTitle(store.t("app.name"))
        .onAppear {
            store.refreshFromWeb()
            briefing.refresh()
        }
    }
}

// MARK: - City switcher (downloaded cities + download mechanism, 26E128 J)

// Language list (2026-11-30): 跟随系统 + the three explicit
// languages, checkmark on the current one. Picking goes through
// store.setLanguage -> web setLang -> langChanged -> native
// persists metro-lang / metro-lang-explicit, so the choice
// survives relaunch (web savedLang + native currentLang both
// restore it). System colours only — follows light/dark.
// LanguagePickerView (renamed 2026-11-30: plain LanguageView
// collides with the UIKit LanguageView: UIView in
// LanguageView.swift, which AppDelegate still uses for the
// web "openLanguage" post).
struct LanguagePickerView: View {
    @EnvironmentObject var store: SettingsStore

    var body: some View {
        List {
            Section {
                langRow(key: "system", title: store.t("more.lang.system"), detail: store.systemLangDisplayName())
                langRow(key: "zh-Hans", title: store.t("more.lang.hans"), detail: nil)
                langRow(key: "zh-Hant", title: store.t("more.lang.hant"), detail: nil)
                langRow(key: "en", title: store.t("more.lang.en"), detail: nil)
            }
        }
        .navigationTitle(store.t("more.lang"))
    }

    private func langRow(key: String, title: String, detail: String?) -> some View {
        Button(action: { store.setLanguage(key) }) {
            HStack(spacing: 12) {
                Text(title).foregroundColor(.primary)
                Spacer()
                if let detail = detail {
                    Text(detail).foregroundColor(.secondary)
                }
                if store.langPref == key {
                    Image(systemName: "checkmark").foregroundColor(.accentColor)
                }
            }
        }
    }
}

struct CityView: View {
    @EnvironmentObject var store: SettingsStore
    @State private var soonNote: String? = nil
    @State private var pollTimer: Timer? = nil

    var body: some View {
        List {
            Section {
                Text(store.t("map.downloadTitle")).font(.headline)
                Button(action: { store.downloadAllMaps() }) {
                    HStack {
                        Text(store.mapDownloadingAll ? store.t("map.downloadingShort") : store.t("map.downloadAll"))
                        Spacer()
                        // Size of the not-yet-downloaded maps (what
                        // tapping would fetch); hidden once all are in.
                        let remaining = store.remainingMapSizeText()
                        if !remaining.isEmpty {
                            Text(remaining).font(.footnote).foregroundColor(.secondary)
                        }
                    }
                }
                .disabled(store.mapDownloadingAll)
                Text(store.t("map.downloadedCount", vars: ["n": "\(store.downloadedMapCount())"]))
                    .font(.footnote).foregroundColor(.secondary)
            }
            Section(store.t("more.switchCity")) {
                ForEach(SettingsData.cities, id: \.key) { city in
                    HStack(spacing: 12) {
                        Button(action: {
                            // Every row switches at once (Beijing included;
                            // its map-type choice lives on the map page).
                            store.setCity(city.key)
                        }) {
                            HStack(spacing: 12) {
                                CityLogoImage(imageName: city.logoImageName)
                                Text(store.effectiveLanguage == .english ? city.nameEn :
                                     (store.effectiveLanguage == .zhHant ? city.nameHant : city.nameHans))
                                    .foregroundColor(.primary)
                                Spacer()
                                if store.city == city.key {
                                    Image(systemName: "checkmark").foregroundColor(.accentColor)
                                }
                            }
                        }
                        // Map file size (download cost / stored size
                        // once ready), from the bundled manifest.
                        let size = store.mapSizeText(for: city.key)
                        if !size.isEmpty {
                            Text(size).font(.footnote).foregroundColor(.secondary)
                        }
                        downloadButton(for: city.key)
                    }
                }
            }
            Section(store.t("more.citiesSoon")) {
                ForEach(SettingsData.soonCities.indices, id: \.self) { idx in
                    let city = SettingsData.soonCities[idx]
                    Button(action: {
                        // Web showSoonCity: grey row, tap shows the note 2.5s.
                        soonNote = city.name
                        Task {
                            try? await Task.sleep(nanoseconds: 2_500_000_000)
                            if soonNote == city.name { soonNote = nil }
                        }
                    }) {
                        HStack(spacing: 12) {
                            if let stem = city.logoStem, let img = UIImage(named: "SoonLogo_\(stem)") {
                                Image(uiImage: img).resizable().scaledToFit().frame(width: 28, height: 28)
                                    .clipShape(Circle()).grayscale(1.0).opacity(0.6)
                            } else {
                                Circle().fill(Color.secondary.opacity(0.25)).frame(width: 28, height: 28)
                                    .overlay(Text("M").font(.system(size: 13, weight: .semibold)).foregroundColor(.secondary))
                            }
                            Text(city.name).foregroundColor(.secondary)
                        }
                    }
                }
                if let note = soonNote {
                    Text(store.t("more.citiesSoonNote", vars: ["c": note]))
                        .font(.footnote).foregroundColor(.secondary)
                }
            }
        }
        .navigationTitle(store.t("more.switchCity"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            store.fetchMapState()
            // Keep download states fresh while this page is up.
            pollTimer?.invalidate()
            pollTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { _ in
                store.fetchMapState()
            }
        }
        .onDisappear { pollTimer?.invalidate(); pollTimer = nil }
    }

    /// Per-city map button (web .more-city-dl states): ready -> 删除,
    /// loading -> 下载中， error -> 重试， else 下载. Beijing only gets
    /// the button once its map is ready (web slot rule).
    @ViewBuilder
    private func downloadButton(for key: String) -> some View {
        let state = store.mapState[key] ?? ""
        if key != "bj" || state == "ready" {
            if state == "ready" {
                Button(store.t("map.delete")) { store.deleteCityMap(key) }
                    .font(.subheadline).foregroundColor(.red)
                    .buttonStyle(.borderless)
            } else if state == "loading" {
                Text(store.t("map.downloadingShort")).font(.subheadline).foregroundColor(.secondary)
            } else {
                Button(state == "error" ? store.t("map.retry") : store.t("map.download")) {
                    store.downloadCityMap(key)
                }
                .font(.subheadline)
                .buttonStyle(.borderless)
            }
        }
    }
}

// MARK: - General

struct GeneralView: View {
    @EnvironmentObject var store: SettingsStore
    // City engine for the armed alert's line badge (same
    // flowLineChip lookup as the Siri page card).
    @State private var engine: TransferEngine?
    // Local mirror of the armed state for the last-train
    // notification switch. A derived Binding (get =
    // lastTrainAlert != nil) made SwiftUI swallow the flip-on
    // set call when the underlying value did not change, so
    // the entry flow never ran (device report #234: 关闭之后
    // 再打开不跳转）. A real @State + onChange fires reliably.
    @State private var alertSwitch = false
    // In-app last-train picker sheet (2026-12-02, user: 不要
    // 跳转快捷指令）: shown when the switch flips on with
    // nothing armed (permission first); cancelling snaps the
    // switch back off (sheet onDismiss below).
    @State private var showAlertPicker = false

    var body: some View {
        List {
            // Download switches first (user 2026-12-06:
            // 这两个放最上面）.
            Section {
                HStack(spacing: 12) {
                    SetIcon(name: "SetIconCellular")
                    Toggle(store.t("more.cellularDl"), isOn: Binding(
                        get: { store.allowCellular },
                        set: { store.setAllowCellular($0) }
                    ))
                }
                HStack(spacing: 12) {
                    SetIcon(name: "SetIconWifi")
                    Toggle(store.t("more.wifiDl"), isOn: Binding(
                        get: { store.allowWifi },
                        set: { store.setAllowWifi($0) }
                    ))
                }
            }
            Section {
                HStack { Text(store.t("app.name")) }
                HStack {
                    Text(store.t("more.version", vars: ["v": store.shortVersion]))
                        .foregroundColor(.primary)
                    Spacer()
                }
            }
            Section {
                // Appearance reuses the existing native AppearanceView
                // (theme + timed schedule + Liquid Glass module).
                Button(action: { store.presentAppearance() }) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconAppearance")
                        Text(store.t("more.appearance")).foregroundColor(.primary)
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote).foregroundColor(.secondary)
                    }
                }
                // Language picker (2026-11-30, user: App 内无法修改
                // 语言）: pushes the language list; the choice goes
                // through store.setLanguage -> web setLang ->
                // langChanged -> native persists metro-lang.
                NavigationLink(value: SettingsRoute.language) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconLanguage")
                        Text(store.t("more.lang")).foregroundColor(.primary)
                        Spacer()
                        Text(store.langDisplayName()).foregroundColor(.secondary)
                    }
                }
                NavigationLink(value: SettingsRoute.siri) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconSiri", darkName: "SetIconSiriDark")
                        Text(store.t("more.siri")).foregroundColor(.primary)
                    }
                }
                // 实时测速 (2026-12-06): native GPS speedometer.
                // Entry lives on this secondary page — the
                // Settings home must stay one screen (user
                // rule), and the old toolbox entry was removed
                // in 26A21.
                NavigationLink(value: SettingsRoute.speedometer) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconSpeedometer")
                        Text(store.t("speed.title")).foregroundColor(.primary)
                    }
                }
                // 设计工具 (2026-12-06, user): offline MainSign
                // package entry moved out of the Toolbox to here
                // (Settings home stays one screen); BETA badge
                // kept. Icon is the user's blue wrench/train
                // artwork (seticon-test, cut out 2026-12-06).
                NavigationLink(value: SettingsRoute.tool(tool: .vitool)) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconTest")
                        Text(store.t("more.test")).foregroundColor(.primary)
                        BetaBadge()
                    }
                }
                // 规划线网图 (2026-12-06, user): Beijing 2026-end
                // planning map (RMP export incl. Line 22 etc.).
                // Tap downloads the SVG (web 'plan' map type,
                // cached) and previews it on the line-map page —
                // view only: unopened stations never enter the
                // system (no search/routing/memo). BETA badge.
                Button(action: { store.openPlanMap() }) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconPlanMap")
                        Text(store.t("more.planmap")).foregroundColor(.primary)
                        BetaBadge()
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote).foregroundColor(.secondary)
                    }
                }
                // 信息通知 (2026-12-06, user): service notices
                // list (same service-alerts.json as the timetable
                // cards), pull-to-refresh.
                NavigationLink(value: SettingsRoute.notice) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconNotice")
                        Text(store.t("more.notice")).foregroundColor(.primary)
                    }
                }
                // 票价提示 (2026-12-06, user): per-city fare
                // rules; follows the current city.
                NavigationLink(value: SettingsRoute.fareTip) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconFareTip")
                        Text(store.t("more.faretip")).foregroundColor(.primary)
                    }
                }
                // Last-train notification switch: on = an alert is
                // armed; flipping off cancels it. Flipping on
                // with nothing armed asks permission, then opens
                // the in-app picker （线路 -> 车站 -> 方向，
                // LastTrainAlertPickerView below) and arms the
                // picked departure directly — no jump to
                // Shortcuts (2026-12-02, user: 不要跳转快捷指令；
                // the Siri/Shortcuts path still arms the same
                // shared state). The switch is the only control
                // on the row; the row itself no longer taps.
                HStack(spacing: 12) {
                    SetIcon(name: "SetIconLastTrain")
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.t("siri.notif")).foregroundColor(.primary)
                        if let alert = store.lastTrainAlert {
                            HStack(spacing: 6) {
                                alertLineBadge(alert.line)
                                Text(alert.station).font(.subheadline).foregroundColor(.secondary)
                                Text(store.t("siri.notif.current",
                                             vars: ["dir": alert.dir, "time": alert.time]))
                                    .font(.subheadline).foregroundColor(.secondary)
                            }
                        } else if store.notifStatus == .denied {
                            Text(store.t("siri.notif.denied")).font(.subheadline).foregroundColor(.secondary)
                        }
                    }
                    Spacer()
                    Toggle("", isOn: $alertSwitch)
                    .labelsHidden()
                    .accessibilityLabel(store.t("siri.notif"))
                    .onChange(of: alertSwitch) { on in
                        // Act only on a real mismatch with the
                        // store, so programmatic syncs (below)
                        // and the snap-back echo are no-ops.
                        if on {
                            if store.lastTrainAlert == nil {
                                // Permission first, then the
                                // in-app picker (2026-12-02: no
                                // jump to Shortcuts). Denied ->
                                // switch back off; the row shows
                                // siri.notif.denied. The switch
                                // stays on while picking; the
                                // sheet's onDismiss snaps it back
                                // if nothing got armed.
                                store.requestNotifPermission { granted in
                                    if granted {
                                        showAlertPicker = true
                                    } else {
                                        alertSwitch = false
                                    }
                                }
                            }
                        } else if store.lastTrainAlert != nil {
                            store.cancelLastTrainAlert()
                        }
                    }
                    .onChange(of: store.lastTrainAlert != nil) { armed in
                        alertSwitch = armed
                    }
                }
                // Route-detail 查看结构图 (cube) button switch
                // (2026-12-04): off hides the cube button on the
                // route-detail summary card (native + web detail);
                // the badge chain reclaims its trailing padding.
                HStack(spacing: 12) {
                    SetIcon(name: "SetIconStructure", fallbackGlyph: "SettingsIconStructure")
                    Toggle(store.t("more.routeStructBtn"), isOn: Binding(
                        get: { store.showRouteStructButton },
                        set: { store.setShowRouteStructButton($0) }
                    ))
                }
            }
            Section {
                Button(action: { store.clearCache() }) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconClearCache")
                        Text(store.t("more.cache")).foregroundColor(.primary)
                        Spacer()
                        if store.cacheCleared {
                            Text(store.t("more.cache.cleared")).foregroundColor(.secondary)
                        }
                        Image(systemName: "chevron.right").font(.footnote).foregroundColor(.secondary)
                    }
                }
            } footer: {
                Text(store.t("more.cache.note")).font(.footnote)
            }
        }
        .navigationTitle(store.t("more.general"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            store.refreshFromWeb()
            store.refreshNotifStatus()
            store.refreshLastTrainAlert()
            alertSwitch = store.lastTrainAlert != nil
            NativeCityDataCache.shared.load(store.city) { data in
                if let data = data {
                    engine = TransferEngine(data: data, lang: store.effectiveLanguage)
                }
            }
        }
        .sheet(isPresented: $showAlertPicker, onDismiss: {
            // Cancelled, or armed too close to departure to
            // store anything: nothing armed -> switch back off.
            if store.lastTrainAlert == nil { alertSwitch = false }
        }) {
            LastTrainAlertPickerView(engine: engine)
                .environmentObject(store)
        }
    }

    /// Official-colour line badge for the armed alert's line
    /// (same flowLineChip lookup as the Siri page card; unknown
    /// lines get the grey fallback chip). Empty until the city
    /// data loads.
    @ViewBuilder private func alertLineBadge(_ name: String) -> some View {
        if let e = engine {
            let chip = e.flowLineChip(name)
            LineBadgeView(parts: e.badgeParts(lineKey: chip.key,
                                              lineName: chip.key.isEmpty ? name : nil),
                          colorHex: chip.color, textHex: chip.text)
        }
    }
}

// MARK: - Last-train alert picker (in-app, 2026-12-02)

/// In-app last-train alert picker (2026-12-02, user: 不要跳转
/// 快捷指令）: 线路 -> 车站 -> 方向 from the current city's
/// bundled data (engine line order + ordered stations;
/// directions from the first/last timetable via
/// SubwayTimetable.lastTrainsToday). Picking a direction arms
/// that exact departure through the same SubwayNotify
/// scheduling as the Siri path (SettingsStore.armLastTrainAlert)
/// and dismisses; cancelling leaves nothing armed and the
/// switch snaps back off (GeneralView sheet onDismiss).
struct LastTrainAlertPickerView: View {
    @EnvironmentObject var store: SettingsStore
    @Environment(\.dismiss) private var dismiss
    let engine: TransferEngine?
    @State private var loadedEngine: TransferEngine?
    @State private var arming = false

    private var eng: TransferEngine? { engine ?? loadedEngine }

    var body: some View {
        NavigationStack {
            Group {
                if let e = eng {
                    lineList(e)
                } else {
                    ProgressView()
                }
            }
            .navigationTitle(store.t("siri.notif"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.t("search.cancel")) { dismiss() }
                }
            }
        }
        .onAppear {
            if eng == nil {
                NativeCityDataCache.shared.load(store.city) { data in
                    if let data = data {
                        loadedEngine = TransferEngine(data: data, lang: store.effectiveLanguage)
                    }
                }
            }
        }
    }

    /// Lines of the current city that actually have last-train
    /// data (SubwayTimetable.lineKeys), in engine display order.
    @ViewBuilder private func lineList(_ e: TransferEngine) -> some View {
        let ttKeys = Set(SubwayTimetable.lineKeys(city: store.city))
        let keys = e.data.lineOrder.filter {
            ttKeys.contains($0) && !(e.data.lines[$0]?.stations.isEmpty ?? true)
        }
        List {
            ForEach(keys, id: \.self) { key in
                if let line = e.data.lines[key] {
                    NavigationLink(destination: stationList(e, lineKey: key, line: line)) {
                        HStack(spacing: 10) {
                            LineBadgeView(parts: e.badgeParts(lineKey: key, lineName: nil),
                                          colorHex: line.color,
                                          textHex: e.lineTextColor(line.color, key))
                            Text(line.name.isEmpty ? key : line.name).foregroundColor(.primary)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private func stationList(_ e: TransferEngine, lineKey: String, line: TransferLine) -> some View {
        List {
            ForEach(line.stations, id: \.self) { station in
                NavigationLink(destination: directionList(e, lineKey: lineKey, line: line, station: station)) {
                    Text(station).foregroundColor(.primary)
                }
            }
        }
        .navigationTitle(line.name.isEmpty ? lineKey : line.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Directions of the picked line at the picked station,
    /// from the first/last timetable (current service day).
    /// Directions whose last train already left are shown
    /// greyed with 末班车已过 and cannot be picked.
    @ViewBuilder private func directionList(_ e: TransferEngine, lineKey: String, line: TransferLine, station: String) -> some View {
        let dirs = SubwayTimetable.lastTrainsToday(city: store.city, station: station, lineKey: lineKey)
        List {
            if dirs.isEmpty {
                Text(store.t("siri.notif.noData")).foregroundColor(.secondary)
            } else {
                ForEach(Array(dirs.enumerated()), id: \.offset) { _, d in
                    let passed = d.date <= Date()
                    Button(action: { arm(station: station, lineKey: lineKey, dir: d.dir, time: d.time, date: d.date) }) {
                        HStack(spacing: 6) {
                            LineBadgeView(parts: e.badgeParts(lineKey: lineKey, lineName: nil),
                                          colorHex: line.color,
                                          textHex: e.lineTextColor(line.color, lineKey))
                            Text(store.t("siri.notif.current", vars: ["dir": d.dir, "time": d.time]))
                                .foregroundColor(passed ? .secondary : .primary)
                            Spacer()
                            if passed {
                                Text(store.t("tr.op.over")).font(.subheadline).foregroundColor(.secondary)
                            }
                        }
                    }
                    .disabled(passed || arming)
                }
            }
        }
        .navigationTitle(store.t("siri.notif.pickDir"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func arm(station: String, lineKey: String, dir: String, time: String, date: Date) {
        guard !arming else { return }
        arming = true
        // Stored line is the display name, same as the Siri
        // path stores (SubwayTimetable.lineName).
        let lineName = SubwayTimetable.lineName(city: store.city, key: lineKey)
        store.armLastTrainAlert(station: station, line: lineName, dir: dir, time: time, date: date) { _ in
            arming = false
            dismiss()
        }
    }
}

// MARK: - Location (sub-page per 26H06: permission + smart nearby)

struct LocView: View {
    @EnvironmentObject var store: SettingsStore

    var body: some View {
        List {
            Section {
                Button(action: {
                    if store.locationStatus == .denied || store.locationStatus == .restricted {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } else {
                        store.requestLocation()
                    }
                }) {
                    HStack {
                        Text(store.t("more.loc.perm")).foregroundColor(.primary)
                        Spacer()
                        Text(store.locationStatusText()).foregroundColor(.secondary)
                        Image(systemName: "chevron.right").font(.footnote).foregroundColor(.secondary)
                    }
                }
            } footer: {
                if store.locationStatus == .denied || store.locationStatus == .restricted {
                    Text(store.t("more.loc.hint")).font(.footnote)
                }
            }
            Section {
                // Real UISwitch (SwiftUI Toggle). No web slot, no frame
                // sync — the 26E124 slot class of bug cannot occur.
                Toggle(store.t("more.nearbySmart"), isOn: Binding(
                    get: { store.nearbySmart },
                    set: { store.setNearbySmart($0) }
                ))
            } footer: {
                Text(store.t("more.nearbySmart.desc")).font(.footnote)
            }
        }
        .navigationTitle(store.t("more.loc"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { store.refreshFromWeb() }
    }
}

// MARK: - Legal documents (privacy policy / user agreement / SDK list /
// data sources / copyright — all share the same block format)

struct LegalDocView: View {
    @EnvironmentObject var store: SettingsStore
    let bodyKey: String
    let titleKey: String

    // The document text is one string with blank-line-separated blocks:
    // title, "updated" line, then "N. Heading\nbody" sections. Render
    // each section as its own List section so headings read as
    // headings (semibold) instead of one undifferentiated text blob.
    private var blocks: [String] {
        store.t(bodyKey)
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private var updatedLine: String? {
        blocks.dropFirst().first
    }

    private var sections: [(heading: String, body: String)] {
        blocks.dropFirst(2).map { block in
            let lines = block.components(separatedBy: "\n")
            let heading = lines.first ?? ""
            let body = lines.dropFirst().joined(separator: "\n")
            return (heading, body)
        }
    }

    var body: some View {
        List {
            if let updated = updatedLine {
                Section {
                    Text(updated)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }
            ForEach(sections.indices, id: \.self) { i in
                Section {
                    Text(sections[i].body)
                        .font(.body)
                        .lineSpacing(5)
                        .padding(.vertical, 2)
                } header: {
                    Text(sections[i].heading)
                        .font(.headline)
                        .foregroundColor(.primary)
                        .textCase(nil)
                }
            }
        }
        .navigationTitle(store.t(titleKey))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - What's New

struct WhatsNewView: View {
    @EnvironmentObject var store: SettingsStore

    var body: some View {
        List {
            ForEach(SettingsData.releaseNotes, id: \.version) { rel in
                NavigationLink(value: SettingsRoute.whatsNewDetail(version: rel.version)) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.t("more.rel.title", vars: ["v": rel.version])).font(.headline)
                        Text(rel.date).font(.subheadline).foregroundColor(.secondary)
                    }
                }
            }
        }
        .navigationTitle(store.t("more.whatsnew.title"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct WhatsNewDetailView: View {
    @EnvironmentObject var store: SettingsStore
    let release: SettingsData.ReleaseNote

    var body: some View {
        List {
            ForEach(release.lines.indices, id: \.self) { i in
                Text(release.lines[i][store.effectiveLanguage.i18nIndex])
                    .font(.body).padding(.vertical, 2)
            }
        }
        .navigationTitle(store.t("more.whatsnew.title"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Upcoming

struct UpcomingView: View {
    @EnvironmentObject var store: SettingsStore
    private var lines: [SettingsData.UpcomingLine] { SettingsData.upcoming(for: store.city) }

    var body: some View {
        List {
            Section(SettingsData.cityName(store.city, lang: store.effectiveLanguage)) {
                if lines.isEmpty {
                    Text(store.t("more.upcoming.none")).foregroundColor(.secondary)
                }
                ForEach(lines, id: \.key) { line in
                    HStack(spacing: 12) {
                        LineBadgeView(parts: badgeParts(for: line),
                                      colorHex: line.colorHex,
                                      textHex: badgeTextHex(for: line))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.t("upcoming.\(line.key)")).font(.headline)
                            Text(metaText(for: line)).font(.subheadline).foregroundColor(.secondary)
                        }
                        Spacer()
                        Text(store.t("upcoming.date.\(line.dateKey)"))
                            .font(.subheadline).foregroundColor(.secondary)
                    }
                    .padding(.vertical, 2)
                }
            }
            if store.city == "bj" {
                Section { Text(store.t("upcoming.note.bjjx")).font(.footnote).foregroundColor(.secondary) }
            }
            if store.city == "sh" {
                Section { Text(store.t("upcoming.note.sh22")).font(.footnote).foregroundColor(.secondary) }
            }
        }
        .navigationTitle(store.t("more.upcoming"))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Official badge parts for an upcoming line (user 2026-12-02:
    /// same plates as the rest of the app, e.g. Beijing Line 22's
    /// pink plate — big number, 号线 top-right, Line 22 bottom-right).
    /// Numbered lines split into number / 号线 / Line N; letter lines
    /// (R1 京雄快线 / S5 / Z2) render as named plates (Chinese over
    /// English, English names from the localized titles).
    private func badgeParts(for line: SettingsData.UpcomingLine) -> BadgeParts {
        let b = line.badge
        if !b.isEmpty, b.allSatisfy({ $0.isNumber }) {
            var top = "号线"
            if store.effectiveLanguage == .zhHant { top = transferToHant(top) }
            return BadgeParts(left: b, top: top, bottom: "Line " + b, named: false)
        }
        let named: (cn: String, en: String)
        switch line.key {
        case "bjjx": named = ("京雄快线", "Jingxiong Express")
        case "cdS5": named = ("S5线", "S5 Line")
        case "tjZ2": named = ("Z2线", "Z2 Line")
        default: named = (b, "Line " + b)
        }
        var cn = named.cn
        if store.effectiveLanguage == .zhHant { cn = transferToHant(cn) }
        return BadgeParts(left: cn, top: "", bottom: named.en, named: true)
    }

    /// Badge text colour: dark blue on light plates (the official
    /// plates, e.g. Beijing Line 22), white on dark ones — same
    /// luminance rule as the app's other badges.
    private func badgeTextHex(for line: SettingsData.UpcomingLine) -> String {
        var h = line.colorHex
        if h.hasPrefix("#") { h.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: h).scanHexInt64(&v)
        let lum = (0.299 * Double((v >> 16) & 0xFF) + 0.587 * Double((v >> 8) & 0xFF) + 0.114 * Double(v & 0xFF)) / 255
        return lum > 0.6 ? "#0C2C54" : "#ffffff"
    }

    private func metaText(for line: SettingsData.UpcomingLine) -> String {
        var parts: [String] = []
        if !line.km.isEmpty { parts.append("\(line.km) km") }
        if !line.stations.isEmpty {
            parts.append(store.t("upcoming.meta.stations", vars: ["n": line.stations]))
        }
        if !line.interchanges.isEmpty {
            parts.append(store.t("upcoming.meta.interchanges", vars: ["n": line.interchanges]))
        }
        if line.approx, let first = parts.first { parts[0] = "≈" + first }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Mileage ranking

struct RankingView: View {
    @EnvironmentObject var store: SettingsStore

    var body: some View {
        List {
            ForEach(SettingsData.ranking, id: \.rank) { row in
                HStack(spacing: 12) {
                    Text("\(row.rank)").font(.headline).frame(width: 28, alignment: .trailing)
                        .foregroundColor(row.rank <= 3 ? .accentColor : .primary)
                    if let key = row.cityKey.isEmpty ? nil : row.cityKey,
                       let city = SettingsData.cities.first(where: { $0.key == key }) {
                        CityLogoImage(imageName: city.logoImageName, size: 28)
                    } else if let stem = SettingsData.soonCities.first(where: { $0.name == row.name })?.logoStem,
                              let img = UIImage(named: "SoonLogo_\(stem)") {
                        // Web rankLogoFor: cities without a supported key
                        // show their More-cities logo, greyed.
                        Image(uiImage: img).resizable().scaledToFit().frame(width: 28, height: 28)
                            .clipShape(Circle()).grayscale(1.0).opacity(0.6)
                    } else {
                        Circle().fill(Color.secondary.opacity(0.25)).frame(width: 28, height: 28)
                            .overlay(Text("M").font(.system(size: 13, weight: .semibold)).foregroundColor(.secondary))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.cityKey.isEmpty ? row.name : SettingsData.cityName(row.cityKey, lang: store.effectiveLanguage))
                            .font(.headline)
                        // 2026-12-05 user: ranking rows show rank + logo +
                        // city + km only; the source line is not rendered
                        // (row.source/date/note data kept in SettingsData).
                    }
                    Spacer()
                    Text(store.t("ranking.km", vars: ["n": row.km])).font(.headline)
                }
                .padding(.vertical, 2)
            }
            Section {
                Text(store.t("ranking.cutoff", vars: ["d": SettingsData.rankingCutoff]))
                    .font(.footnote).foregroundColor(.secondary)
                Text(store.t("ranking.note")).font(.footnote).foregroundColor(.secondary)
            }
        }
        .navigationTitle(store.t("more.ranking"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Passenger flow (客流) — current city only (26H05 rule)

struct FlowView: View {
    @EnvironmentObject var store: SettingsStore
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @StateObject private var flow = FlowStore()
    /// 截长图 (2026-12-06): rendered long image awaiting the
    /// share sheet; failure surfaces as an alert, never silent.
    @State private var flowSharePayload: FlowLongSharePayload?
    @State private var flowShareFailed = false
    @State private var flowRendering = false
    // Line badges in the 昨日各线客流 list need the city's line
    // colours/names — same TransferEngine the timetable/search
    // tabs build from NativeCityDataCache.
    @State private var engine: TransferEngine?

    var body: some View {
        List {
            if let entry = flow.city(for: store.city) {
                flowSections(entry)
            }
            Section {
                Text(store.t("flow.note")).font(.footnote).foregroundColor(.secondary)
            }
        }
        .navigationTitle(store.t("more.flow"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                // 截长图 (2026-12-06): same icon-only glass circle
                // as the refresh button beside it.
                Button(action: { shareFlowLongImage() }) {
                    if flowRendering {
                        ProgressView()
                    } else {
                        Image(systemName: "square.and.arrow.up")
                            .font(.body.weight(.semibold))
                    }
                }
                .disabled(flowRendering || flow.city(for: store.city) == nil)
                .accessibilityLabel(store.t("flow.shareLong"))
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                // Icon-only (2026-12-01 fix): the text label rendered
                // as an oversized glass capsule sitting above the
                // back button and clipped by the status bar. An
                // icon item gets the same glass circle as the back
                // button, at the same nav-bar height (same pattern
                // as the route-detail walk button).
                Button(action: { flow.refreshDaily() }) {
                    if flow.refreshing {
                        ProgressView()
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.body.weight(.semibold))
                    }
                }
                .disabled(flow.refreshing)
                .accessibilityLabel(store.t("flow.refresh"))
            }
        }
        .sheet(item: $flowSharePayload) { payload in
            FlowLongActivityView(items: payload.items, subject: payload.subject)
        }
        .alert(store.t("flow.shareFailed"), isPresented: $flowShareFailed) {
            Button(store.t("native.done")) {}
        }
        .onAppear {
            flow.refreshDaily()
            NativeCityDataCache.shared.load(store.city) { data in
                if let data = data {
                    engine = TransferEngine(data: data, lang: store.effectiveLanguage)
                }
            }
        }
    }

    /// All flow sections for one city — shared verbatim between
    /// the on-screen List and the 截长图 export render, so the
    /// long image always carries exactly what the page shows
    /// （昨日客流/昨日各线/日均/本周平均/本周各线/走势图/全年/
    /// 单日最高/各线日均/最繁忙车站）.
    @ViewBuilder private func flowSections(_ entry: (city: FlowCity, rank: Int)) -> some View {
        let f = entry.city
        Section {
                    HStack(spacing: 12) {
                        CityLogoImage(imageName: SettingsData.cities.first(where: { $0.key == f.key })?.logoImageName ?? "BeijingLogo")
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(SettingsData.cityName(f.key, lang: store.effectiveLanguage)).font(.headline)
                                Text(store.t("flow.current"))
                                    .font(.caption).foregroundColor(.accentColor)
                            }
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            HStack(spacing: 4) {
                                Text(store.t("flow.wanDay", vars: ["n": flowNum(f.dailyAvgWan)])).font(.headline)
                                if f.dailyAvgDerived == true {
                                    Text(store.t("flow.derived")).font(.caption).foregroundColor(.secondary)
                                }
                            }
                            Text(f.dailyAvgPeriod ?? "").font(.footnote).foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                }
                Section {
                    // 昨日线网客流在最前 (2026-12-06): yesterday's
                    // network total first, then its per-line bars,
                    // then the daily average and week average.
                    if let d = flow.daily[f.key] {
                        flowKV(store.t("flow.yesterday"), store.t("flow.wanDay", vars: ["n": flowNum(d.dailyWan)]),
                               sub: d.date ?? "")
                    }
                    if let d = flow.daily[f.key], let dlines = d.lines, !dlines.isEmpty {
                        Text(store.t("flow.yesterdayLines")).font(.subheadline).foregroundColor(.secondary)
                        let dmax = dlines.compactMap(\.dailyWan).max() ?? 0
                        ForEach(dlines, id: \.line) { ln in
                            flowBarRow(name: ln.line, value: ln.dailyWan, maxValue: dmax,
                                       valueText: store.t("flow.wan", vars: ["n": flowNum(ln.dailyWan)]))
                        }
                    }
                    flowKV(store.t("flow.daily"), store.t("flow.wanDay", vars: ["n": flowNum(f.dailyAvgWan)]),
                           sub: f.dailyAvgPeriod ?? "", derived: f.dailyAvgDerived == true)
                    // 本周平均客流 (2026-12-06): average of this
                    // week's history entries (Monday → latest data
                    // day). History is appended daily by the
                    // daily-flow-sync cron (last 30 days kept);
                    // until 2 days of this week exist, show
                    // 数据积累中 instead of a one-day "average".
                    if let d = flow.daily[f.key] {
                        if let wa = weekAverage(d), wa.days >= 2 {
                            flowKV(store.t("flow.weekAvg"), store.t("flow.wanDay", vars: ["n": flowNum(wa.avg)]),
                                   sub: store.t("flow.weekAvgDays", vars: ["n": String(wa.days)]))
                            if !wa.lineAvgs.isEmpty {
                                Text(store.t("flow.weekAvgLines")).font(.subheadline).foregroundColor(.secondary)
                                let wmax = wa.lineAvgs.map(\.avg).max() ?? 0
                                ForEach(wa.lineAvgs, id: \.line) { la in
                                    flowBarRow(name: la.line, value: la.avg, maxValue: wmax,
                                               valueText: store.t("flow.wanDay", vars: ["n": flowNum(la.avg)]))
                                }
                            }
                        } else {
                            flowKV(store.t("flow.weekAvg"), store.t("flow.weekAvgPending"), sub: "")
                        }
                    }
                    // 客流走势折线图 (2026-12-06): daily totals
                    // from history (last 30 days, appended by
                    // the daily-flow-sync cron). Hand-drawn
                    // Path, not Swift Charts — build.sh links an
                    // explicit framework list (adding Charts
                    // would need a build.sh change) and it
                    // matches flowBarRow's hand-drawn bars. Total
                    // only, even where history carries per-line
                    // values (Beijing). Under 2 points there is
                    // no line to draw — same 数据积累中 placeholder
                    // as the week average.
                    if let d = flow.daily[f.key] {
                        let pts = trendPoints(d)
                        Text(store.t("flow.trend")).font(.subheadline).foregroundColor(.secondary)
                        if pts.count >= 2 {
                            FlowTrendChart(points: pts)
                        } else {
                            Text(store.t("flow.weekAvgPending")).font(.footnote).foregroundColor(.secondary)
                        }
                    }
                    if let yi = f.annualYi {
                        flowKV(store.t("flow.annual"), store.t("flow.yi", vars: ["n": flowNum(yi)]),
                               sub: f.annualYear.map(String.init) ?? "")
                    }
                    if let peak = f.peakDayWan {
                        flowKV(store.t("flow.peak"), store.t("flow.wan", vars: ["n": flowNum(peak)]),
                               sub: f.peakDayDate ?? "")
                    }
                    if let lines = f.lines, !lines.isEmpty {
                        Text(store.t("flow.lines")).font(.subheadline).foregroundColor(.secondary)
                        let lmax = lines.compactMap(\.dailyAvgWan).max() ?? 0
                        ForEach(lines, id: \.line) { ln in
                            flowBarRow(name: ln.line, value: ln.dailyAvgWan, maxValue: lmax,
                                       valueText: store.t("flow.wanDay", vars: ["n": flowNum(ln.dailyAvgWan)]),
                                       sub: ln.period ?? "")
                        }
                    }
                    if let busy = f.busiestStations, !busy.isEmpty {
                        Text(store.t("flow.stations")).font(.subheadline).foregroundColor(.secondary)
                        ForEach(busy, id: \.station) { bs in
                            HStack {
                                Text(bs.station)
                                if let p = bs.period, !p.isEmpty {
                                    Text(p).font(.footnote).foregroundColor(.secondary)
                                }
                                Spacer()
                                Text(store.t("flow.wanDay", vars: ["n": flowNum(bs.dailyWan)])).foregroundColor(.secondary)
                            }
                        }
                    }
                }
            }

    /// 截长图 (user 2026-12-06): render every flow section at
    /// full height into one long image and open the system
    /// share sheet （保存图像 to Photos included). Same
    /// mechanism as the Notes result share: measured offscreen,
    /// sliced + stitched when tall, scale 3 unless the pixel
    /// caps pull it down. Failure shows an alert — never a
    /// silent dead tap.
    @MainActor
    private func shareFlowLongImage() {
        guard let entry = flow.city(for: store.city) else { return }
        flowRendering = true
        defer { flowRendering = false }
        let exportView = VStack(alignment: .leading, spacing: 14) {
            flowSections(entry)
            Text(store.t("flow.note")).font(.footnote).foregroundColor(.secondary)
        }
        .padding(16)
        .frame(width: 390)
        .background(Color(.systemBackground))
        .environmentObject(store)
        .environment(\.colorScheme, colorScheme)
        .environment(\.dynamicTypeSize, dynamicTypeSize)
        let cityName = SettingsData.cityName(entry.city.key, lang: store.effectiveLanguage)
        let title = cityName + " " + store.t("more.flow")
        if let image = renderFlowLongImage(exportView, width: 390) {
            flowSharePayload = FlowLongSharePayload(
                items: [FlowLongImageItemSource(image: image, title: title)],
                subject: title + ".png")
        } else {
            flowShareFailed = true
        }
    }

    /// Long-image renderer copied from NotesView's
    /// renderLongResultImage (measured height, slice + stitch
    /// over 1200pt, scale 3 capped by 16000px height / 16MP).
    @MainActor
    private func renderFlowLongImage(_ exportView: some View, width: CGFloat) -> UIImage? {
        let host = UIHostingController(rootView: exportView)
        let fitting = host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
        let totalHeight = ceil(fitting.height)
        guard totalHeight > 0, totalHeight.isFinite else {
            let r = ImageRenderer(content: exportView)
            r.proposedSize = ProposedViewSize(width: width, height: nil)
            r.scale = 3
            if let img = r.uiImage { return img }
            let r1 = ImageRenderer(content: exportView)
            r1.proposedSize = ProposedViewSize(width: width, height: nil)
            r1.scale = 2
            return r1.uiImage
        }
        let byHeight = 16000.0 / totalHeight
        let byPixels = (16_000_000.0 / (width * totalHeight)).squareRoot()
        let renderScale = max(min(3.0, byHeight, byPixels), 0.25)
        if totalHeight <= 1200 {
            let r = ImageRenderer(content: exportView)
            r.proposedSize = ProposedViewSize(width: width, height: totalHeight)
            r.scale = renderScale
            if let img = r.uiImage { return img }
        }
        let sliceHeight: CGFloat = 1000
        var slices: [(y: CGFloat, image: UIImage)] = []
        var y: CGFloat = 0
        while y < totalHeight {
            let h = min(sliceHeight, totalHeight - y)
            let sliceView = exportView
                .frame(width: width, height: totalHeight, alignment: .top)
                .offset(y: -y)
                .frame(width: width, height: h, alignment: .top)
                .clipped()
            let r = ImageRenderer(content: sliceView)
            r.proposedSize = ProposedViewSize(width: width, height: h)
            r.scale = renderScale
            guard let img = r.uiImage else { return nil }
            slices.append((y, img))
            y += h
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = renderScale
        format.opaque = true
        let canvas = UIGraphicsImageRenderer(
            size: CGSize(width: width, height: totalHeight), format: format)
        return canvas.image { _ in
            for s in slices {
                s.image.draw(at: CGPoint(x: 0, y: s.y))
            }
        }
    }

    /// Official-colour line badge for a flow line name (web
    /// flowLineChip lookup via the engine; unknown lines get the
    /// grey fallback chip). Empty until the city data loads.
    @ViewBuilder private func lineBadge(_ name: String) -> some View {
        if let e = engine {
            let chip = e.flowLineChip(name)
            LineBadgeView(parts: e.badgeParts(lineKey: chip.key,
                                              lineName: chip.key.isEmpty ? name : nil),
                          colorHex: chip.color, textHex: chip.text)
        }
    }

    /// Bar-chart row for one line's flow (2026-12-05): badge, a
    /// line-coloured bar whose length is proportional to the
    /// value (max in the list = full width). Colour from the
    /// same flowLineChip lookup as the badge; grey fallback for
    /// unknown lines. Only rendered for cities that publish
    /// per-line data — total-only cities keep the plain total
    /// row, no invented split.
    ///
    /// Two-row layout (2026-12-06): badge/value/period on the
    /// first row, bar full-width on the second. The old single
    /// HStack squeezed the period text (the only non-fixedSize
    /// label) between fixed-size labels and the greedy
    /// GeometryReader bar, truncating e.g. 「2024年」 to
    /// 「202…」. Periods are not just a year — some cities carry
    /// long source notes (「2025全年日均（上海市交通委
    /// 《…》）」) — so a fixed width for the period would either
    /// still truncate those or crush the bar; giving the period
    /// the first row (wrapping to 2 lines) and the bar its own
    /// full-width row keeps every period complete and makes bar
    /// lengths directly comparable across rows.
    ///
    /// Value next to the badge, no line-name text (2026-12-06,
    /// user: 「客流显示放到图标的右侧」「不显示线名称」): the
    /// badge already carries the line number/name, so the row
    /// shows badge + value tight together, period (year) kept at
    /// the right end of the first row.
    private func flowBarRow(name: String, value: Double?, maxValue: Double,
                            valueText: String, sub: String = "") -> some View {
        let colorHex = engine?.flowLineChip(name).color ?? ""
        let ratio = (maxValue > 0 && (value ?? 0) > 0) ? CGFloat((value ?? 0) / maxValue) : 0
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                lineBadge(name)
                Text(valueText).foregroundColor(.secondary).fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 8)
                if !sub.isEmpty {
                    Text(sub).font(.footnote).foregroundColor(.secondary)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.secondary.opacity(0.15))
                    RoundedRectangle(cornerRadius: 3)
                        .fill(colorHex.isEmpty ? Color.secondary : Color(hex: colorHex))
                        .frame(width: max(2, geo.size.width * ratio))
                }
            }
            .frame(height: 14)
        }
    }

    private func flowKV(_ k: String, _ v: String, sub: String, derived: Bool = false) -> some View {
        HStack(spacing: 8) {
            Text(k).foregroundColor(.secondary)
            Text(v).font(.headline)
            if derived {
                Text(store.t("flow.derived")).font(.caption).foregroundColor(.secondary)
            }
            Spacer()
            if !sub.isEmpty {
                Text(sub).font(.footnote).foregroundColor(.secondary)
            }
        }
    }

    /// This week's average ridership from a city's flow history:
    /// entries from the Monday of the latest data day's week up
    /// to that day. Returns the total average, how many days of
    /// this week have data, and per-line averages for lines the
    /// history carries (Beijing). nil when there is no usable
    /// history at all. Dates are plain yyyy-MM-dd calendar
    /// dates — parsed/compared in UTC so the device timezone
    /// can't shift a day boundary.
    private func weekAverage(_ d: FlowDailyEntry) -> (avg: Double, days: Int, lineAvgs: [(line: String, avg: Double)])? {
        guard let history = d.history, !history.isEmpty else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = TimeZone(identifier: "UTC")
        fmt.dateFormat = "yyyy-MM-dd"
        let dated: [(date: Date, entry: FlowDailyHistory)] = history.compactMap { h in
            fmt.date(from: h.date).map { ($0, h) }
        }
        guard let latest = dated.map(\.date).max() else { return nil }
        // Monday of latest's week (weekday: 1 = Sunday … 7 = Saturday).
        let weekday = cal.component(.weekday, from: latest)
        let daysSinceMonday = (weekday + 5) % 7
        guard let monday = cal.date(byAdding: .day, value: -daysSinceMonday, to: cal.startOfDay(for: latest)) else { return nil }
        let week = dated.filter { $0.date >= monday && $0.date <= latest }
        let totals = week.compactMap(\.entry.dailyWan)
        guard !totals.isEmpty else { return nil }
        let avg = totals.reduce(0, +) / Double(totals.count)
        // Per-line averages over the same days, in the order the
        // lines first appear in the week's history.
        var order: [String] = []
        var sums: [String: (sum: Double, n: Int)] = [:]
        for item in week.sorted(by: { $0.date < $1.date }) {
            for ln in item.entry.lines ?? [] {
                guard let v = ln.dailyWan else { continue }
                if sums[ln.line] == nil { order.append(ln.line) }
                let cur = sums[ln.line] ?? (0, 0)
                sums[ln.line] = (cur.sum + v, cur.n + 1)
            }
        }
        let lineAvgs = order.map { (line: $0, avg: sums[$0]!.sum / Double(sums[$0]!.n)) }
        return (avg, totals.count, lineAvgs)
    }

    /// Daily-total trend points from a city's flow history,
    /// oldest → newest, only days that carry a total. Same
    /// UTC yyyy-MM-dd parsing as weekAverage.
    private func trendPoints(_ d: FlowDailyEntry) -> [(date: Date, value: Double)] {
        guard let history = d.history else { return [] }
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = TimeZone(identifier: "UTC")
        fmt.dateFormat = "yyyy-MM-dd"
        return history.compactMap { h in
            guard let v = h.dailyWan, let date = fmt.date(from: h.date) else { return nil }
            return (date, v)
        }.sorted { $0.date < $1.date }
    }
}

/// Hand-drawn daily-ridership line chart (2026-12-06) for
/// the flow page: X = day, Y = daily total in 万人次.
/// Points are spaced evenly by entry (history is daily; a
/// missing day just shortens the run), Y is padded so the
/// line never touches the frame. Accent line + soft area
/// fill, a dot per day, max/min value labels, and
/// first/middle/last date labels (MM-dd). Pure SwiftUI
/// Path — no Charts framework (build.sh links an explicit
/// framework list). Caller guarantees ≥ 2 points.
struct FlowTrendChart: View {
    let points: [(date: Date, value: Double)]

    var body: some View {
        let values = points.map(\.value)
        let lo = values.min() ?? 0
        let hi = values.max() ?? 0
        let span = max(hi - lo, hi * 0.05, 1)
        let yMin = lo - span * 0.15
        let yMax = hi + span * 0.15
        VStack(spacing: 2) {
            HStack {
                Text(flowNum(hi)).font(.caption2).foregroundColor(.secondary)
                Spacer()
            }
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let xy: [CGPoint] = points.enumerated().map { i, p in
                    CGPoint(x: points.count > 1 ? w * CGFloat(i) / CGFloat(points.count - 1) : w / 2,
                            y: h - h * CGFloat((p.value - yMin) / (yMax - yMin)))
                }
                ZStack {
                    ForEach(0..<3, id: \.self) { g in
                        Path { path in
                            let y = h * CGFloat(g) / 2
                            path.move(to: CGPoint(x: 0, y: y))
                            path.addLine(to: CGPoint(x: w, y: y))
                        }
                        .stroke(Color.secondary.opacity(0.15),
                                style: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                    }
                    Path { path in
                        path.move(to: CGPoint(x: xy[0].x, y: h))
                        for pt in xy { path.addLine(to: pt) }
                        path.addLine(to: CGPoint(x: xy[xy.count - 1].x, y: h))
                        path.closeSubpath()
                    }
                    .fill(Color.accentColor.opacity(0.12))
                    Path { path in
                        path.move(to: xy[0])
                        for pt in xy.dropFirst() { path.addLine(to: pt) }
                    }
                    .stroke(Color.accentColor,
                            style: StrokeStyle(lineWidth: 2, lineJoin: .round))
                    ForEach(Array(xy.enumerated()), id: \.offset) { _, pt in
                        Circle().fill(Color.accentColor)
                            .frame(width: 5, height: 5)
                            .position(pt)
                    }
                }
            }
            .frame(height: 120)
            HStack {
                Text(flowNum(lo)).font(.caption2).foregroundColor(.secondary)
                Spacer()
            }
            HStack {
                Text(dayLabel(points.first!.date)).font(.caption2).foregroundColor(.secondary)
                Spacer()
                if points.count > 2 {
                    Text(dayLabel(points[points.count / 2].date)).font(.caption2).foregroundColor(.secondary)
                    Spacer()
                }
                Text(dayLabel(points.last!.date)).font(.caption2).foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private func dayLabel(_ d: Date) -> String {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = TimeZone(identifier: "UTC")
        fmt.dateFormat = "MM-dd"
        return fmt.string(from: d)
    }
}

// MARK: - Briefing

struct BriefingView: View {
    @EnvironmentObject var store: SettingsStore
    @StateObject private var briefing = BriefingStore()
    private var items: [BriefingItem] { briefing.items(for: store.city) }

    var body: some View {
        List {
            if items.isEmpty {
                Text(store.t("more.briefing.empty")).foregroundColor(.secondary)
            }
            ForEach(items) { item in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Circle().fill(Color(hex: item.color)).frame(width: 10, height: 10)
                        Text(item.text(item.title, item.title_en, lang: store.effectiveLanguage))
                            .font(.headline)
                    }
                    Text(item.text(item.summary, item.summary_en, lang: store.effectiveLanguage))
                        .font(.subheadline).foregroundColor(.secondary)
                    let srcText = item.text(item.source ?? "", item.source_en, lang: store.effectiveLanguage)
                    if !srcText.isEmpty {
                        Text(store.t("more.briefing.source", vars: ["s": srcText])).font(.footnote).foregroundColor(.secondary)
                    }
                    Text(item.text(item.date, item.date_en, lang: store.effectiveLanguage))
                        .font(.footnote).foregroundColor(.secondary)
                }
                .padding(.vertical, 4)
            }
            Section {
                Text(store.t("more.briefing.updated", vars: ["d": briefing.updated]))
                    .font(.footnote).foregroundColor(.secondary)
            }
        }
        .navigationTitle(store.t("more.briefing"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                // Same icon-only glass circle as FlowView's refresh
                // button (and the back button): re-pull briefing.json
                // bypassing cache; spins + disables while in flight.
                // Reuses the existing flow.refresh label — no new key.
                Button(action: { briefing.refresh() }) {
                    if briefing.refreshing {
                        ProgressView()
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.body.weight(.semibold))
                    }
                }
                .disabled(briefing.refreshing)
                .accessibilityLabel(store.t("flow.refresh"))
            }
        }
        .onAppear { briefing.refresh() }
    }
}

// MARK: - Train search

/// Offline train-model search (user 2026-12-04): bundled data only —
/// no embedded web page, no network, no source shown. Search filters
/// Custom search field for the settings subpages. While focused it
/// shows a round cancel ✕ to the right of the field — tapping it
/// dismisses the keyboard. Kept per user 2026-12-04 「不要去掉，
/// 优化动画」: it springs in/out (scale + fade) instead of popping.
/// The in-field clear ✕ only shows while text is present.
struct SettingsSearchBar: View {
    @Binding var text: String
    var prompt: String
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField(prompt, text: $text)
                    .focused($focused)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                if !text.isEmpty {
                    Button { text = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .modifier(SearchBarGlassBackground(shape: RoundedRectangle(cornerRadius: 10, style: .continuous)))
            if focused {
                Button { focused = false } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 30, height: 30)
                        .modifier(SearchBarGlassBackground(shape: Circle()))
                }
                .buttonStyle(SearchCancelButtonStyle())
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.38, dampingFraction: 0.86), value: focused)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}

/// Native Liquid Glass background for the search bar (26A18,
/// user 2026-12-05 「搜索栏改成原生液态玻璃」): the system's
/// own .regular glassEffect on iOS 26+, untinted — no slider
/// tint, matching the other native surfaces; older systems fall
/// back to ultraThinMaterial.
private struct SearchBarGlassBackground<S: Shape>: ViewModifier {
    var shape: S

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular, in: shape)
        } else {
            content.background(.ultraThinMaterial, in: shape)
        }
    }
}

/// Press feedback for the search cancel ✕, matching the Notes
/// editor buttons (scale 0.88 + opacity 0.72, spring 0.22/0.62).
private struct SearchCancelButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1.0)
            .opacity(configuration.isPressed ? 0.72 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.62), value: configuration.isPressed)
    }
}

/// by model / maker / line across all cities; with an empty query the
/// current city's trains are listed. Cities without bundled data show
/// 「暂无数据」. Tapping a train opens its detail page.
struct TrainsView: View {
    @EnvironmentObject var store: SettingsStore
    @StateObject private var trains = TrainsStore()
    @State private var query = ""

    private var isSearching: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var groups: [(city: TrainCity, trains: [TrainEntry])] {
        isSearching ? trains.results(for: query) : []
    }

    /// Current city's trains grouped by line, in data order.
    private var currentCityGroups: [(line: String, trains: [TrainEntry])] {
        var order: [String] = []
        var byLine: [String: [TrainEntry]] = [:]
        for tr in trains.trains(forCity: store.city) {
            if byLine[tr.line] == nil { order.append(tr.line) }
            byLine[tr.line, default: []].append(tr)
        }
        return order.map { ($0, byLine[$0] ?? []) }
    }

    var body: some View {
        List {
            if isSearching {
                if groups.isEmpty {
                    Text(store.t("more.trains.none")).foregroundColor(.secondary)
                }
                ForEach(groups.indices, id: \.self) { gi in
                    let group = groups[gi]
                    Section(store.effectiveLanguage == .english ? (group.city.name_en ?? group.city.name) : group.city.name) {
                        ForEach(group.trains.indices, id: \.self) { ti in
                            trainRow(group.trains[ti], cityName: store.effectiveLanguage == .english ? (group.city.name_en ?? group.city.name) : group.city.name, cityKey: group.city.key)
                        }
                    }
                }
            } else if currentCityGroups.isEmpty {
                Text(store.t("more.trains.nodata")).foregroundColor(.secondary)
            } else {
                ForEach(currentCityGroups.indices, id: \.self) { gi in
                    let group = currentCityGroups[gi]
                    Section(group.line) {
                        ForEach(group.trains.indices, id: \.self) { ti in
                            trainRow(group.trains[ti], cityName: nil, cityKey: store.city)
                        }
                    }
                }
                Section {
                    Text(store.t("more.trains.hint"))
                        .font(.footnote).foregroundColor(.secondary)
                }
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            SettingsSearchBar(text: $query, prompt: "")
                .background(.bar)
        }
        .navigationTitle(store.t("more.trains"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func trainRow(_ tr: TrainEntry, cityName: String?, cityKey: String) -> some View {
        NavigationLink(destination: TrainDetailView(train: tr, cityName: cityName, cityKey: cityKey)) {
            HStack(spacing: 10) {
                TrainLineBadge(entry: tr, cityKey: cityKey, lang: store.effectiveLanguage)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr.model).font(.headline)
                    Text("\(tr.maker) · \(tr.line)").font(.subheadline).foregroundColor(.secondary)
                    if let spec = tr.spec {
                        Text(spec).font(.footnote).foregroundColor(.secondary)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }
}

/// Official line badge (with the white frame, like the
/// studio's 经典线路标 plates — user 2026-12-04 「搜索列车
/// 图标改成这些」) for a train's line, built from the bundled
/// line string ("1号线(含八通线)", "13号线/18号线", "亦庄线
/// (24号线)" …): main line only, parenthetical dropped, parts
/// and text colour mirror TransferEngine.badgeParts /
/// lineTextColor. Falls back to the plain colour dot when the
/// entry carries no line name or colour.
struct TrainLineBadge: View {
    let entry: TrainEntry
    let cityKey: String
    let lang: SettingsLanguage

    private var mainLine: String {
        var name = entry.line
        if let slash = name.firstIndex(of: "/") { name = String(name[..<slash]) }
        if let p = name.firstIndex(where: { $0 == "（" || $0 == "(" }) { name = String(name[..<p]) }
        return name.trimmingCharacters(in: .whitespaces)
    }

    private var parts: BadgeParts {
        let name = mainLine
        // Numbered lines: "N号线…" anywhere in the string (some
        // bundled names carry a city prefix, e.g. 青岛地铁7号线).
        var digits = ""
        var suffix = ""
        var isNumbered = false
        if let firstDigit = name.firstIndex(where: { $0.isNumber }) {
            var idx = firstDigit
            while idx < name.endIndex, name[idx].isNumber {
                digits.append(name[idx])
                idx = name.index(after: idx)
            }
            if String(name[idx...]).hasPrefix("号线") {
                isNumbered = true
                suffix = String(name[idx...].dropFirst(2))
            } else {
                digits = ""
            }
        }
        var left = "", top = "", bottom = ""
        if isNumbered {
            left = digits
            top = "号线" + suffix
            bottom = "Line " + digits
            if cityKey == "bj", suffix.isEmpty, digits == "1" {
                top = "号线-八通线"
                bottom = "Line 1-Batong Line"
            } else if cityKey == "bj", suffix.isEmpty, digits == "4" {
                top = "号线-大兴线"
                bottom = "Line 4-Daxing Line"
            }
        } else {
            left = name
            top = ""
            if name == "首都机场线" {
                bottom = "Capital Airport Express"
            } else if name == "大兴机场线" {
                bottom = "Daxing Airport Express"
            } else {
                bottom = TransferEngine.lineEnNames[name] ?? ""
            }
        }
        if lang == .zhHant {
            left = transferToHant(left)
            top = transferToHant(top)
        }
        return BadgeParts(left: left, top: top, bottom: bottom, named: !isNumbered)
    }

    private var textHex: String {
        let name = mainLine
        if cityKey == "bj", ["7号线", "9号线", "13号线", "14号线", "19号线", "昌平线", "首都机场线"].contains(name) {
            return "#0C2C54"
        }
        if cityKey == "bj", name == "11号线" {
            return "#ffffff"
        }
        var h = entry.color ?? ""
        if h.hasPrefix("#") { h.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: h).scanHexInt64(&v)
        let lum = (0.299 * Double((v >> 16) & 0xFF) + 0.587 * Double((v >> 8) & 0xFF) + 0.114 * Double(v & 0xFF)) / 255
        return lum > 0.6 ? "#1a1a1a" : "#ffffff"
    }

    var body: some View {
        if let hex = entry.color, !mainLine.isEmpty {
            LineBadgeView(parts: parts, colorHex: hex, textHex: textHex, lockedRing: false)
        } else if let hex = entry.color {
            Circle().fill(Color(hex: hex)).frame(width: 10, height: 10)
        }
    }
}

/// One train's parameters, parsed out of the bundled spec string
/// ("80 km/h · 6准B · 3M3T · GoA2 · 31组 · 1998-2001造"). A part the
/// data does not carry is simply not shown.
struct TrainDetailView: View {
    @EnvironmentObject var store: SettingsStore
    let train: TrainEntry
    let cityName: String?
    let cityKey: String

    private var fields: [(label: String, value: String)] {
        var out: [(String, String)] = []
        out.append((store.t("more.trains.f.maker"), train.maker))
        out.append((store.t("more.trains.f.line"), train.line))
        var speed: String?, type: String?, form: String?, goa: String?, count: String?, years: String?
        var rest: [String] = []
        for part in (train.spec ?? "").components(separatedBy: " · ") where !part.isEmpty {
            if part.contains("km/h") { speed = part }
            else if part.hasPrefix("GoA") { goa = part }
            else if part.hasSuffix("组") { count = part }
            else if part.hasSuffix("造") { years = part }
            else { rest.append(part) }
        }
        if !rest.isEmpty { type = rest[0] }
        if rest.count > 1 { form = rest[1] }
        if let speed { out.append((store.t("more.trains.f.speed"), speed)) }
        if let type { out.append((store.t("more.trains.f.type"), type)) }
        if let form { out.append((store.t("more.trains.f.form"), form)) }
        if let goa { out.append((store.t("more.trains.f.goa"), goa)) }
        if let count { out.append((store.t("more.trains.f.count"), count)) }
        if let years { out.append((store.t("more.trains.f.years"), years)) }
        return out
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 10) {
                    TrainLineBadge(entry: train, cityKey: cityKey, lang: store.effectiveLanguage)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(train.model).font(.title3.bold())
                        if let cityName {
                            Text(cityName).font(.subheadline).foregroundColor(.secondary)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            Section {
                ForEach(fields.indices, id: \.self) { i in
                    HStack {
                        Text(fields[i].label).foregroundColor(.secondary)
                        Spacer()
                        Text(fields[i].value).multilineTextAlignment(.trailing)
                    }
                }
            }
        }
        .navigationTitle(train.model)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Toolbox （工具箱 BETA: ViTool / RMP; 预留检索 moved to the
// Settings home under 车型检索, user 2026-12-02)

struct ToolboxView: View {
    @EnvironmentObject var store: SettingsStore

    var body: some View {
        // Entry password gate removed (user 2026-12-03): tapping
        // 工具箱 opens the tool list directly.
        List {
            // 设计工具 moved to the General page (user
            // 2026-12-06: 不放工具箱了，直接放通用）.
            NavigationLink(value: SettingsRoute.tool(tool: .rmp)) {
                HStack(spacing: 12) {
                    SetIcon(name: "SetIconRmp")
                    Text("RMP").foregroundColor(.primary)
                    BetaBadge()
                }
            }
            // Native Central Go studio replica (user 2026-12-03):
            // reference-only rebuild of centralgo.site/vitool, no
            // site code. Icon is the user's grey gp artwork.
            NavigationLink(value: SettingsRoute.cgoStudio) {
                HStack(spacing: 12) {
                    SetIcon(name: "SetIconCGoStudio")
                    Text("Central Go 设计工作室").foregroundColor(.primary)
                    BetaBadge()
                }
            }
        }
        .navigationTitle(store.t("more.moreTools"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

enum ToolboxTool {
    case vitool, rmp
    var url: URL {
        switch self {
        case .vitool: return URL(string: "https://centralgo.site/vitool/vitool.html")!
        case .rmp: return URL(string: "https://railmapgen.org/?app=rmp")!
        }
    }
    /// 设计工具 opens the bundled MainSign offline package
    /// (web/mainsign/, copied verbatim from the MainSign repo;
    /// user 2026-12-03) instead of the online ViTool page, so
    /// `url` is unused for .vitool.
    var isOfflineMainSign: Bool { self == .vitool }
    var title: String { self == .rmp ? "RMP" : "Central Go" }
}

/// Toolbox web tool page. The per-tool password gate was removed
/// (user 2026-12-02): tapping 设计工具 / RMP in the toolbox opens
/// the tool directly. The toolbox entry gate was also removed
/// (user 2026-12-03).
struct ToolPageView: View {
    let tool: ToolboxTool

    var body: some View {
        ToolWebView(url: tool.url, safariEmbed: tool == .vitool, offlineMainSign: tool.isOfflineMainSign)
            .navigationTitle(tool.title)
            .navigationBarTitleDisplayMode(.inline)
    }
}

/// Serves the bundled MainSign offline package (repo web/mainsign/,
/// copied into the .app at web/mainsign/ by build.sh) under
/// mainsign://local/ for the toolbox 设计工具 page (user 2026-12-03:
/// the MainSign repo's offline package instead of the online ViTool).
/// Same mechanism as the standalone MainSign app: fetch() and
/// XMLHttpRequest to file:// both fail in WKWebView, so the
/// designer's asset fetches need a custom scheme; this handler
/// serves subresources, fetch and XHR alike. The package mirrors
/// the site layout (web/mainsign/vitool/mainsign.html,
/// web/mainsign/beian.png) so relative references such as
/// ../beian.png resolve unchanged.
final class MainSignBundleSchemeHandler: NSObject, WKURLSchemeHandler {
    private var stopped = Set<ObjectIdentifier>()

    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url,
              let root = Bundle.main.url(forResource: "mainsign", withExtension: nil, subdirectory: "web") else {
            urlSchemeTask.didFailWithError(NSError(domain: "MainSign", code: 404))
            return
        }
        let relPath = url.path.removingPercentEncoding ?? url.path
        let fileURL = root.appendingPathComponent(String(relPath.drop(while: { $0 == "/" })))
        guard let data = try? Data(contentsOf: fileURL) else {
            urlSchemeTask.didFailWithError(NSError(domain: "MainSign", code: 404))
            return
        }
        let mime: String
        switch fileURL.pathExtension.lowercased() {
        case "html", "htm": mime = "text/html"
        case "js", "mjs": mime = "text/javascript"
        case "css": mime = "text/css"
        case "svg": mime = "image/svg+xml"
        case "json": mime = "application/json"
        case "png": mime = "image/png"
        case "jpg", "jpeg": mime = "image/jpeg"
        case "gif": mime = "image/gif"
        case "webp": mime = "image/webp"
        case "woff": mime = "font/woff"
        case "woff2": mime = "font/woff2"
        case "ttf": mime = "font/ttf"
        case "otf": mime = "font/otf"
        case "txt": mime = "text/plain"
        case "wasm": mime = "application/wasm"
        default: mime = "application/octet-stream"
        }
        let response = URLResponse(url: url, mimeType: mime, expectedContentLength: data.count, textEncodingName: "utf-8")
        if stopped.contains(ObjectIdentifier(urlSchemeTask as AnyObject)) { return }
        urlSchemeTask.didReceive(response)
        urlSchemeTask.didReceive(data)
        urlSchemeTask.didFinish()
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {
        stopped.insert(ObjectIdentifier(urlSchemeTask as AnyObject))
    }
}

struct ToolWebView: UIViewRepresentable {
    let url: URL
    /// ViTool (centralgo.site) runs an anti-embed script that blocks
    /// WKWebView at load time: it rejects UAs without Version/ +
    /// Safari/ tokens (`ios_wkwebview_ua`) and any page whose
    /// window.webkit.messageHandlers is non-empty (`ios_wkwebview_mh`).
    /// For that tool only, present a Safari UA (native customUserAgent,
    /// so the script's native-getter tamper check still passes) and
    /// defer the toolDownload handler registration until the page has
    /// finished loading (the coordinator removes it again on each new
    /// navigation, so the load-time check always sees zero handlers).
    /// RMP keeps the plain setup.
    var safariEmbed = false
    /// Offline MainSign package mode (toolbox 设计工具, user
    /// 2026-12-03): ignore `url`, serve the bundled web/mainsign/
    /// package under mainsign://local/ (MainSignBundleSchemeHandler)
    /// and load the designer from there, with the MainSign shell's
    /// permission/API shim injected at document start. The page
    /// carries the same embed guard as the online site, so this
    /// mode is always combined with safariEmbed.
    var offlineMainSign = false

    static var safariUserAgent: String {
        let sys = UIDevice.current.systemVersion
        let osToken = sys.replacingOccurrences(of: ".", with: "_")
        // The Version/ token must carry the full major.minor, exactly
        // like real Safari on the same iOS (e.g. iOS 27.2 sends
        // "Version/27.2"). The previous "Version/<major>.0" on iOS
        // 27.2 produced a UA no real Safari emits (OS 27_2 +
        // Version/27.0), and centralgo.site's server answered the
        // device with a bare nginx 403 (2026-12-02 device report)
        // even though the same UA passed from other networks.
        let parts = sys.split(separator: ".")
        let major = parts.first.map(String.init) ?? "18"
        let minor = parts.count >= 2 ? String(parts[1]) : "0"
        return "Mozilla/5.0 (iPhone; CPU iPhone OS \(osToken) like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/\(major).\(minor) Mobile/15E148 Safari/604.1"
    }

    func makeCoordinator() -> ToolWebCoordinator { ToolWebCoordinator() }
    func makeUIView(context: Context) -> WKWebView {
        // 26H08 ViTool/RMP export fix: the bare WKWebView had no
        // delegates at all, so every export (另存为 CGoVi / 导出 PNG /
        // 导出 SVG …) silently did nothing — WKWebView does not handle
        // downloads by itself. The coordinator adds WKDownloadDelegate
        // for http(s) downloads plus a JS bridge for blob:/data:
        // exports (WKDownload cannot fetch those), and both paths end
        // in a share sheet so the file can be saved to Files/Photos.
        let config = WKWebViewConfiguration()
        if offlineMainSign {
            config.setURLSchemeHandler(MainSignBundleSchemeHandler(), forURLScheme: "mainsign")
            // Mirror the MainSign shell: let the bundled page fetch
            // same-directory data files and use localStorage for
            // projects. Private API guarded by responds(to:) so a
            // future iOS removal degrades gracefully.
            if config.preferences.responds(to: Selector(("setAllowFileAccessFromFileURLs:"))) {
                config.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")
            }
            if config.preferences.responds(to: Selector(("setAllowUniversalAccessFromFileURLs:"))) {
                config.preferences.setValue(true, forKey: "allowUniversalAccessFromFileURLs")
            }
            context.coordinator.offlineMainSign = true
        }
        let ucc = WKUserContentController()
        let proxy = WeakScriptHandler()
        proxy.target = context.coordinator
        if safariEmbed {
            context.coordinator.deferToolDownloadHandler = true
            context.coordinator.toolDownloadProxy = proxy
        } else {
            ucc.add(proxy, name: "toolDownload")
        }
        ucc.addUserScript(WKUserScript(source: ToolWebCoordinator.downloadScript,
                                       injectionTime: .atDocumentStart,
                                       forMainFrameOnly: false))
        if offlineMainSign {
            // Permission/API shim from the MainSign shell
            // (atDocumentStart so it wraps fetch before the page
            // bundle runs): rewrites /api/* and /cgoauth/* to the
            // real origin, falls back to a guest permission
            // bootstrap offline, and routes local GETs through XHR.
            ucc.addUserScript(WKUserScript(source: ToolWebCoordinator.mainSignApiShimScript,
                                           injectionTime: .atDocumentStart,
                                           forMainFrameOnly: true))
        }
        config.userContentController = ucc
        let wv = WKWebView(frame: .zero, configuration: config)
        if safariEmbed {
            wv.customUserAgent = Self.safariUserAgent
        }
        wv.navigationDelegate = context.coordinator
        wv.uiDelegate = context.coordinator
        if offlineMainSign, let startURL = URL(string: "mainsign://local/vitool/mainsign.html") {
            wv.load(URLRequest(url: startURL))
        } else {
            wv.load(URLRequest(url: url))
        }
        return wv
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
    static func dismantleUIView(_ uiView: WKWebView, coordinator: ToolWebCoordinator) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "toolDownload")
    }
}

/// WKUserContentController retains its script handlers; the proxy keeps
/// the coordinator from being retained by the web view it serves.
final class WeakScriptHandler: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(userContentController, didReceive: message)
    }
}

final class ToolWebCoordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate, WKScriptMessageHandler {

    /// Routes blob:/data: anchor exports to native code. Covers real
    /// clicks (capture listener) and programmatic clicks on detached
    /// anchors (prototype patch — the usual export-library pattern).
    /// http(s) downloads are left alone: WKDownload handles them.
    static let downloadScript = """
    (function(){
      if (window.__toolDownloadHook) return; window.__toolDownloadHook = true;
      function send(name, dataUrl){
        try { window.webkit.messageHandlers.toolDownload.postMessage({name: name || '', dataUrl: dataUrl}); } catch(e){}
      }
      function handle(a){
        var href = a.getAttribute('href') || '';
        var name = a.getAttribute('download') || '';
        if (href.indexOf('data:') === 0) { send(name, href); return true; }
        if (href.indexOf('blob:') === 0) {
          fetch(href).then(function(r){ return r.blob(); }).then(function(b){
            var fr = new FileReader();
            fr.onload = function(){ send(name, fr.result); };
            fr.readAsDataURL(b);
          }).catch(function(){});
          return true;
        }
        return false;
      }
      document.addEventListener('click', function(e){
        var a = (e.target && e.target.closest) ? e.target.closest('a') : null;
        if (a && handle(a)) { e.preventDefault(); e.stopPropagation(); }
      }, true);
      var origClick = HTMLAnchorElement.prototype.click;
      HTMLAnchorElement.prototype.click = function(){
        if (handle(this)) return;
        return origClick.apply(this, arguments);
      };
      var origOpen = window.open;
      window.open = function(u){
        if (typeof u === 'string' && (u.indexOf('blob:') === 0 || u.indexOf('data:') === 0)) {
          var a = document.createElement('a'); a.href = u; handle(a); return null;
        }
        return origOpen.apply(window, arguments);
      };
    })();
    """

    /// Permission/API shim for the offline MainSign package,
    /// copied verbatim from the standalone MainSign shell
    /// (~/workspace/mainsign/app/AppDelegate.swift, build 2):
    /// rewrites /api/* and /cgoauth/* to https://centralgo.site,
    /// falls back to a synthetic guest permission bootstrap for
    /// permission-bootstrap (so the designer opens as guest
    /// offline), and routes local GETs through XHR.
    static let mainSignApiShimScript = """
    (function(){
      if (window.__mainsignApiShim) return; window.__mainsignApiShim = true;
      var ORIGIN = 'https://centralgo.site';
      var realFetch = window.fetch.bind(window);
      function absUrl(u){
        try {
          if (typeof u === 'string' && (u.indexOf('/api/') === 0 || u.indexOf('/cgoauth/') === 0)) return ORIGIN + u;
        } catch(e) {}
        return u;
      }
      function guestBootstrap(){
        // Real guest bootstrap captured from the live site (2026-12-03); wall.* updated to live values 2026-12-06 (wall designer opened for guests):
        // theme_a/b/c/d and content keys enabled exactly as online guests
        // get them, so offline mode defaults match the original site.
        try {
          var raw = atob('eyJ1c2VyIjpudWxsLCJncm91cHMiOlt7ImlkIjoiYmFzaWMiLCJuYW1lIjoiYmFzaWMgKOa4uOWuoikiLCJkZXNjcmlwdGlvbiI6Iua4uOWuoueUqOaIt+m7mOiupOadg+mZkO+8jOS7heS/neeVmeWfuuehgOWKn+iDveOAgiIsImNvbG9yIjoiIzNiODJmNiIsImljb24iOiJ6YXAiLCJzb3J0X29yZGVyIjowLCJjcmVhdGVkQXQiOiIyMDI2LTA1LTEwVDEzOjU3OjMzLjc4MFoiLCJwZXJtaXNzaW9ucyI6eyJ0b29sLnN0YWxpbmUuZXhwb3J0LnRyYW5zcGFyZW50X3BuZyI6ImhpZGRlbiIsInRvb2wud2FsbC5leHBvcnQubW9kZWxfM2QiOiJlbmFibGVkX3dhdGVybWFyayIsInRvb2wuc3Rhc2lnbi5lZGl0LnN0YXRpb25fbmFtZSI6ImVuYWJsZWQiLCJ0b29sLnN0YXNpZ24uZWRpdC5wcmV2aW91c19zdGF0aW9uIjoiZW5hYmxlZCIsInRvb2wuc3Rhc2lnbi5lZGl0Lm5leHRfc3RhdGlvbiI6ImVuYWJsZWQiLCJ0b29sLnN0YXNpZ24uZWRpdC5kdWFsX2VuZ2xpc2giOiJlbmFibGVkIiwidG9vbC5zdGFzaWduLmVkaXQubXVsdGlfbGluZSI6ImVuYWJsZWQiLCJ0b29sLnN0YXNpZ24uZWRpdC50ZXJtaW51cyI6ImVuYWJsZWQiLCJ0b29sLnN0YXNpZ24uZWRpdC5mb290ZXJfZmxpcHBlZCI6ImVuYWJsZWQiLCJ0b29sLnN0YXNpZ24uZWRpdC5zd2l0Y2hfbW9kZSI6ImhpZGRlbiIsInRvb2wuc3RhbGluZS5pbXBvcnQuY29uZmlnIjoiaGlkZGVuIiwidG9vbC5zdGFsaW5lLmV4cG9ydC5zdmciOiJoaWRkZW4iLCJ0b29sLnN0YWxpbmUuZXhwb3J0Lmpzb24iOiJoaWRkZW4iLCJ0b29sLnN0YWxpbmUuZXhwb3J0LnppcCI6ImhpZGRlbiIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4wNy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4wNy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjA4LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjA4LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMDkudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMDkudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4xMC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4xMC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjExLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjExLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMTIudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMTIudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4xMy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4xMy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjE0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjE0LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMTUudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMTUudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4xNi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4xNi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjE3LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjE3LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMTgudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMTgudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4xOS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4xOS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjIwLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjIwLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMjUudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMjUudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4zMC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4zMC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjI0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjI0LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMjMudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMjMudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4yMS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4yMS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjIyLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjIyLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMjYudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMjYudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4yNy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4yNy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMDEudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMDEudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4wMi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4wMi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjM4LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjM4LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMDcudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMDcudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4wMy52aWV3IjoiZW5hYmxlZCIsInRvb2wud2FsbC5leHBvcnQuemlwIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmVkaXQudGhlbWVfZCI6ImVuYWJsZWQiLCJ0b29sLndhbGwuaW1wb3J0LmNvbmZpZyI6ImVuYWJsZWQiLCJ0b29sLndhbGwuZXhwb3J0LnN2ZyI6ImVuYWJsZWQiLCJ0b29sLnN0YXNpZ24uZXhwb3J0LnBuZyI6ImVuYWJsZWRfd2F0ZXJtYXJrIiwidG9vbC53YWxsLmV4cG9ydC5qc29uIjoiZW5hYmxlZCIsInRvb2wud2FsbC5leHBvcnQudHJhbnNwYXJlbnRfcG5nIjoiZW5hYmxlZF93YXRlcm1hcmsiLCJ0b29sLnN0YXNpZ24uZWRpdC5saW5lX2NvbG9yIjoiZW5hYmxlZCIsInRvb2wuc3Rhc2lnbi5lZGl0LmN1c3RvbV9saW5lX2NvbG9yIjoiZW5hYmxlZCIsInRvb2wuc3Rhc2lnbi5lZGl0LmxpbmVfbG9nb19zZWxlY3QiOiJlbmFibGVkIiwidG9vbC5zdGFzaWduLmVkaXQuY2FudmFzX3dpZHRoIjoiZGlzYWJsZWQiLCJ0b29sLnN0YXNpZ24uaW1wb3J0LmNvbmZpZyI6ImVuYWJsZWQiLCJ0b29sLnN0YXNpZ24uZXhwb3J0LnRyYW5zcGFyZW50X3BuZyI6ImVuYWJsZWRfd2F0ZXJtYXJrIiwidG9vbC5zdGFzaWduLmV4cG9ydC5zdmciOiJlbmFibGVkIiwidG9vbC5zdGFzaWduLmV4cG9ydC5qc29uIjoiZW5hYmxlZCIsInRvb2wuc3Rhc2lnbi5leHBvcnQuemlwIjoiZW5hYmxlZCIsInRvb2wuc3Rhc2lnbi51cmwuYXV0b19kb3dubG9hZCI6ImVuYWJsZWQiLCJ0b29sLnN0YXNpZ24ucHJlc2V0LnZpZXciOiJlbmFibGVkIiwidG9vbC5zdGFzaWduLnByZXNldC5hcHBseSI6ImVuYWJsZWQiLCJ0b29sLnN0YXNpZ24uZGVzaWduLnN3aXRjaCI6ImVuYWJsZWQiLCJ0b29sLnN0YXNpZ24uZGVidWcuZm9udF9mYW1pbHkiOiJoaWRkZW4iLCJ0b29sLnN0YXNpZ24uZGVidWcuZm9udF93ZWlnaHQiOiJoaWRkZW4iLCJ0b29sLnN0YXNpZ24uZGVidWcuZm9udF9zaXplIjoiaGlkZGVuIiwidG9vbC5zdGFzaWduLmRlYnVnLnBvc2l0aW9uX29mZnNldCI6ImhpZGRlbiIsInRvb2wuc3Rhc2lnbi5kZWJ1Zy5sZXR0ZXJfc3BhY2luZyI6ImhpZGRlbiIsInRvb2wuc3Rhc2lnbi5kZWJ1Zy5mb290ZXJfYmFyX2dlb21ldHJ5IjoiaGlkZGVuIiwidG9vbC5zdGFzaWduLmRlYnVnLmxvY2FsX2ZvbnRfcXVlcnkiOiJoaWRkZW4iLCJ0b29sLnN0YXNpZ24uYWNjZXNzLnZpZXciOiJlbmFibGVkIiwidG9vbC5zdGFzaWduLmFjY2Vzcy51c2UiOiJlbmFibGVkIiwidG9vbC5zdGFzaWduLmRlc2lnbi5iZWlqaW5nLnZpZXciOiJlbmFibGVkIiwidG9vbC5zdGFzaWduLmRlc2lnbi5iZWlqaW5nLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnN0YXNpZ24uZGVzaWduLnNoYW5naGFpLnZpZXciOiJoaWRkZW4iLCJ0b29sLnN0YXNpZ24uZGVzaWduLnNoYW5naGFpLnVzZSI6ImhpZGRlbiIsInRvb2wud2FsbC5hY2Nlc3MudmlldyI6ImVuYWJsZWQiLCJ0b29sLndhbGwuYWNjZXNzLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnN0YWxpbmUuYWNjZXNzLnZpZXciOiJoaWRkZW4iLCJ0b29sLnN0YWxpbmUuYWNjZXNzLnVzZSI6ImhpZGRlbiIsInRvb2wucHJvamVjdC5hY2Nlc3MudmlldyI6ImhpZGRlbiIsInRvb2wucHJvamVjdC5hY2Nlc3MudXNlIjoiaGlkZGVuIiwidG9vbC53YWxsLnNldHRpbmcuZGVmYXVsdF9lbnRyeSI6ImRpc2FibGVkIiwidG9vbC5zdGFzaWduLnNldHRpbmcuZGVmYXVsdF9lbnRyeSI6ImRpc2FibGVkIiwidG9vbC5zdGFsaW5lLnNldHRpbmcuZGVmYXVsdF9lbnRyeSI6ImRpc2FibGVkIiwidG9vbC5wcm9qZWN0LnNldHRpbmcuZGVmYXVsdF9lbnRyeSI6ImRpc2FibGVkIiwidG9vbC52aXRvb2wuZWRpdC50ZXh0X2xheW91dCI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5lZGl0LnN1YndheV9zdHJpcCI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5lZGl0LmJvYXJkX3NpemUiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuZWRpdC5kdWFsX2JvYXJkIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmVkaXQuZ3JvdXBfYWxpZ24iOiJlbmFibGVkIiwidG9vbC52aXRvb2wuZWRpdC5jYW52YXNfYmFja2dyb3VuZCI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5lZGl0Lm9uZV9jbGlja19yZWZyZXNoIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmVkaXQuaWNvbl9jdXN0b21fY29sb3IiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuaW1wb3J0Lm1lbnUiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuaW1wb3J0Lmpzb24iOiJkaXNhYmxlZCIsInRvb2wudml0b29sLmltcG9ydC50ZW1wbGF0ZXMiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuZXhwb3J0LnBuZyI6ImVuYWJsZWRfd2F0ZXJtYXJrIiwidG9vbC52aXRvb2wuZXhwb3J0LnRyYW5zcGFyZW50X3BuZyI6ImVuYWJsZWRfd2F0ZXJtYXJrIiwidG9vbC52aXRvb2wuZXhwb3J0LnN2ZyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5leHBvcnQuanNvbiI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5leHBvcnQuemlwIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmV4cG9ydC5tb2RlbF8zZCI6ImVuYWJsZWRfd2F0ZXJtYXJrIiwidG9vbC52aXRvb2wuZXhwb3J0Lm1pbmVjcmFmdF9wYWNrIjoiaGlkZGVuIiwidG9vbC52aXRvb2wuYWkuc2NhbiI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5haS5jb3JyZWN0aW9uIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmRlYnVnLnJ1bnRpbWVfcGFuZWwiOiJoaWRkZW4iLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4wMS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMDEudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMDIudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjAyLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjAzLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4wMy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4wNC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMDQudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMDUudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjA1LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjA2LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4wNi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4wNy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMDcudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMDgudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjA4LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjA5LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4wOS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4xMC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMTAudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMTEudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjExLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjEyLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4xMi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4xMy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMTMudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMTQudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjE0LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjE1LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4xNS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4xNi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMTYudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMTcudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjE3LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjE4LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4xOC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4xOS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMTkudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMjAudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjIwLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjIxLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4yMS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4yMi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMjIudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMjMudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjIzLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjI0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4yNC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4yNS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMjUudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMjYudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjI2LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjI3LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4yNy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4yOC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMjgudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMjkudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjI5LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjMwLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4zMC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4zMS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMzEudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMzIudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjMyLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4wMS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4wMS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjAyLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjAyLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMjgudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMjgudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4yOS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4yOS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjAzLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjAzLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMDQudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMDQudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4wNS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4wNS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjA2LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjA2LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMDMudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4wNC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4wNC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjA1LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjA1LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMDYudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMDYudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4wOC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4wOC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjM3LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjM3LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMDkudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMDkudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4xMC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4xMC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjExLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjExLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMTIudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMTIudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4xMy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4xMy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjE0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjE0LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMTUudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMTUudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4xNi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4xNi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjE3LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjE3LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMTgudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMTgudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4xOS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4xOS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjIwLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjIwLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMjEudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMjEudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4yMi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4yMi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjIzLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjIzLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMjQudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMjQudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4yNS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4yNS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjI4LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjI4LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMjYudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMjYudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4yNy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4yNy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjMzLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjMzLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMzUudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMzUudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4yOS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4yOS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjMwLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjMwLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMzEudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMzEudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4zMi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4zMi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjM0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjM0LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMzYudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMzYudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjAxLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjAxLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMDMudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMDMudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4wMi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4wMi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjA0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjA0LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguaHViMDQudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguaHViMDQudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5odWIwMy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5odWIwMy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmh1YjAyLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmh1YjAyLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguaHViMDUudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguaHViMDUudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5odWIwMS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5odWIwMS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLnlsLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLnlsLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguYncudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguYncudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5zcGFjZS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5zcGFjZS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczAxLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczAxLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMTMudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMTMudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMxNC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMxNC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczE1LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczE1LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMDIudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMDIudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMxNi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMxNi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczE3LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczE3LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMTgudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMTgudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMwMy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMwMy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczE5LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczE5LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMjAudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMjAudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMyMS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMyMS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczA0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczA0LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMjIudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMjIudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMyMy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMyMy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczI0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczI0LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMDUudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMDUudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMyNS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMyNS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczI2LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczI2LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMDYudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMDYudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMyNy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMyNy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczI4LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczI4LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMDcudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMDcudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4wOC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4wOC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjA5LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjA5LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMTAudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMTAudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4xMS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4xMS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjEyLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjEyLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMTMudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMTMudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4xNC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4xNC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjE1LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjE1LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMTYudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMTYudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4xNy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4xNy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjE4LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjE4LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMTkudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMTkudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4yMC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4yMC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjIxLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjIxLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuc3BhY2UudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuc3BhY2UudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi5sb25nLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLmxvbmcudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjEwLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjEwLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMTEudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMTEudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4xMi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4xMi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjEzLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjEzLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMTQudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMTQudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4xNS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4xNS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjE2LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjE2LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMTcudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMTcudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4xOC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4xOC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjE5LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjE5LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMjAudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMjAudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4yMS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4yMS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjIyLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjIyLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMjMudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMjMudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4yNC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4yNC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjI1LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjI1LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMjYudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMjYudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4yNy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4yNy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjI4LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjI4LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMjkudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMjkudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4zMC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4zMC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjMxLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjMxLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMzIudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMzIudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4zMy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4zMy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjM0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjM0LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMzUudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMzUudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4zNi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4zNi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczA4LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczA4LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMDkudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMDkudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMxMC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMxMC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczExLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczExLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMTIudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMTIudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5kb3QudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguZG90LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguYS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5hLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMDYudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMDYudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4wNy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4wNy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjA4LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjA4LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMDkudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMDkudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4xMC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4xMC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjExLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjExLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMTIudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMTIudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4xMy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4xMy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjE0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjE0LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMTUudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMTUudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4xNi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4xNi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjE3LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjE3LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMTgudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMTgudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4xOS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4xOS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjIwLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjIwLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMjEudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMjEudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4yMi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4yMi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjIzLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjIzLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMjQudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMjQudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4yNS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4yNS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjI2LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjI2LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMjcudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMjcudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4yOC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4yOC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjI5LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjI5LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMzAudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMzAudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5vbmUudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGgub25lLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGgudHdvLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLnR3by51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLnRoci52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC50aHIudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5mb3UudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguZm91LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi5leGl0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLmV4aXQudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi50ZXh0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLnRleHQudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4wMy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4wMy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjA0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjA0LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMDUudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMDUudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4wNi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4wNi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjA3LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjA3LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMzcudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMzcudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4zOC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4zOC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjM5LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjM5LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4wMS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMDEudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMDIudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjAyLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjAzLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4wMy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4wNC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMDQudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMDUudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjA1LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjA2LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4wNi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4wNy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMDcudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMDgudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjA4LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjA5LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4wOS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4xMC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMTAudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMTEudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjExLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjEyLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4xMi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4xMy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMTMudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMTQudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjE0LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjE1LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4xNS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4xNi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMTYudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMTcudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjE3LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjE4LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4xOC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4xOS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMTkudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMjAudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjIwLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjIxLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4yMS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4yMi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMjIudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMjMudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjIzLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjI0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4yNC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4yNS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMjUudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMjYudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjI2LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjI3LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4yNy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4yOC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMjgudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMjkudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjI5LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjMwLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4zMC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4zMS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMzEudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMzIudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjMyLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuMzMudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuMzMudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy4zNC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy4zNC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjM1LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjM1LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuMzYudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuMzYudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy4zNy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy4zNy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjM4LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjM4LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuMzkudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuMzkudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy40MC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy40MC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjQxLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjQxLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuNDIudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuNDIudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy40My52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy40My51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjQ0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjQ0LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuNDUudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuNDUudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy40Ni52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy40Ni51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjQ3LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjQ3LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuNDgudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuNDgudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy40OS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy40OS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjUwLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjUwLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuNTEudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuNTEudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmFjY2Vzcy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmFjY2Vzcy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuc2V0dGluZy5kZWZhdWx0X2VudHJ5IjoiZGlzYWJsZWQiLCJ0b29sLnZpdG9vbC5lZGl0LnRoZW1lX2EiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuZWRpdC50aGVtZV9iIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmVkaXQudGhlbWVfYyI6ImVuYWJsZWQiLCJ0b29sLndlYm1hcC50aW1ldGFibGUub3BlcmF0aW9ucyI6ImhpZGRlbiIsInRvb2wud2VibWFwLmRlYnVnLnRpbWV0YWJsZV90ZXN0IjoiaGlkZGVuIiwidG9vbC53ZWJtYXAuY2FjaGUudGlsZSI6ImRpc2FibGVkIiwidG9vbC53ZWJtYXAuY2FjaGUucGlwX3ZpZGVvIjoiZGlzYWJsZWQiLCJ0b29sLndlYm1hcC5lZGl0b3IudG9nZ2xlIjoiaGlkZGVuIiwidG9vbC53ZWJtYXAuZWRpdC5tYXBfc2F2ZSI6ImhpZGRlbiIsInRvb2wud2VibWFwLmVkaXQuc3RhdGlvbl9sYXlvdXQiOiJoaWRkZW4iLCJ0b29sLndlYm1hcC5lZGl0LmxheW91dF9pbWFnZSI6ImhpZGRlbiIsInRvb2wud2VibWFwLmVkaXQudGltZXRhYmxlX3dyaXRlIjoiaGlkZGVuIiwidG9vbC53ZWJtYXAuZWRpdC50aW1ldGFibGVfYmF0Y2giOiJoaWRkZW4iLCJ0b29sLndlYm1hcC5lZGl0LnRpbWV0YWJsZV9wcm9wYWdhdGUiOiJoaWRkZW4iLCJ0b29sLndlYm1hcC5lZGl0LnRpbWV0YWJsZV9vdmVycmlkZSI6ImhpZGRlbiIsInRvb2wud2VibWFwLmVkaXQuZmFyZV93cml0ZSI6ImhpZGRlbiIsInRvb2wud2VibWFwLmVkaXQuZ3JvdXBfdmlzaWJpbGl0eSI6ImhpZGRlbiIsInRvb2wud2VibWFwLmRlYnVnLm1ldHJpY3MiOiJoaWRkZW4iLCJ0b29sLndlYm1hcC5kZWJ1Zy5jYWNoZV9wYW5lbCI6ImhpZGRlbiIsInRvb2wud2VibWFwLmFkbWluLmNvbnNvbGUiOiJoaWRkZW4iLCJ0b29sLndlYm1hcC5hY2Nlc3MudmlldyI6ImVuYWJsZWQiLCJ0b29sLndlYm1hcC5hY2Nlc3MudXNlIjoiZW5hYmxlZCIsInRvb2wud2VibWFwLnNldHRpbmcuZGVmYXVsdF9lbnRyeSI6ImRpc2FibGVkIiwidG9vbC53ZWJtYXAubGFuZy5rbyI6ImVuYWJsZWQiLCJ0b29sLndlYm1hcC5sYW5nLnpoLUhLIjoiZW5hYmxlZCIsInRvb2wud2VibWFwLmxhbmcuemgtVFciOiJlbmFibGVkIiwidG9vbC53ZWJtYXAuY2l0eS5zaGFuZ2hhaSI6ImhpZGRlbiIsInRvb2wud2VibWFwLmNpdHkuc2hlbnpoZW4iOiJoaWRkZW4iLCJ0b29sLndlYm1hcC5jaXR5Lmhvbmdrb25nIjoiaGlkZGVuIiwidG9vbC50cmFpbmxjZC5hY2Nlc3MudmlldyI6ImhpZGRlbiIsInRvb2wudHJhaW5sY2QuYWNjZXNzLnVzZSI6ImhpZGRlbiIsInRvb2wudmlzdHVkaW8uYWNjZXNzLnZpZXciOiJoaWRkZW4iLCJ0b29sLnZpc3R1ZGlvLmFjY2Vzcy51c2UiOiJoaWRkZW4iLCJ0b29sLnRyYWlubGNkLnNldHRpbmcuZGVmYXVsdF9lbnRyeSI6ImRpc2FibGVkIiwidG9vbC52aXN0dWRpby5zZXR0aW5nLmRlZmF1bHRfZW50cnkiOiJkaXNhYmxlZCIsInRvb2wuc3RhdGlvbi5zZXR0aW5nLmRlZmF1bHRfZW50cnkiOiJlbmFibGVkIiwidG9vbC5zdGFzaWduLmV4cG9ydC5tb2RlbF8zZCI6ImVuYWJsZWRfd2F0ZXJtYXJrIiwidG9vbC5zdGFzaWduLmltcG9ydC5vcGVubWFwIjoiZW5hYmxlZCIsInRvb2wuc3Rhc2lnbi5pbXBvcnQubWFwMiI6ImVuYWJsZWQiLCJ0b29sLnN0YXRpb24ubWFuYWdlIjoiaGlkZGVuIiwidG9vbC5zdGF0aW9uLmVkaXQiOiJoaWRkZW4iLCJ0b29sLnN0YXRpb24uZXhwb3J0Lmpzb24iOiJoaWRkZW4iLCJ0b29sLnN0YXRpb24uZXhwb3J0LnBuZyI6ImhpZGRlbiIsInRvb2wuc3RhdGlvbi5leHBvcnQuc3ZnIjoiaGlkZGVuIiwidG9vbC5zdGF0aW9uLmV4cG9ydC5ndGZzIjoiaGlkZGVuIiwidG9vbC5zdGF0aW9uLmV4cG9ydC5pbWRmIjoiaGlkZGVuIiwidG9vbC5zdGF0aW9uLmV4cG9ydC5nbGIiOiJoaWRkZW4iLCJ0b29sLnN0YXRpb24uZXhwb3J0LnVzZHoiOiJoaWRkZW4iLCJ0b29sLnN0YXRpb24uYWNjZXNzLnZpZXciOiJoaWRkZW4iLCJ0b29sLnN0YXRpb24uYWNjZXNzLnVzZSI6ImhpZGRlbiIsInBsdWdpbi5wYWxldHRlLmN1c3RvbV9lZGl0IjoiZW5hYmxlZCIsInBsdWdpbi5kZXZpY2Vfc2Nhbm5lci52aWV3IjoiaGlkZGVuIiwicGx1Z2luLmRldmljZV9zY2FubmVyLnVzZSI6ImhpZGRlbiIsInBsdWdpbi5vdGhlcnMudmlldyI6ImVuYWJsZWQiLCJwbHVnaW4ub3RoZXJzLnVzZSI6ImVuYWJsZWQiLCJwbHVnaW4ub3RoZXJzLmltcG9ydF9zdmciOiJlbmFibGVkIiwicGx1Z2luLmNsc3NfZGl5LnZpZXciOiJlbmFibGVkIiwicGx1Z2luLmNsc3NfZGl5LnVzZSI6ImVuYWJsZWQiLCJ0b29sLndhbGwuZXhwb3J0LnBuZyI6ImVuYWJsZWRfd2F0ZXJtYXJrIiwidG9vbC53YWxsLmltcG9ydC5vcGVubWFwIjoiZW5hYmxlZCIsInRvb2wud2FsbC5pbXBvcnQubWFwMiI6ImVuYWJsZWQiLCJ0b29sLndhbGwubW9kZS5sb25nIjoiZW5hYmxlZCIsInRvb2wud2FsbC5tb2RlLnNob3J0IjoiZW5hYmxlZCIsInRvb2wud2FsbC5tb2RlLnNob3J0X2NvbG9yZWQiOiJlbmFibGVkIiwidG9vbC53YWxsLmVkaXQuYmFzaWNfbW9kdWxlIjoiZW5hYmxlZCIsInRvb2wud2FsbC5lZGl0LnRleHRfbW9kdWxlIjoiZW5hYmxlZCIsInRvb2wud2FsbC5lZGl0LmxheWVyX21lcmdlIjoiZW5hYmxlZCIsInRvb2wud2FsbC5lZGl0LmxheWVyX2FsaWduIjoiZW5hYmxlZCIsInRvb2wud2FsbC5lZGl0LmR1YWxfYm9hcmQiOiJlbmFibGVkIiwidG9vbC53YWxsLmNvbG9yLmRlZmF1bHRfYmx1ZSI6ImVuYWJsZWQiLCJ0b29sLndhbGwuY29sb3IuZmFjaWxpdHlfYmx1ZSI6ImVuYWJsZWQiLCJ0b29sLndhbGwuY29sb3IubGluZV9wYWxldHRlIjoiZW5hYmxlZCIsInRvb2wud2FsbC5jb2xvci5jdXN0b21fc3dpdGNoIjoiZW5hYmxlZCIsInRvb2wud2FsbC5haS5zY2FuIjoiaGlkZGVuIn0sInBlcm1pc3Npb25SdWxlcyI6e319XSwicGVybWlzc2lvbnMiOnsidG9vbC5zdGFsaW5lLmV4cG9ydC50cmFuc3BhcmVudF9wbmciOiJoaWRkZW4iLCJ0b29sLndhbGwuZXhwb3J0Lm1vZGVsXzNkIjoiZW5hYmxlZF93YXRlcm1hcmsiLCJ0b29sLnN0YXNpZ24uZWRpdC5zdGF0aW9uX25hbWUiOiJlbmFibGVkIiwidG9vbC5zdGFzaWduLmVkaXQucHJldmlvdXNfc3RhdGlvbiI6ImVuYWJsZWQiLCJ0b29sLnN0YXNpZ24uZWRpdC5uZXh0X3N0YXRpb24iOiJlbmFibGVkIiwidG9vbC5zdGFzaWduLmVkaXQuZHVhbF9lbmdsaXNoIjoiZW5hYmxlZCIsInRvb2wuc3Rhc2lnbi5lZGl0Lm11bHRpX2xpbmUiOiJlbmFibGVkIiwidG9vbC5zdGFzaWduLmVkaXQudGVybWludXMiOiJlbmFibGVkIiwidG9vbC5zdGFzaWduLmVkaXQuZm9vdGVyX2ZsaXBwZWQiOiJlbmFibGVkIiwidG9vbC5zdGFzaWduLmVkaXQuc3dpdGNoX21vZGUiOiJoaWRkZW4iLCJ0b29sLnN0YWxpbmUuaW1wb3J0LmNvbmZpZyI6ImhpZGRlbiIsInRvb2wuc3RhbGluZS5leHBvcnQuc3ZnIjoiaGlkZGVuIiwidG9vbC5zdGFsaW5lLmV4cG9ydC5qc29uIjoiaGlkZGVuIiwidG9vbC5zdGFsaW5lLmV4cG9ydC56aXAiOiJoaWRkZW4iLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMDcudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMDcudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4wOC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4wOC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjA5LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjA5LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMTAudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMTAudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4xMS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4xMS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjEyLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjEyLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMTMudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMTMudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4xNC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4xNC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjE1LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjE1LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMTYudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMTYudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4xNy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4xNy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjE4LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjE4LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMTkudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMTkudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4yMC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4yMC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjI1LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjI1LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMzAudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMzAudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4yNC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4yNC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjIzLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjIzLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMjEudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMjEudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4yMi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4yMi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjI2LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjI2LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMjcudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMjcudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjAxLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjAxLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMDIudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMDIudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4zOC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4zOC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjA3LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjA3LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMDMudmlldyI6ImVuYWJsZWQiLCJ0b29sLndhbGwuZXhwb3J0LnppcCI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5lZGl0LnRoZW1lX2QiOiJlbmFibGVkIiwidG9vbC53YWxsLmltcG9ydC5jb25maWciOiJlbmFibGVkIiwidG9vbC53YWxsLmV4cG9ydC5zdmciOiJlbmFibGVkIiwidG9vbC5zdGFzaWduLmV4cG9ydC5wbmciOiJlbmFibGVkX3dhdGVybWFyayIsInRvb2wud2FsbC5leHBvcnQuanNvbiI6ImVuYWJsZWQiLCJ0b29sLndhbGwuZXhwb3J0LnRyYW5zcGFyZW50X3BuZyI6ImVuYWJsZWRfd2F0ZXJtYXJrIiwidG9vbC5zdGFzaWduLmVkaXQubGluZV9jb2xvciI6ImVuYWJsZWQiLCJ0b29sLnN0YXNpZ24uZWRpdC5jdXN0b21fbGluZV9jb2xvciI6ImVuYWJsZWQiLCJ0b29sLnN0YXNpZ24uZWRpdC5saW5lX2xvZ29fc2VsZWN0IjoiZW5hYmxlZCIsInRvb2wuc3Rhc2lnbi5lZGl0LmNhbnZhc193aWR0aCI6ImRpc2FibGVkIiwidG9vbC5zdGFzaWduLmltcG9ydC5jb25maWciOiJlbmFibGVkIiwidG9vbC5zdGFzaWduLmV4cG9ydC50cmFuc3BhcmVudF9wbmciOiJlbmFibGVkX3dhdGVybWFyayIsInRvb2wuc3Rhc2lnbi5leHBvcnQuc3ZnIjoiZW5hYmxlZCIsInRvb2wuc3Rhc2lnbi5leHBvcnQuanNvbiI6ImVuYWJsZWQiLCJ0b29sLnN0YXNpZ24uZXhwb3J0LnppcCI6ImVuYWJsZWQiLCJ0b29sLnN0YXNpZ24udXJsLmF1dG9fZG93bmxvYWQiOiJlbmFibGVkIiwidG9vbC5zdGFzaWduLnByZXNldC52aWV3IjoiZW5hYmxlZCIsInRvb2wuc3Rhc2lnbi5wcmVzZXQuYXBwbHkiOiJlbmFibGVkIiwidG9vbC5zdGFzaWduLmRlc2lnbi5zd2l0Y2giOiJlbmFibGVkIiwidG9vbC5zdGFzaWduLmRlYnVnLmZvbnRfZmFtaWx5IjoiaGlkZGVuIiwidG9vbC5zdGFzaWduLmRlYnVnLmZvbnRfd2VpZ2h0IjoiaGlkZGVuIiwidG9vbC5zdGFzaWduLmRlYnVnLmZvbnRfc2l6ZSI6ImhpZGRlbiIsInRvb2wuc3Rhc2lnbi5kZWJ1Zy5wb3NpdGlvbl9vZmZzZXQiOiJoaWRkZW4iLCJ0b29sLnN0YXNpZ24uZGVidWcubGV0dGVyX3NwYWNpbmciOiJoaWRkZW4iLCJ0b29sLnN0YXNpZ24uZGVidWcuZm9vdGVyX2Jhcl9nZW9tZXRyeSI6ImhpZGRlbiIsInRvb2wuc3Rhc2lnbi5kZWJ1Zy5sb2NhbF9mb250X3F1ZXJ5IjoiaGlkZGVuIiwidG9vbC5zdGFzaWduLmFjY2Vzcy52aWV3IjoiZW5hYmxlZCIsInRvb2wuc3Rhc2lnbi5hY2Nlc3MudXNlIjoiZW5hYmxlZCIsInRvb2wuc3Rhc2lnbi5kZXNpZ24uYmVpamluZy52aWV3IjoiZW5hYmxlZCIsInRvb2wuc3Rhc2lnbi5kZXNpZ24uYmVpamluZy51c2UiOiJlbmFibGVkIiwidG9vbC5zdGFzaWduLmRlc2lnbi5zaGFuZ2hhaS52aWV3IjoiaGlkZGVuIiwidG9vbC5zdGFzaWduLmRlc2lnbi5zaGFuZ2hhaS51c2UiOiJoaWRkZW4iLCJ0b29sLndhbGwuYWNjZXNzLnZpZXciOiJlbmFibGVkIiwidG9vbC53YWxsLmFjY2Vzcy51c2UiOiJlbmFibGVkIiwidG9vbC5zdGFsaW5lLmFjY2Vzcy52aWV3IjoiaGlkZGVuIiwidG9vbC5zdGFsaW5lLmFjY2Vzcy51c2UiOiJoaWRkZW4iLCJ0b29sLnByb2plY3QuYWNjZXNzLnZpZXciOiJoaWRkZW4iLCJ0b29sLnByb2plY3QuYWNjZXNzLnVzZSI6ImhpZGRlbiIsInRvb2wud2FsbC5zZXR0aW5nLmRlZmF1bHRfZW50cnkiOiJoaWRkZW4iLCJ0b29sLnN0YXNpZ24uc2V0dGluZy5kZWZhdWx0X2VudHJ5IjoiZGlzYWJsZWQiLCJ0b29sLnN0YWxpbmUuc2V0dGluZy5kZWZhdWx0X2VudHJ5IjoiaGlkZGVuIiwidG9vbC5wcm9qZWN0LnNldHRpbmcuZGVmYXVsdF9lbnRyeSI6ImhpZGRlbiIsInRvb2wudml0b29sLmVkaXQudGV4dF9sYXlvdXQiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuZWRpdC5zdWJ3YXlfc3RyaXAiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuZWRpdC5ib2FyZF9zaXplIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmVkaXQuZHVhbF9ib2FyZCI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5lZGl0Lmdyb3VwX2FsaWduIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmVkaXQuY2FudmFzX2JhY2tncm91bmQiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuZWRpdC5vbmVfY2xpY2tfcmVmcmVzaCI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5lZGl0Lmljb25fY3VzdG9tX2NvbG9yIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmltcG9ydC5tZW51IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmltcG9ydC5qc29uIjoiZGlzYWJsZWQiLCJ0b29sLnZpdG9vbC5pbXBvcnQudGVtcGxhdGVzIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmV4cG9ydC5wbmciOiJlbmFibGVkX3dhdGVybWFyayIsInRvb2wudml0b29sLmV4cG9ydC50cmFuc3BhcmVudF9wbmciOiJlbmFibGVkX3dhdGVybWFyayIsInRvb2wudml0b29sLmV4cG9ydC5zdmciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuZXhwb3J0Lmpzb24iOiJlbmFibGVkIiwidG9vbC52aXRvb2wuZXhwb3J0LnppcCI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5leHBvcnQubW9kZWxfM2QiOiJlbmFibGVkX3dhdGVybWFyayIsInRvb2wudml0b29sLmV4cG9ydC5taW5lY3JhZnRfcGFjayI6ImhpZGRlbiIsInRvb2wudml0b29sLmFpLnNjYW4iOiJlbmFibGVkIiwidG9vbC52aXRvb2wuYWkuY29ycmVjdGlvbiI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5kZWJ1Zy5ydW50aW1lX3BhbmVsIjoiaGlkZGVuIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMDEudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjAxLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjAyLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4wMi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4wMy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMDMudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMDQudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjA0LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjA1LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4wNS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4wNi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMDYudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMDcudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjA3LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjA4LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4wOC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4wOS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMDkudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMTAudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjEwLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjExLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4xMS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4xMi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMTIudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMTMudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjEzLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjE0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4xNC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4xNS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMTUudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMTYudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjE2LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjE3LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4xNy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4xOC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMTgudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMTkudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjE5LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjIwLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4yMC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4yMS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMjEudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMjIudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjIyLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjIzLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4yMy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4yNC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMjQudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMjUudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjI1LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjI2LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4yNi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4yNy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMjcudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMjgudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjI4LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjI5LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4yOS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4zMC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMzAudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmxpbmUuMzEudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjMxLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5saW5lLjMyLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMubGluZS4zMi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMDEudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMDEudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4wMi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4wMi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjI4LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjI4LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMjkudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMjkudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4wMy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4wMy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjA0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMud2F5LjA0LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMDUudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy53YXkuMDUudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4wNi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLndheS4wNi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjAzLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMDQudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMDQudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4wNS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4wNS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjA2LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjA2LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMDgudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMDgudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4zNy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4zNy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjA5LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjA5LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMTAudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMTAudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4xMS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4xMS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjEyLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjEyLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMTMudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMTMudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4xNC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4xNC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjE1LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjE1LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMTYudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMTYudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4xNy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4xNy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjE4LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjE4LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMTkudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMTkudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4yMC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4yMC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjIxLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjIxLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMjIudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMjIudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4yMy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4yMy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjI0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjI0LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMjUudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMjUudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4yOC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4yOC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjI2LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjI2LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMjcudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMjcudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4zMy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4zMy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjM1LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjM1LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMjkudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMjkudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4zMC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4zMC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjMxLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjMxLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMzIudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdG4uMzIudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4zNC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN0bi4zNC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjM2LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3RuLjM2LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGgudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGgudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4wMS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4wMS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjAzLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjAzLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMDIudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMDIudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4wNC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4wNC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmh1YjA0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmh1YjA0LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguaHViMDMudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguaHViMDMudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5odWIwMi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5odWIwMi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmh1YjA1LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmh1YjA1LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguaHViMDEudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguaHViMDEudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC55bC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC55bC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmJ3LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmJ3LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguc3BhY2UudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguc3BhY2UudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMwMS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMwMS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczEzLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczEzLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMTQudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMTQudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMxNS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMxNS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczAyLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczAyLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMTYudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMTYudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMxNy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMxNy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczE4LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczE4LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMDMudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMDMudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMxOS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMxOS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczIwLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczIwLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMjEudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMjEudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMwNC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMwNC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczIyLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczIyLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMjMudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMjMudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMyNC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMyNC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczA1LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczA1LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMjUudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMjUudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMyNi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMyNi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczA2LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczA2LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMjcudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMjcudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMyOC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMyOC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczA3LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczA3LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMDgudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMDgudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4wOS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4wOS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjEwLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjEwLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMTEudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMTEudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4xMi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4xMi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjEzLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjEzLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMTQudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMTQudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4xNS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4xNS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjE2LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjE2LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMTcudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMTcudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4xOC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4xOC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjE5LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjE5LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMjAudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMjAudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4yMS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4yMS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLnNwYWNlLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLnNwYWNlLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIubG9uZy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi5sb25nLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4xMC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4xMC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjExLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjExLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMTIudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMTIudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4xMy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4xMy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjE0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjE0LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMTUudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMTUudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4xNi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4xNi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjE3LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjE3LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMTgudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMTgudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4xOS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4xOS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjIwLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjIwLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMjEudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMjEudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4yMi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4yMi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjIzLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjIzLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMjQudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMjQudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4yNS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4yNS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjI2LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjI2LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMjcudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMjcudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4yOC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4yOC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjI5LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjI5LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMzAudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMzAudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4zMS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4zMS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjMyLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjMyLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMzMudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMzMudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4zNC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4zNC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjM1LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjM1LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMzYudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMzYudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMwOC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMwOC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczA5LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczA5LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMTAudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguY2xzMTAudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMxMS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC5jbHMxMS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczEyLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmNsczEyLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguZG90LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmRvdC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmEudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguYS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjA2LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjA2LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMDcudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMDcudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4wOC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4wOC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjA5LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjA5LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMTAudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMTAudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4xMS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4xMS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjEyLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjEyLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMTMudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMTMudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4xNC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4xNC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjE1LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjE1LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMTYudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMTYudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4xNy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4xNy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjE4LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjE4LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMTkudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMTkudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4yMC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4yMC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjIxLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjIxLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMjIudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMjIudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4yMy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4yMy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjI0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjI0LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMjUudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMjUudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4yNi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4yNi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjI3LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjI3LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMjgudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguMjgudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4yOS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC4yOS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjMwLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLjMwLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGgub25lLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLm9uZS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLnR3by52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC50d28udXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLm90aC50aHIudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGgudGhyLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5vdGguZm91LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMub3RoLmZvdS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuZXhpdC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi5leGl0LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIudGV4dC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi50ZXh0LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMDMudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMDMudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4wNC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4wNC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjA1LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuc3ViLjA1LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMDYudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5zdWIuMDYudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4wNy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLnN1Yi4wNy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjM3LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzLjM3LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMzgudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHMuMzgudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4zOS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNscy4zOS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMDEudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjAxLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjAyLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4wMi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4wMy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMDMudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMDQudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjA0LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjA1LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4wNS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4wNi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMDYudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMDcudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjA3LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjA4LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4wOC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4wOS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMDkudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMTAudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjEwLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjExLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4xMS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4xMi52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMTIudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMTMudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjEzLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjE0LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4xNC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4xNS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMTUudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMTYudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjE2LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjE3LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4xNy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4xOC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMTgudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMTkudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjE5LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjIwLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4yMC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4yMS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMjEudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMjIudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjIyLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjIzLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4yMy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4yNC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMjQudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMjUudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjI1LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjI2LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4yNi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4yNy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMjcudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMjgudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjI4LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjI5LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4yOS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4zMC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMzAudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQuYmFzaWNfYXNzZXRzLmNsc3MuMzEudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjMxLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LmJhc2ljX2Fzc2V0cy5jbHNzLjMyLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5iYXNpY19hc3NldHMuY2xzcy4zMi51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjMzLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjMzLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuMzQudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuMzQudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy4zNS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy4zNS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjM2LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjM2LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuMzcudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuMzcudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy4zOC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy4zOC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjM5LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjM5LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuNDAudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuNDAudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy40MS52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy40MS51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjQyLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjQyLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuNDMudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuNDMudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy40NC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy40NC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjQ1LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjQ1LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuNDYudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuNDYudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy40Ny52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy40Ny51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjQ4LnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjQ4LnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuNDkudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5jb250ZW50LnByaW1lX2ljb25fc2V0LmNsc3MuNDkudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy41MC52aWV3IjoiZW5hYmxlZCIsInRvb2wudml0b29sLmNvbnRlbnQucHJpbWVfaWNvbl9zZXQuY2xzcy41MC51c2UiOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjUxLnZpZXciOiJlbmFibGVkIiwidG9vbC52aXRvb2wuY29udGVudC5wcmltZV9pY29uX3NldC5jbHNzLjUxLnVzZSI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5hY2Nlc3MudmlldyI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5hY2Nlc3MudXNlIjoiZW5hYmxlZCIsInRvb2wudml0b29sLnNldHRpbmcuZGVmYXVsdF9lbnRyeSI6ImRpc2FibGVkIiwidG9vbC52aXRvb2wuZWRpdC50aGVtZV9hIjoiZW5hYmxlZCIsInRvb2wudml0b29sLmVkaXQudGhlbWVfYiI6ImVuYWJsZWQiLCJ0b29sLnZpdG9vbC5lZGl0LnRoZW1lX2MiOiJlbmFibGVkIiwidG9vbC53ZWJtYXAudGltZXRhYmxlLm9wZXJhdGlvbnMiOiJoaWRkZW4iLCJ0b29sLndlYm1hcC5kZWJ1Zy50aW1ldGFibGVfdGVzdCI6ImhpZGRlbiIsInRvb2wud2VibWFwLmNhY2hlLnRpbGUiOiJkaXNhYmxlZCIsInRvb2wud2VibWFwLmNhY2hlLnBpcF92aWRlbyI6ImRpc2FibGVkIiwidG9vbC53ZWJtYXAuZWRpdG9yLnRvZ2dsZSI6ImhpZGRlbiIsInRvb2wud2VibWFwLmVkaXQubWFwX3NhdmUiOiJoaWRkZW4iLCJ0b29sLndlYm1hcC5lZGl0LnN0YXRpb25fbGF5b3V0IjoiaGlkZGVuIiwidG9vbC53ZWJtYXAuZWRpdC5sYXlvdXRfaW1hZ2UiOiJoaWRkZW4iLCJ0b29sLndlYm1hcC5lZGl0LnRpbWV0YWJsZV93cml0ZSI6ImhpZGRlbiIsInRvb2wud2VibWFwLmVkaXQudGltZXRhYmxlX2JhdGNoIjoiaGlkZGVuIiwidG9vbC53ZWJtYXAuZWRpdC50aW1ldGFibGVfcHJvcGFnYXRlIjoiaGlkZGVuIiwidG9vbC53ZWJtYXAuZWRpdC50aW1ldGFibGVfb3ZlcnJpZGUiOiJoaWRkZW4iLCJ0b29sLndlYm1hcC5lZGl0LmZhcmVfd3JpdGUiOiJoaWRkZW4iLCJ0b29sLndlYm1hcC5lZGl0Lmdyb3VwX3Zpc2liaWxpdHkiOiJoaWRkZW4iLCJ0b29sLndlYm1hcC5kZWJ1Zy5tZXRyaWNzIjoiaGlkZGVuIiwidG9vbC53ZWJtYXAuZGVidWcuY2FjaGVfcGFuZWwiOiJoaWRkZW4iLCJ0b29sLndlYm1hcC5hZG1pbi5jb25zb2xlIjoiaGlkZGVuIiwidG9vbC53ZWJtYXAuYWNjZXNzLnZpZXciOiJlbmFibGVkIiwidG9vbC53ZWJtYXAuYWNjZXNzLnVzZSI6ImVuYWJsZWQiLCJ0b29sLndlYm1hcC5zZXR0aW5nLmRlZmF1bHRfZW50cnkiOiJkaXNhYmxlZCIsInRvb2wud2VibWFwLmxhbmcua28iOiJlbmFibGVkIiwidG9vbC53ZWJtYXAubGFuZy56aC1ISyI6ImVuYWJsZWQiLCJ0b29sLndlYm1hcC5sYW5nLnpoLVRXIjoiZW5hYmxlZCIsInRvb2wud2VibWFwLmNpdHkuc2hhbmdoYWkiOiJoaWRkZW4iLCJ0b29sLndlYm1hcC5jaXR5LnNoZW56aGVuIjoiaGlkZGVuIiwidG9vbC53ZWJtYXAuY2l0eS5ob25na29uZyI6ImhpZGRlbiIsInRvb2wudHJhaW5sY2QuYWNjZXNzLnZpZXciOiJoaWRkZW4iLCJ0b29sLnRyYWlubGNkLmFjY2Vzcy51c2UiOiJoaWRkZW4iLCJ0b29sLnZpc3R1ZGlvLmFjY2Vzcy52aWV3IjoiaGlkZGVuIiwidG9vbC52aXN0dWRpby5hY2Nlc3MudXNlIjoiaGlkZGVuIiwidG9vbC50cmFpbmxjZC5zZXR0aW5nLmRlZmF1bHRfZW50cnkiOiJoaWRkZW4iLCJ0b29sLnZpc3R1ZGlvLnNldHRpbmcuZGVmYXVsdF9lbnRyeSI6ImhpZGRlbiIsInRvb2wuc3RhdGlvbi5zZXR0aW5nLmRlZmF1bHRfZW50cnkiOiJlbmFibGVkIiwidG9vbC5zdGFzaWduLmV4cG9ydC5tb2RlbF8zZCI6ImVuYWJsZWRfd2F0ZXJtYXJrIiwidG9vbC5zdGFzaWduLmltcG9ydC5vcGVubWFwIjoiZW5hYmxlZCIsInRvb2wuc3Rhc2lnbi5pbXBvcnQubWFwMiI6ImVuYWJsZWQiLCJ0b29sLnN0YXRpb24ubWFuYWdlIjoiaGlkZGVuIiwidG9vbC5zdGF0aW9uLmVkaXQiOiJoaWRkZW4iLCJ0b29sLnN0YXRpb24uZXhwb3J0Lmpzb24iOiJoaWRkZW4iLCJ0b29sLnN0YXRpb24uZXhwb3J0LnBuZyI6ImhpZGRlbiIsInRvb2wuc3RhdGlvbi5leHBvcnQuc3ZnIjoiaGlkZGVuIiwidG9vbC5zdGF0aW9uLmV4cG9ydC5ndGZzIjoiaGlkZGVuIiwidG9vbC5zdGF0aW9uLmV4cG9ydC5pbWRmIjoiaGlkZGVuIiwidG9vbC5zdGF0aW9uLmV4cG9ydC5nbGIiOiJoaWRkZW4iLCJ0b29sLnN0YXRpb24uZXhwb3J0LnVzZHoiOiJoaWRkZW4iLCJ0b29sLnN0YXRpb24uYWNjZXNzLnZpZXciOiJoaWRkZW4iLCJ0b29sLnN0YXRpb24uYWNjZXNzLnVzZSI6ImhpZGRlbiIsInBsdWdpbi5wYWxldHRlLmN1c3RvbV9lZGl0IjoiZW5hYmxlZCIsInBsdWdpbi5kZXZpY2Vfc2Nhbm5lci52aWV3IjoiaGlkZGVuIiwicGx1Z2luLmRldmljZV9zY2FubmVyLnVzZSI6ImhpZGRlbiIsInBsdWdpbi5vdGhlcnMudmlldyI6ImVuYWJsZWQiLCJwbHVnaW4ub3RoZXJzLnVzZSI6ImVuYWJsZWQiLCJwbHVnaW4ub3RoZXJzLmltcG9ydF9zdmciOiJlbmFibGVkIiwicGx1Z2luLmNsc3NfZGl5LnZpZXciOiJlbmFibGVkIiwicGx1Z2luLmNsc3NfZGl5LnVzZSI6ImVuYWJsZWQiLCJ0b29sLndhbGwuZXhwb3J0LnBuZyI6ImVuYWJsZWRfd2F0ZXJtYXJrIiwidG9vbC53YWxsLmltcG9ydC5vcGVubWFwIjoiZW5hYmxlZCIsInRvb2wud2FsbC5pbXBvcnQubWFwMiI6ImVuYWJsZWQiLCJ0b29sLndhbGwubW9kZS5sb25nIjoiZW5hYmxlZCIsInRvb2wud2FsbC5tb2RlLnNob3J0IjoiZW5hYmxlZCIsInRvb2wud2FsbC5tb2RlLnNob3J0X2NvbG9yZWQiOiJlbmFibGVkIiwidG9vbC53YWxsLmVkaXQuYmFzaWNfbW9kdWxlIjoiZW5hYmxlZCIsInRvb2wud2FsbC5lZGl0LnRleHRfbW9kdWxlIjoiZW5hYmxlZCIsInRvb2wud2FsbC5lZGl0LmxheWVyX21lcmdlIjoiZW5hYmxlZCIsInRvb2wud2FsbC5lZGl0LmxheWVyX2FsaWduIjoiZW5hYmxlZCIsInRvb2wud2FsbC5lZGl0LmR1YWxfYm9hcmQiOiJlbmFibGVkIiwidG9vbC53YWxsLmNvbG9yLmRlZmF1bHRfYmx1ZSI6ImVuYWJsZWQiLCJ0b29sLndhbGwuY29sb3IuZmFjaWxpdHlfYmx1ZSI6ImVuYWJsZWQiLCJ0b29sLndhbGwuY29sb3IubGluZV9wYWxldHRlIjoiZW5hYmxlZCIsInRvb2wud2FsbC5jb2xvci5jdXN0b21fc3dpdGNoIjoiZW5hYmxlZCIsInRvb2wud2FsbC5haS5zY2FuIjoiaGlkZGVuIn0sInBlcm1pc3Npb25Tb3VyY2UiOiJiYXNpYyIsInVwZ3JhZGVQbGFucyI6eyJ0ZXN0Ijoib3BlbiIsInByaW1lIjoiY2xvc2VkIn19');
          var bytes = new Uint8Array(raw.length);
          for (var i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i);
          return JSON.parse(new TextDecoder('utf-8').decode(bytes));
        } catch(e) {
          return {user: null, groups: [{id: 'guest', name: '游客'}], permissions: {'tool.vitool.access.view':'enabled','tool.vitool.access.use':'enabled','tool.vitool.edit.theme_a':'enabled','tool.vitool.edit.theme_b':'enabled','tool.vitool.edit.theme_c':'enabled','tool.vitool.edit.theme_d':'enabled'}, permissionSource: 'public'};
        }
      }
      function guestResponse(){
        return new Response(JSON.stringify(guestBootstrap()), {status: 200, headers: {'Content-Type': 'application/json'}});
      }
      // WebKit fetch() cannot read file: URLs, but this tool loads its
      // SVG/template assets with fetch('./assets/...'). Route local
      // GETs through XHR (allowed for file URLs in this web view) and
      // hand back a real Response so .text()/.json()/.arrayBuffer()
      // and .ok behave as the page expects.
      function fileFetch(url){
        return new Promise(function(resolve, reject){
          var xhr = new XMLHttpRequest();
          xhr.open('GET', url, true);
          xhr.responseType = 'arraybuffer';
          xhr.onload = function(){
            var ok = (xhr.status === 200 || xhr.status === 0);
            try { resolve(new Response(xhr.response, {status: ok ? 200 : 404})); }
            catch(e) { reject(e); }
          };
          xhr.onerror = function(){ reject(new TypeError('Failed to fetch')); };
          xhr.send();
        });
      }
      function isLocalUrl(u){
        if (!u) return false;
        if (u.indexOf('file:') === 0) return true;
        if (/^(https?:|blob:|data:)/.test(u)) return false;
        return true; // relative to the file:// page
      }
      window.fetch = function(input, init){
        var url = (typeof input === 'string') ? input : (input && input.url) || '';
        var isBootstrap = url.indexOf('permission-bootstrap') !== -1;
        var target = (typeof input === 'string') ? absUrl(input) : input;
        var p;
        var method = (init && init.method) || (input && input.method) || 'GET';
        if (!isBootstrap && typeof target === 'string' && String(method).toUpperCase() === 'GET' && isLocalUrl(target)) {
          p = fileFetch(target);
        } else {
          try { p = realFetch(target, init); } catch(e) { p = Promise.reject(e); }
        }
        if (!isBootstrap) return p;
        return p.then(function(r){ return (r && r.ok) ? r : guestResponse(); }, function(){ return guestResponse(); });
      };
    })();
    """

    private var downloadDestinations: [ObjectIdentifier: URL] = [:]


    /// ViTool anti-embed workaround (see ToolWebView.safariEmbed):
    /// the toolDownload handler is registered only after each page
    /// load finishes and removed when a new navigation starts, so
    /// centralgo.site's load-time check never sees a message handler.
    var deferToolDownloadHandler = false
    var toolDownloadProxy: WeakScriptHandler?

    /// Offline MainSign package mode (see ToolWebView.offlineMainSign):
    /// bundled mainsign:// pages stay in the shell, http(s)
    /// main-frame navigations go to Safari.
    var offlineMainSign = false

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        if deferToolDownloadHandler {
            webView.configuration.userContentController.removeScriptMessageHandler(forName: "toolDownload")
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if deferToolDownloadHandler, let proxy = toolDownloadProxy {
            let ucc = webView.configuration.userContentController
            ucc.removeScriptMessageHandler(forName: "toolDownload")
            ucc.add(proxy, name: "toolDownload")
        }
    }

    // MARK: WKNavigationDelegate

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if navigationAction.shouldPerformDownload {
            decisionHandler(.download)
            return
        }
        if offlineMainSign, let url = navigationAction.request.url {
            // Offline MainSign package (toolbox 设计工具), policy
            // mirrored from the standalone MainSign shell: bundled
            // pages stay in the shell — only the designer and the
            // mirrored studio home are packaged, other tool pages
            // are not, so stay put instead of landing on a broken
            // page. http(s) main-frame navigations (help, account,
            // the online studio home) open in Safari so the offline
            // designer is not replaced by a page that needs the
            // network; subframe loads stay allowed (online import
            // embeds). fetch/XHR for the station database is not
            // navigation and is unaffected by this policy.
            if url.scheme == "blob" {
                decisionHandler(.download)
                return
            }
            if url.scheme == "data" {
                decisionHandler(.cancel)
                return
            }
            if url.scheme == "mainsign" {
                let page = url.lastPathComponent
                if page.hasSuffix(".html") && page != "mainsign.html" && page != "index.html" {
                    decisionHandler(.cancel)
                    return
                }
                decisionHandler(.allow)
                return
            }
            if url.scheme == "http" || url.scheme == "https" {
                if navigationAction.targetFrame?.isMainFrame == true {
                    decisionHandler(.cancel)
                    presentSafari(for: url)
                    return
                }
                decisionHandler(.allow)
                return
            }
        }
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            webView.load(URLRequest(url: url))
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        decisionHandler(navigationResponse.canShowMIMEType ? .allow : .download)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    // MARK: WKUIDelegate

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url {
            if offlineMainSign && (url.scheme == "http" || url.scheme == "https") {
                presentSafari(for: url)
            } else {
                webView.load(URLRequest(url: url))
            }
        }
        return nil
    }

    // MARK: WKDownloadDelegate

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let dest = FileManager.default.temporaryDirectory.appendingPathComponent(Self.safeName(suggestedFilename, fallback: "export"))
        try? FileManager.default.removeItem(at: dest)
        downloadDestinations[ObjectIdentifier(download)] = dest
        completionHandler(dest)
    }

    func downloadDidFinish(_ download: WKDownload) {
        if let dest = downloadDestinations.removeValue(forKey: ObjectIdentifier(download)) {
            presentShare(for: dest)
        }
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        downloadDestinations.removeValue(forKey: ObjectIdentifier(download))
    }

    // MARK: WKScriptMessageHandler (blob:/data: exports from JS)

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "toolDownload",
              let body = message.body as? [String: Any],
              let dataUrl = body["dataUrl"] as? String,
              let comma = dataUrl.firstIndex(of: ",") else { return }
        let header = String(dataUrl[..<comma])
        let payload = String(dataUrl[dataUrl.index(after: comma)...])
        let data: Data?
        if header.contains(";base64") {
            data = Data(base64Encoded: payload)
        } else {
            data = payload.removingPercentEncoding?.data(using: .utf8)
        }
        guard let bytes = data, !bytes.isEmpty else { return }
        var name = Self.safeName((body["name"] as? String) ?? "", fallback: "export")
        if (name as NSString).pathExtension.isEmpty {
            name += "." + Self.extensionFor(mime: Self.mime(fromHeader: header))
        }
        let dest = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try? FileManager.default.removeItem(at: dest)
        do {
            try bytes.write(to: dest)
            presentShare(for: dest)
        } catch {}
    }

    // MARK: Helpers

    private func presentSafari(for url: URL) {
        DispatchQueue.main.async {
            guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
                  let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else { return }
            var top = root
            while let presented = top.presentedViewController { top = presented }
            top.present(SFSafariViewController(url: url), animated: true)
        }
    }

    private func presentShare(for fileURL: URL) {
        DispatchQueue.main.async {
            guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
                  let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else { return }
            var top = root
            while let presented = top.presentedViewController { top = presented }
            // Image exports share as UIImage so the sheet offers
            // "Save Image" (a bare file URL never does); the file
            // name rides along as the subject. Other files share
            // as files, unchanged.
            let ext = fileURL.pathExtension.lowercased()
            let items: [Any]
            if ["png", "jpg", "jpeg"].contains(ext),
               let image = UIImage(contentsOfFile: fileURL.path) {
                items = [image]
            } else {
                items = [fileURL]
            }
            let avc = UIActivityViewController(activityItems: items, applicationActivities: nil)
            avc.setValue(fileURL.lastPathComponent, forKey: "subject")
            if let pop = avc.popoverPresentationController {
                pop.sourceView = top.view
                pop.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.midY, width: 0, height: 0)
                pop.permittedArrowDirections = []
            }
            top.present(avc, animated: true)
        }
    }

    private static func safeName(_ raw: String, fallback: String) -> String {
        let cleaned = raw.components(separatedBy: CharacterSet(charactersIn: "/\\:")).joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? fallback : cleaned
    }

    private static func mime(fromHeader header: String) -> String {
        var h = header
        if h.hasPrefix("data:") { h = String(h.dropFirst(5)) }
        return h.components(separatedBy: ";").first ?? ""
    }

    private static func extensionFor(mime: String) -> String {
        switch mime.lowercased() {
        case "image/png": return "png"
        case "image/jpeg": return "jpg"
        case "image/svg+xml": return "svg"
        case "image/gif": return "gif"
        case "application/zip": return "zip"
        case "application/pdf": return "pdf"
        case "text/plain": return "txt"
        case "application/json": return "json"
        default: return "bin"
        }
    }
}

// MARK: - Reserved structures （预留检索）

struct ReservedView: View {
    @EnvironmentObject var store: SettingsStore
    @StateObject private var reserved = ReservedStore()
    @State private var query = ""

    var body: some View {
        // 2026-12-02 (user): the reserved data is Beijing-only —
        // any other city sees just the notice, no Beijing rows.
        Group {
            if store.city != "bj" {
                List {
                    Text(store.t("rsv.bjOnly")).foregroundColor(.secondary)
                }
            } else {
        List {
            ForEach(reserved.groups(query: query), id: \.lines) { group in
                Section(group.lines) {
                    ForEach(group.items, id: \.station) { e in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Text(e.station).font(.headline)
                                Spacer()
                                ForEach(reserved.chips[e.station] ?? [], id: \.name) { chip in
                                    Text(chip.name)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(Color(hex: chip.text))
                                        .padding(.horizontal, 6).padding(.vertical, 2)
                                        .background(Color(hex: chip.color))
                                        .clipShape(RoundedRectangle(cornerRadius: 5))
                                }
                                if let r = e.reserved, !r.isEmpty {
                                    Text(r)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 6).padding(.vertical, 2)
                                        .background(Color.gray)
                                        .clipShape(RoundedRectangle(cornerRadius: 5))
                                }
                            }
                            if let loc = e.location, !loc.isEmpty {
                                HStack(alignment: .top, spacing: 6) {
                                    Text(store.t("rsv.location")).foregroundColor(.secondary).font(.footnote)
                                    Text(loc).font(.footnote)
                                }
                            }
                            if let st = e.status, !st.isEmpty {
                                HStack(alignment: .top, spacing: 6) {
                                    Text(store.t("rsv.status")).foregroundColor(.secondary).font(.footnote)
                                    Text(st).font(.footnote)
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
            if reserved.groups(query: query).isEmpty {
                Text(store.t("rsv.empty")).foregroundColor(.secondary)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            SettingsSearchBar(text: $query, prompt: store.t("rsv.searchPh"))
                .background(.bar)
        }
            }
        }
        .navigationTitle(store.t("more.reserved"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if store.city == "bj" { reserved.fetchChips(bridge: store.bridge) } }
    }
}

// MARK: - Siri

struct SiriView: View {
    @EnvironmentObject var store: SettingsStore
    @Environment(\.colorScheme) var colorScheme
    /// City engine for the armed-alert line badge (same
    /// NativeCityDataCache load as FlowView); nil until loaded.
    @State private var engine: TransferEngine?
    private let shortcutIDs = ["openApp", "firstTrain", "lastTrain", "lastTrainAlert", "nextTrainArrival", "planRoute",
                               "planViaRoute", "nearestStation", "timetable", "lineMap", "diagram"]
    // iCloud shortcut links (user-provided 2026-11-29). Rows listed here open
    // the link in the Shortcuts app; the rest keep the donate/editor flow.
    // Note: firstTrain intentionally shares openApp's link and lineMap shares
    // timetable's — as given by the user, do not "fix" without confirmation.
    private let shortcutLinks: [String: String] = [
        "openApp": "https://www.icloud.com/shortcuts/75791ed0b4d3496f864643527cbb98fe",
        "firstTrain": "https://www.icloud.com/shortcuts/44042f220c974388b3e8220d9c18c13f",
        "lastTrain": "https://www.icloud.com/shortcuts/b80d284f6a6a45868b500a2f9c0e1ac4",
        "lastTrainAlert": "https://www.icloud.com/shortcuts/e38f6c1efb764b23ae0b2c5662590f2f",
        "nextTrainArrival": "https://www.icloud.com/shortcuts/2f53116bd0504aca81122396b94c8350",
        "planRoute": "https://www.icloud.com/shortcuts/14f826c227b849a8bcb20e2369b064f0",
        "planViaRoute": "https://www.icloud.com/shortcuts/3b395e3a55474f988b3e32464d7e43f0",
        "timetable": "https://www.icloud.com/shortcuts/6dd132381c5c4a1d8b4d60896b7fd89e",
        "lineMap": "https://www.icloud.com/shortcuts/9e6dbbbb5c3e4972bd00a417f4d53ecf",
        "diagram": "https://www.icloud.com/shortcuts/e348dc689d8947d5901e5662c23710de",
    ]

    private func openShortcutLink(_ id: String) {
        guard let raw = shortcutLinks[id], let url = URL(string: raw) else {
            store.addShortcut(id)
            return
        }
        UIApplication.shared.open(url)
    }

    private var headerIcon: UIImage? {
        if colorScheme == .dark, let dark = UIImage(named: "SetIconSiriHeaderDark") { return dark }
        return UIImage(named: "SetIconSiriHeader")
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    if let img = headerIcon {
                        Image(uiImage: img).resizable().scaledToFit()
                            .frame(width: 60, height: 60)
                            .clipShape(RoundedRectangle(cornerRadius: 13))
                    }
                    Text(store.t("siri.header")).font(.title.weight(.bold))
                        .padding(.top, 8)
                    Text(store.t("siri.cardIntro")).font(.body).foregroundColor(.secondary)
                    NavigationLink(value: SettingsRoute.siriHelp) {
                        Text(store.t("siri.learnMore"))
                    }
                    .font(.body).foregroundColor(.blue)
                    .padding(.top, 2)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(uiColor: .secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 24))
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
            }
            Section {
                ForEach(shortcutIDs, id: \.self) { id in
                    Button(action: { openShortcutLink(id) }) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.t("siri.\(id)")).font(.headline).foregroundColor(.primary)
                            Text(store.t("siri.say", vars: ["p": store.t("siri.\(id).p")]))
                                .font(.subheadline).foregroundColor(.secondary)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
            Section {
                Button(action: { store.openLastTrainAlertShortcut() }) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.t("siri.notif")).font(.headline).foregroundColor(.primary)
                            Text(store.t("siri.notif.desc")).font(.subheadline).foregroundColor(.secondary)
                        }
                        Spacer()
                        Text(store.notifStatusText()).foregroundColor(.secondary)
                    }
                    .padding(.vertical, 2)
                }
                // Currently armed alert (set via Siri's 末班车通知）:
                // line badge + station + last-train time, with a
                // 关闭 button that cancels the pending notifications.
                // Separate row so its button never conflicts with
                // the card's own tap (openLastTrainAlertShortcut).
                if let alert = store.lastTrainAlert {
                    HStack(spacing: 10) {
                        alertLineBadge(alert.line)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(alert.station).font(.subheadline).foregroundColor(.primary)
                            Text(store.t("siri.notif.current",
                                         vars: ["dir": alert.dir, "time": alert.time]))
                                .font(.caption).foregroundColor(.secondary)
                        }
                        Spacer()
                        Button(store.t("siri.notif.off")) { store.cancelLastTrainAlert() }
                            .buttonStyle(.borderless)
                            .foregroundColor(.red)
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .navigationTitle(store.t("more.siri"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            store.refreshNotifStatus()
            store.refreshLastTrainAlert()
            NativeCityDataCache.shared.load(store.city) { data in
                if let data = data {
                    engine = TransferEngine(data: data, lang: store.effectiveLanguage)
                }
            }
        }
    }

    /// Official-colour line badge for the armed alert's line
    /// (same flowLineChip lookup as FlowView; unknown lines get
    /// the grey fallback chip). Empty until the city data loads.
    @ViewBuilder private func alertLineBadge(_ name: String) -> some View {
        if let e = engine {
            let chip = e.flowLineChip(name)
            LineBadgeView(parts: e.badgeParts(lineKey: chip.key,
                                              lineName: chip.key.isEmpty ? name : nil),
                          colorHex: chip.color, textHex: chip.text)
        }
    }
}

struct SiriHelpView: View {
    @EnvironmentObject var store: SettingsStore
    // Same order as the shortcut list on SiriView.
    private let shortcutIDs = ["openApp", "firstTrain", "lastTrain", "lastTrainAlert", "nextTrainArrival", "planRoute",
                               "planViaRoute", "nearestStation", "timetable", "lineMap", "diagram"]

    var body: some View {
        List {
            Section {
                Text(store.t("siri.help.intro")).font(.body)
            }
            ForEach(shortcutIDs, id: \.self) { id in
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(store.t("siri.\(id)")).font(.headline)
                        Text(store.t("siri.say", vars: ["p": store.t("siri.\(id).p")]))
                            .font(.subheadline).foregroundColor(.secondary)
                        Text(store.t("siri.help.\(id)")).font(.body)
                    }
                    .padding(.vertical, 2)
                }
            }
            Section {
                Text(store.t("siri.help.outro")).font(.body)
            }
        }
        .navigationTitle(store.t("siri.help.title"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - About

// MARK: - About

/// About page in the WeChat layout (user 2026-12-06): centred icon +
/// app name + Version line on top, plain full-width rows below,
/// centred legal links + copyright line at the bottom. The four
/// WeChat rows come first （去评分 / 功能介绍 / 投诉 / 版本更新）;
/// every pre-existing entry is kept in the second row group.
struct AboutView: View {
    @EnvironmentObject var store: SettingsStore
    @Environment(\.colorScheme) private var scheme
    @State private var showRateAlert = false
    @State private var showUpdateResult = false
    @State private var showAppStoreNotListed = false

    private var appIcon: UIImage? {
        // Loose bundle files (decoded by build.sh from app/icons.json).
        // Dark variant by theme; light artwork as fallback.
        if scheme == .dark, let dark = UIImage(named: "AppIcon60x60@3x~dark") { return dark }
        return UIImage(named: "AppIcon60x60@3x")
    }

    /// "Version 1.0.0" only (user 2026-12-06: the tap-to-reveal
    /// build number is removed; the whatsnew marker still keys
    /// off CFBundleVersion in AppDelegate, untouched).
    private var versionText: String {
        store.t("more.about.versionLine", vars: ["v": store.shortVersion])
    }

    /// Message for the 版本更新 result alert (user 2026-12-06):
    /// new version (with release notes when the cloud file carries
    /// them), up to date (naming the current build), or failed.
    private var updateResultMessage: String {
        switch store.updateCheckResult {
        case .newVersion(let v, let b, let notes):
            let head = store.t("more.about.update.new", vars: ["v": v, "b": b])
            return notes.isEmpty ? head : head + "\n" + notes
        case .upToDate:
            return store.t("more.about.update.latest",
                           vars: ["v": store.shortVersion, "b": store.buildVersion])
        case .failed, nil:
            return store.t("more.about.update.failed")
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                mainRows
                secondaryRows
                footer
            }
            .padding(.bottom, 36)
        }
        .navigationTitle(store.t("more.about"))
        .navigationBarTitleDisplayMode(.inline)
        // 去评分： the app is not on the App Store, so the row explains
        // that and offers the GitHub project page instead.
        .alert(store.t("more.about.rate"), isPresented: $showRateAlert) {
            Button(store.t("more.about.rate.go")) { store.openRepo() }
            Button(store.t("native.done"), role: .cancel) {}
        } message: {
            Text(store.t("more.about.rate.msg"))
        }
        // 版本更新 (user 2026-12-06): tapping the row runs a real
        // check against the cloud version.json (SettingsStore
        // .checkForUpdate); this alert presents the result. A new
        // version offers the App Store button (pre-buried: falls
        // through to the not-listed alert below until appStoreID is
        // filled in) and the GitHub Releases page; up-to-date and
        // failed keep the Releases exit.
        .onChange(of: store.updateCheckResult) { result in
            if result != nil { showUpdateResult = true }
        }
        .alert(store.t("more.about.update"), isPresented: $showUpdateResult) {
            if case .newVersion = store.updateCheckResult {
                Button(store.t("more.about.update.appstore")) {
                    if !store.openAppStoreUpdate() { showAppStoreNotListed = true }
                }
            }
            Button(store.t("more.about.update.go")) { store.openReleases() }
            Button(store.t("native.done"), role: .cancel) {}
        } message: {
            Text(updateResultMessage)
        }
        // App Store not listed yet (pre-buried button, empty
        // appStoreID): explain and keep the GitHub Releases exit.
        .alert(store.t("more.about.update.appstore"), isPresented: $showAppStoreNotListed) {
            Button(store.t("more.about.update.go")) { store.openReleases() }
            Button(store.t("native.done"), role: .cancel) {}
        } message: {
            Text(store.t("more.about.update.notListed"))
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            if let icon = appIcon {
                Image(uiImage: icon).resizable().scaledToFit().frame(width: 72, height: 72)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            Text(store.t("app.name")).font(.title3.weight(.semibold))
            Text(versionText).font(.body).foregroundColor(.primary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 48)
        .padding(.bottom, 36)
    }

    private var mainRows: some View {
        VStack(spacing: 0) {
            hairline
            actionRow(store.t("more.about.rate")) { showRateAlert = true }
            navRow(store.t("more.whatsnew.title"), route: .whatsNew)
            actionRow(store.t("more.about.feedback")) { store.openIssues() }
            actionRow(store.t("more.about.update"),
                      value: store.updateChecking ? store.t("more.about.update.checking") : nil) {
                store.checkForUpdate()
            }
        }
    }

    /// Legal documents that are not bottom links. The contact
    /// channels （QQ交流群/小红书/抖音/抖音交流群/微信公众号/
    /// 微信交流群） moved to the 联系我们 page (user 2026-12-06
    /// 「都放到这个里面」) — About keeps only these three rows.
    private var secondaryRows: some View {
        VStack(spacing: 0) {
            // No leading hairline here (2026-12-06, user bug
            // report): the last main row already ends with one,
            // so hairline + 28pt gap + hairline read as a blank
            // row between 版本更新 and 第三方 SDK 与服务清单.
            navRow(store.t("more.sdkList"), route: .sdkList)
            navRow(store.t("more.dataSources"), route: .dataSources)
            navRow(store.t("more.copyright"), route: .copyright)
        }
        .padding(.top, 28)
    }

    private var footer: some View {
        VStack(spacing: 10) {
            Text(store.t("more.about.disclaimer"))
                .font(.footnote).foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            HStack(spacing: 18) {
                NavigationLink(value: SettingsRoute.agreement) {
                    Text("《\(store.t("more.agreement"))》")
                }
                .buttonStyle(.plain)
                NavigationLink(value: SettingsRoute.privacy) {
                    Text("《\(store.t("more.privacy"))》")
                }
                .buttonStyle(.plain)
            }
            .font(.footnote)
            .foregroundColor(Color(red: 0.341, green: 0.420, blue: 0.584))
            Text(store.t("more.about.rights"))
                .font(.footnote).foregroundColor(.secondary)
            // Fixed English copyright line below the localized one
            // (user 2026-12-06). Hidden in English UI, where the
            // localized line already reads exactly this.
            if store.effectiveLanguage != .english {
                Text("© Chengguaitong Team. All Rights Reserved.")
                    .font(.footnote).foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 44)
        .padding(.horizontal, 24)
    }

    // MARK: Row pieces

    private var hairline: some View {
        Divider().padding(.leading, 20)
    }

    private func rowLabel(_ title: String, value: String? = nil) -> some View {
        HStack(spacing: 8) {
            Text(title).foregroundColor(.primary)
            Spacer()
            if let value = value {
                Text(value).foregroundColor(.secondary)
            }
            Image(systemName: "chevron.right").font(.footnote).foregroundColor(.secondary)
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }

    private func actionRow(_ title: String, value: String? = nil, action: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            Button(action: action) { rowLabel(title, value: value) }
                .buttonStyle(.plain)
            hairline
        }
    }

    private func navRow(_ title: String, route: SettingsRoute) -> some View {
        VStack(spacing: 0) {
            NavigationLink(value: route) { rowLabel(title) }
                .buttonStyle(.plain)
            hairline
        }
    }
}

// MARK: - 联系我们 (user 2026-12-06)

/// All contact channels in one place (user 2026-12-06「都放到这个
/// 里面」): moved out of About's second group, same rows, same
/// store actions (joinQQGroup / openXiaohongshu / openDouyin /
/// joinDouyinGroup / openWeChatOfficial), same copy-fallback
/// alerts. 微信交流群 pushes the cloud-QR page.
struct ContactView: View {
    @EnvironmentObject var store: SettingsStore
    @State private var showQQCopied = false
    @State private var showXhsCopied = false
    @State private var showWechatCopied = false
    @State private var showDouyinGroupCopied = false

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                hairline
                actionRow(store.t("more.about.qq"), value: "619939041") {
                    if !store.joinQQGroup() { showQQCopied = true }
                }
                actionRow(store.t("more.about.xhs"), value: "5950270134") {
                    if !store.openXiaohongshu() { showXhsCopied = true }
                }
                actionRow(store.t("more.about.douyinOfficial"), value: "34505309448") { store.openDouyin(userID: "34505309448") }
                actionRow(store.t("more.about.douyinGroup"), value: "730396422283") {
                    if !store.joinDouyinGroup() { showDouyinGroupCopied = true }
                }
                actionRow(store.t("more.about.wechat"), value: "Subway-tools-2026") {
                    if !store.openWeChatOfficial() { showWechatCopied = true }
                }
                navRow(store.t("more.about.wechatGroup"), route: .wechatGroup)
            }
            .padding(.top, 28)
            .padding(.bottom, 36)
        }
        .navigationTitle(store.t("more.contact"))
        .navigationBarTitleDisplayMode(.inline)
        // QQ交流群 fallback: QQ not installed / scheme cannot open,
        // the group number was copied instead (SettingsStore).
        .alert(store.t("more.about.qq"), isPresented: $showQQCopied) {
            Button(store.t("native.done"), role: .cancel) {}
        } message: {
            Text(store.t("more.about.qq.copied"))
        }
        // 小红书 fallback: Xiaohongshu not installed / scheme cannot
        // open, the ID was copied instead (SettingsStore).
        .alert(store.t("more.about.xhs"), isPresented: $showXhsCopied) {
            Button(store.t("native.done"), role: .cancel) {}
        } message: {
            Text(store.t("more.about.xhs.copied"))
        }
        // 微信公众号： no reliable WeChat scheme for a specific
        // official account, the WeChat ID was copied instead
        // (SettingsStore).
        .alert(store.t("more.about.wechat"), isPresented: $showWechatCopied) {
            Button(store.t("native.done"), role: .cancel) {}
        } message: {
            Text(store.t("more.about.wechat.copied"))
        }
        // 抖音交流群： no reliable Douyin scheme to open a specific
        // group by number, the group number was copied instead
        // (SettingsStore).
        .alert(store.t("more.about.douyinGroup"), isPresented: $showDouyinGroupCopied) {
            Button(store.t("native.done"), role: .cancel) {}
        } message: {
            Text(store.t("more.about.douyinGroup.copied"))
        }
    }

    // MARK: Row pieces (same style as AboutView)

    private var hairline: some View {
        Divider().padding(.leading, 20)
    }

    private func rowLabel(_ title: String, value: String? = nil) -> some View {
        HStack(spacing: 8) {
            Text(title).foregroundColor(.primary)
            Spacer()
            if let value = value {
                Text(value).foregroundColor(.secondary)
            }
            Image(systemName: "chevron.right").font(.footnote).foregroundColor(.secondary)
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }

    private func actionRow(_ title: String, value: String? = nil, action: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            Button(action: action) { rowLabel(title, value: value) }
                .buttonStyle(.plain)
            hairline
        }
    }

    private func navRow(_ title: String, route: SettingsRoute) -> some View {
        VStack(spacing: 0) {
            NavigationLink(value: route) { rowLabel(title) }
                .buttonStyle(.plain)
            hairline
        }
    }
}

// MARK: - 微信交流群 (cloud QR, user 2026-12-06)

/// 微信群只能扫码进群、二码 7 天过期（当前码 2026-12-13 前有效），
/// 所以二维码图不打包进 App：固定从 jsDelivr 拉取
/// (web/wechat-group-qr.png on test/structure)，每次打开都绕缓存
/// 拉最新图；维护方每周换图后需对该 URL 做 jsDelivr purge。
/// 加载失败显示占位文案 + 重试，不白屏。
struct WechatGroupQRView: View {
    @EnvironmentObject var store: SettingsStore
    @State private var image: UIImage?
    @State private var failed = false
    @State private var showShare = false

    private static let qrURLString =
        "https://cdn.jsdelivr.net/gh/Andy-transport/Subway-Tools@test/structure/web/wechat-group-qr.png"

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: 320)
                        .contextMenu {
                            Button { showShare = true } label: {
                                Label(store.t("more.about.wechatGroup.save"),
                                      systemImage: "square.and.arrow.down")
                            }
                        }
                    Button(store.t("more.about.wechatGroup.save")) { showShare = true }
                        .buttonStyle(.borderedProminent)
                } else if failed {
                    VStack(spacing: 12) {
                        Image(systemName: "qrcode")
                            .font(.system(size: 44))
                            .foregroundColor(.secondary)
                        Text(store.t("more.about.wechatGroup.failed"))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                        Button(store.t("map.retry")) { load() }
                            .buttonStyle(.bordered)
                    }
                    .frame(minHeight: 320)
                } else {
                    ProgressView()
                        .frame(minHeight: 320)
                }
                Text(store.t("more.about.wechatGroup.hint"))
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 32)
            .padding(.bottom, 36)
        }
        .navigationTitle(store.t("more.about.wechatGroup"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if image == nil && !failed { load() } }
        .sheet(isPresented: $showShare) {
            if let image {
                WechatGroupShareSheet(image: image)
            }
        }
    }

    private func load() {
        failed = false
        // Cache-busting: jsDelivr edge cache + local cache both
        // bypassed so a weekly QR swap shows up on next open.
        let bust = Int(Date().timeIntervalSince1970)
        guard let url = URL(string: "\(Self.qrURLString)?t=\(bust)") else {
            failed = true
            return
        }
        var req = URLRequest(url: url)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.timeoutInterval = 20
        URLSession.shared.dataTask(with: req) { data, response, _ in
            let ok = (response as? HTTPURLResponse).map { (200..<300).contains($0.statusCode) } ?? false
            let img = (ok ? data : nil).flatMap { UIImage(data: $0) }
            DispatchQueue.main.async {
                if let img { image = img } else { failed = true }
            }
        }.resume()
    }
}

/// Share sheet for the QR image: sharing as UIImage offers
/// 「保存图像」 (Save Image) straight to Photos — same mechanism
/// as the Notes result share (NSPhotoLibraryAddUsageDescription
/// already in Info.plist).
struct WechatGroupShareSheet: UIViewControllerRepresentable {
    let image: UIImage

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let vc = UIActivityViewController(activityItems: [image], applicationActivities: nil)
        if let pop = vc.popoverPresentationController {
            pop.permittedArrowDirections = []
        }
        return vc
    }

    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
/// 截长图 share payload (客流 page, 2026-12-06) — mirrors
/// NotesView's NotesSharePayload/NotesImageItemSource (those
/// are private to NotesView.swift): the image rides as an
/// activity item source so the sheet previews the image
/// itself and offers 保存图像 (NSPhotoLibraryAddUsageDescription
/// already in Info.plist).
private struct FlowLongSharePayload: Identifiable {
    let id = UUID()
    let items: [Any]
    let subject: String
}

private final class FlowLongImageItemSource: NSObject, UIActivityItemSource {
    private let image: UIImage
    private let title: String

    init(image: UIImage, title: String) {
        self.image = image
        self.title = title
        super.init()
    }

    func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any {
        image
    }

    func activityViewController(_ activityViewController: UIActivityViewController, itemForActivityType activityType: UIActivity.ActivityType?) -> Any? {
        image
    }

    func activityViewControllerLinkMetadata(_ activityViewController: UIActivityViewController) -> LPLinkMetadata? {
        let metadata = LPLinkMetadata()
        metadata.title = title
        metadata.imageProvider = NSItemProvider(object: image)
        return metadata
    }
}

private struct FlowLongActivityView: UIViewControllerRepresentable {
    let items: [Any]
    let subject: String

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
        vc.setValue(subject, forKey: "subject")
        return vc
    }

    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {
        if let pop = vc.popoverPresentationController, pop.sourceView == nil {
            pop.sourceView = vc.view
            pop.sourceRect = CGRect(x: vc.view.bounds.midX, y: vc.view.bounds.midY, width: 0, height: 0)
            pop.permittedArrowDirections = []
        }
    }
}


// MARK: - 信息通知 / 票价提示 (2026-12-06, user)

/// One service-alert entry (web/service-alerts.json schema —
/// same file the web timetable cards read).
struct NoticeAlertItem: Decodable, Identifiable {
    var id: String { city + "|" + title + "|" + from }
    let city: String
    let type: String
    let title: String
    let body: String
    let from: String
    let to: String?
    let source: String?
}

/// 信息通知： the current city's service notices, fetched from
/// the same jsDelivr file as the web cards. Pull-to-refresh
/// (user: 通知加刷新) plus a toolbar refresh button.
struct NoticeView: View {
    @EnvironmentObject var store: SettingsStore
    @State private var alerts: [NoticeAlertItem] = []
    @State private var loaded = false

    private var visible: [NoticeAlertItem] {
        let today = Self.todayString()
        return alerts.filter { a in
            a.city == store.city && (a.to == nil || a.to! >= today)
        }
    }

    static func todayString() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f.string(from: Date())
    }

    func load() async {
        guard let url = URL(string: "https://cdn.jsdelivr.net/gh/Andy-transport/Subway-Tools@test/structure/web/service-alerts.json") else { return }
        var req = URLRequest(url: url)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        if let (data, _) = try? await URLSession.shared.data(for: req),
           let decoded = try? JSONDecoder().decode([NoticeAlertItem].self, from: data) {
            alerts = decoded
        }
        loaded = true
    }

    var body: some View {
        List {
            if visible.isEmpty {
                Text(store.t(loaded ? "notice.empty" : "map.downloadingShort"))
                    .foregroundColor(.secondary)
            }
            ForEach(visible) { a in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(store.t("alerts.type." + a.type))
                            .font(.caption).bold()
                            .foregroundColor(.accentColor)
                        Spacer()
                        Text(a.to == nil ? a.from : a.from + " – " + a.to!)
                            .font(.caption).foregroundColor(.secondary)
                    }
                    Text(a.title).font(.headline)
                    Text(a.body).font(.subheadline).foregroundColor(.secondary)
                    if let s = a.source {
                        Text(store.t("alerts.source", vars: ["s": s]))
                            .font(.caption).foregroundColor(.secondary)
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .navigationTitle(store.t("more.notice"))
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: { Task { await load() } }) {
                    Image(systemName: "arrow.clockwise")
                }
            }
        }
        .refreshable { await load() }
        .task { await load() }
    }
}

/// 票价提示： per-city fare rules (web/fare-info.json), shown
/// for the current city and following city switches.
struct FareTipView: View {
    @EnvironmentObject var store: SettingsStore
    @State private var fares: [String: String] = [:]
    @State private var loaded = false

    func load() async {
        guard let url = URL(string: "https://cdn.jsdelivr.net/gh/Andy-transport/Subway-Tools@test/structure/web/fare-info.json") else { return }
        var req = URLRequest(url: url)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        if let (data, _) = try? await URLSession.shared.data(for: req),
           let decoded = try? JSONDecoder().decode([String: String].self, from: data) {
            fares = decoded
        }
        loaded = true
    }

    var body: some View {
        List {
            Section(header: Text(store.t("city." + store.city))) {
                if let text = fares[store.city] {
                    Text(text).font(.body)
                } else {
                    Text(store.t(loaded ? "faretip.empty" : "map.downloadingShort"))
                        .foregroundColor(.secondary)
                }
            }
        }
        .navigationTitle(store.t("more.faretip"))
        .refreshable { await load() }
        .task { await load() }
    }
}
