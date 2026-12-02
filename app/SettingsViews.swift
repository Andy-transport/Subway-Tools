import SwiftUI
import PhotosUI
import UIKit
import WebKit

// MARK: - Native Settings pages (SDK 27.2 Apple UI, SwiftUI) — 26H08 sync
//
// Structure mirrors the test-line 26H06 web Settings (#moreSheet):
// account card first, then ONE fused card — 切换城市 → 通用 → 定位 →
// 隐私政策 → 功能介绍 → 即将开通 → 里程排名 → 客流 → 简报 → 车型检索 →
// 关于. Every row is a real NavigationLink push (the web's fake-push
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
            // 1. Account card (first on the home, web 26E117).
            Section {
                NavigationLink(value: SettingsRoute.profile) {
                    HStack(spacing: 12) {
                        if let p = store.profile {
                            if let data = Data(base64Encoded: p.avatar.dataURIBody()),
                               let img = UIImage(data: data) {
                                Image(uiImage: img).resizable().scaledToFill()
                                    .frame(width: 42, height: 42).clipShape(Circle())
                            } else {
                                Circle().fill(Color.accentColor).frame(width: 42, height: 42)
                                    .overlay(Text(p.initial).font(.system(size: 18, weight: .semibold)).foregroundColor(.white))
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(p.name).font(.headline)
                                Text(store.t("profile.developer")).font(.subheadline).foregroundColor(.secondary)
                                Text("ID: \(p.id) · \(store.t("profile.since")): \(p.since)")
                                    .font(.subheadline).foregroundColor(.secondary)
                            }
                        } else {
                            Circle().fill(Color.secondary.opacity(0.2)).frame(width: 42, height: 42)
                                .overlay(Image(systemName: "person.fill").foregroundColor(.secondary))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(store.t("profile.login")).font(.headline)
                                Text(store.t("profile.tapLogin")).font(.subheadline).foregroundColor(.secondary)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            // 2. Fused card — row order identical to web 26H06.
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
        }
        .navigationTitle(store.t("app.name"))
        .onAppear {
            store.refreshFromWeb()
            briefing.refresh()
        }
    }
}

private extension String {
    /// Body of a `data:image/...;base64,...` URI ("" when not a data URI).
    func dataURIBody() -> String {
        guard let comma = firstIndex(of: ",") else { return self }
        return String(self[index(after: comma)...])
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
    @State private var bjExpanded = false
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
                            if city.key == "bj" {
                                // Beijing row expands to its two map types
                                // instead of switching (web onCityRowTap).
                                bjExpanded.toggle()
                            } else {
                                bjExpanded = false
                                store.setCity(city.key)
                            }
                        }) {
                            HStack(spacing: 12) {
                                CityLogoImage(imageName: city.logoImageName)
                                Text(store.effectiveLanguage == .english ? city.nameEn :
                                     (store.effectiveLanguage == .zhHant ? city.nameHant : city.nameHans))
                                    .foregroundColor(.primary)
                                Spacer()
                                if store.city == city.key {
                                    Image(systemName: "checkmark").foregroundColor(.accentColor)
                                } else if city.key == "bj" {
                                    Image(systemName: bjExpanded ? "chevron.down" : "chevron.right")
                                        .foregroundColor(.secondary).font(.footnote)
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
                    if city.key == "bj" && bjExpanded {
                        // Beijing map types (web pickBjMapType): 配线图 / 线路图.
                        Button(action: { store.setBjMapType("track") }) {
                            HStack {
                                Text(store.t("map.type.track")).foregroundColor(.primary)
                                    .padding(.leading, 40)
                                Spacer()
                                if store.city == "bj" && store.bjMapType == "track" {
                                    Image(systemName: "checkmark").foregroundColor(.accentColor)
                                }
                            }
                        }
                        Button(action: { store.setBjMapType("line") }) {
                            HStack {
                                Text(store.t("map.type.line")).foregroundColor(.primary)
                                    .padding(.leading, 40)
                                Spacer()
                                if store.city == "bj" && store.bjMapType == "line" {
                                    Image(systemName: "checkmark").foregroundColor(.accentColor)
                                }
                            }
                        }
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
            Section {
                HStack { Text(store.t("app.name")) }
                Button(action: { store.showFullVersion.toggle() }) {
                    HStack {
                        Text(store.t("more.version", vars: ["v": store.showFullVersion
                            ? "v\(store.shortVersion) (\(store.buildVersion))"
                            : store.shortVersion]))
                            .foregroundColor(.primary)
                        Spacer()
                    }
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
                        } else {
                            Text(store.t("siri.notif.desc")).font(.subheadline).foregroundColor(.secondary)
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
                NavigationLink(value: SettingsRoute.toolbox) {
                    HStack(spacing: 12) {
                        SetIcon(name: "SetIconMoreTools")
                        Text(store.t("more.moreTools")).foregroundColor(.primary)
                        BetaBadge()
                    }
                }
            } footer: {
                Text(store.t("more.cache.note")).font(.footnote)
            }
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

// MARK: - Privacy policy

struct PrivacyView: View {
    @EnvironmentObject var store: SettingsStore

    // The policy text is one string with blank-line-separated blocks:
    // title, "updated" line, then "N. Heading\nbody" sections. Render
    // each section as its own List section so headings read as
    // headings (semibold) instead of one undifferentiated text blob.
    private var blocks: [String] {
        store.t("privacy.body")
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
        .navigationTitle(store.t("more.privacy"))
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
                        Text(store.t("ranking.src", vars: ["s": row.source, "d": row.date])
                             + (row.note.isEmpty ? "" : " · \(row.note)"))
                            .font(.footnote).foregroundColor(.secondary)
                    }
                    Spacer()
                    Text(store.t("ranking.km", vars: ["n": row.km])).font(.headline)
                }
                .padding(.vertical, 2)
            }
            Section {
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
    @StateObject private var flow = FlowStore()
    // Line badges in the 昨日各线客流 list need the city's line
    // colours/names — same TransferEngine the timetable/search
    // tabs build from NativeCityDataCache.
    @State private var engine: TransferEngine?

    var body: some View {
        List {
            if let entry = flow.city(for: store.city) {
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
                    flowKV(store.t("flow.daily"), store.t("flow.wanDay", vars: ["n": flowNum(f.dailyAvgWan)]),
                           sub: f.dailyAvgPeriod ?? "", derived: f.dailyAvgDerived == true)
                    if let d = flow.daily[f.key] {
                        flowKV(store.t("flow.yesterday"), store.t("flow.wanDay", vars: ["n": flowNum(d.dailyWan)]),
                               sub: d.date ?? "")
                    }
                    if let d = flow.daily[f.key], let dlines = d.lines, !dlines.isEmpty {
                        Text(store.t("flow.yesterdayLines")).font(.subheadline).foregroundColor(.secondary)
                        ForEach(dlines, id: \.line) { ln in
                            HStack(spacing: 8) {
                                lineBadge(ln.line)
                                Text(ln.line)
                                Spacer()
                                Text(store.t("flow.wan", vars: ["n": flowNum(ln.dailyWan)])).foregroundColor(.secondary)
                            }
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
                        ForEach(lines, id: \.line) { ln in
                            HStack {
                                Text(ln.line)
                                if let p = ln.period, !p.isEmpty {
                                    Text(p).font(.footnote).foregroundColor(.secondary)
                                }
                                Spacer()
                                Text(store.t("flow.wanDay", vars: ["n": flowNum(ln.dailyAvgWan)])).foregroundColor(.secondary)
                            }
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
            Section {
                Text(store.t("flow.note")).font(.footnote).foregroundColor(.secondary)
            }
        }
        .navigationTitle(store.t("more.flow"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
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
        .onAppear {
            flow.refreshDaily()
            NativeCityDataCache.shared.load(store.city) { data in
                if let data = data {
                    engine = TransferEngine(data: data, lang: store.effectiveLanguage)
                }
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
        .onAppear { briefing.refresh() }
    }
}

// MARK: - Train search

struct TrainsView: View {
    @EnvironmentObject var store: SettingsStore
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var trains = TrainsStore()
    @State private var query = ""
    // china-emu page chosen by tapping a local result (line page when
    // derivable, else the result city's page); nil = follow current city.
    @State private var emuTargetURL: URL?

    // Verbatim from web TRAIN_OFFICIAL_SITES (template.html).
    private static let officialSites: [String: String] = [
        "bj": "https://www.bjsubway.com", "sh": "https://www.shmetro.com",
        "cd": "https://www.chengdurail.com", "sz": "https://www.szmc.net",
        "cq": "https://www.cqmetro.cn", "tj": "https://www.tjgdjt.com",
        "qd": "https://www.qd-metro.com", "sy": "https://www.symtc.com",
        "cc": "https://www.ccqg.com", "dl": "https://www.dltransgrp.com",
        "wx": "http://www.wxmetro.net", "hb": "http://www.harbin-metro.com",
    ]

    // china-emu.cn city page slugs (checked against the site's city
    // index 2026-11-29: capitalized pinyin — Beijing, Xian, Suzhou,
    // Harbin, Shijiazhuang, Jinhua, Qingdao, Luoyang, Wuxi and
    // Chongqing opened directly; the rest follow the same pattern).
    private static let emuSlugs: [String: String] = [
        "bj": "Beijing", "sy": "Shenyang", "sh": "Shanghai", "hb": "Harbin",
        "dl": "Dalian", "jh": "Jinhua", "cz": "Changzhou", "cq": "Chongqing",
        "cc": "Changchun", "sz": "Shenzhen", "cd": "Chengdu", "qd": "Qingdao",
        "sjz": "Shijiazhuang", "tj": "Tianjin", "wx": "Wuxi", "ly": "Luoyang", "dg": "Dongguan", "ty": "Taiyuan", "nt": "Nantong", "lz": "Lanzhou", "hhht": "Hohhot", "tz": "Taizhou",
        "gz": "Guangzhou", "nj": "Nanjing", "wh": "Wuhan", "hz": "Hangzhou",
        "zz": "Zhengzhou", "xa": "Xian", "su": "Suzhou", "hf": "Hefei",
        "jn": "Jinan", "cs": "Changsha", "fz": "Fuzhou", "km": "Kunming",
        "nc": "Nanchang",
    ]

    private var emuURL: URL? {
        let slug = Self.emuSlugs[store.city] ?? "Beijing"
        return URL(string: "https://www.china-emu.cn/Trains/UrbanRails/City/\(slug)/")
    }

    // GB/T 2260 administrative-code prefixes for china-emu line pages:
    // /UrbanRails/Line/{gb4}{line:02d}/ — verified 2026-11-29 against
    // Beijing L1 (110001), Shenyang L1 (210101), Guangzhou L3 (440103);
    // the rest are the standard codes under the same scheme.
    private static let emuGB4: [String: String] = [
        "bj": "1100", "tj": "1200", "sh": "3100", "cq": "5000",
        "sy": "2101", "dl": "2102", "cc": "2201", "hb": "2301",
        "nj": "3201", "wx": "3202", "cz": "3204", "su": "3205",
        "hz": "3301", "jh": "3307", "hf": "3401", "fz": "3501",
        "nc": "3601", "jn": "3701", "qd": "3702", "zz": "4101",
        "ly": "4103", "dg": "4419", "ty": "1401", "nt": "3206", "lz": "6201", "hhht": "1501", "tz": "3310", "wh": "4201", "cs": "4301", "gz": "4401",
        "sz": "4403", "cd": "5101", "km": "5301", "xa": "6101",
        "sjz": "1301",
    ]

    /// Tap target for a local result (user 2026-11-29: 搜索点击直接在
    /// App内跳转）: the china-emu line page for the result's line when
    /// a line number is derivable, else the result city's page. Model
    /// detail pages use site-internal ids (M-1015-T.html) that cannot
    /// be derived from the model name, so the line page (which lists
    /// the model) is the closest in-app target.
    private func emuTapURL(cityKey: String, train: TrainEntry) -> URL? {
        if let gb = Self.emuGB4[cityKey], let n = Self.lineNumber(train.line) {
            return URL(string: "https://www.china-emu.cn/UrbanRails/Line/\(gb)\(String(format: "%02d", n))/")
        }
        let slug = Self.emuSlugs[cityKey] ?? "Beijing"
        return URL(string: "https://www.china-emu.cn/Trains/UrbanRails/City/\(slug)/")
    }

    /// First number in a line label ("13号线/18号线" → 13,
    /// "亦庄线（24号线）" → 24), ignoring letter-prefixed codes
    /// ("S1线"/"T1线" → nil, those fall back to the city page).
    private static func lineNumber(_ line: String) -> Int? {
        let chars = Array(line)
        var i = 0
        while i < chars.count {
            if chars[i].isNumber {
                if i > 0, chars[i - 1].isLetter, chars[i - 1].isASCII { return nil }
                var j = i
                while j < chars.count, chars[j].isNumber { j += 1 }
                guard j - i <= 2, let n = Int(String(chars[i..<j])), (1...99).contains(n) else { return nil }
                return n
            }
            i += 1
        }
        return nil
    }

    private var groups: [(city: TrainCity, trains: [TrainEntry])] {
        query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? [] : trains.results(for: query)
    }

    private var officialSite: (name: String, url: String)? {
        guard groups.count == 1, let url = Self.officialSites[groups[0].city.key] else { return nil }
        return (groups[0].city.name, url)
    }

    var body: some View {
        ScrollViewReader { proxy in
        List {
            if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && groups.isEmpty {
                Text(store.t("more.trains.none")).foregroundColor(.secondary)
            }
            if let site = officialSite {
                Section {
                    Button(action: {
                        if let u = URL(string: site.url) {
                            store.bridge?.settingsOpenExternal(u, fallback: nil)
                        }
                    }) {
                        HStack {
                            Text(store.t("more.trains.site", vars: ["name": site.name])).foregroundColor(.primary)
                            Spacer()
                            Image(systemName: "arrow.up.right").font(.footnote).foregroundColor(.secondary)
                        }
                    }
                }
            }
            ForEach(groups.indices, id: \.self) { gi in
                let group = groups[gi]
                Section(store.effectiveLanguage == .english ? (group.city.name_en ?? group.city.name) : group.city.name) {
                    ForEach(group.trains, id: \.model) { tr in
                        Button(action: {
                            emuTargetURL = emuTapURL(cityKey: group.city.key, train: tr)
                            withAnimation { proxy.scrollTo("emuWebSection", anchor: .top) }
                        }) {
                            VStack(alignment: .leading, spacing: 2) {
                                if let img = tr.img, let u = URL(string: img) {
                                    AsyncImage(url: u) { image in
                                        image.resizable().scaledToFit()
                                    } placeholder: {
                                        Color.clear.frame(height: 0)
                                    }
                                    .frame(maxHeight: 120)
                                }
                                Text(tr.model).font(.headline)
                                Text("\(tr.maker) · \(tr.line)").font(.subheadline).foregroundColor(.secondary)
                                if let spec = tr.spec {
                                    Text(spec).font(.footnote).foregroundColor(.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            if let emu = emuTargetURL ?? emuURL {
                Section {
                    EmuCityWebView(url: emu, dark: colorScheme == .dark)
                        .frame(height: 560)
                        .listRowInsets(EdgeInsets())
                        .id("emuWebSection")
                }
            }
        }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: store.t("more.trains.ph"))
        .navigationTitle(store.t("more.trains"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { trains.refresh() }
        .onChange(of: store.city) { _ in emuTargetURL = nil }
    }
}

// MARK: - Toolbox （工具箱 BETA: ViTool / RMP / 预留检索）

struct ToolboxView: View {
    @EnvironmentObject var store: SettingsStore
    @Environment(\.dismiss) private var dismiss
    @State private var gatePw = ""
    @State private var gateErr = false
    @State private var gateUnlocked = false

    var body: some View {
        Group {
            if gateUnlocked {
                List {
                    NavigationLink(value: SettingsRoute.toolPassword(tool: .vitool)) {
                        HStack(spacing: 12) {
                            SetIcon(name: "SetIconTest")
                            Text(store.t("more.test")).foregroundColor(.primary)
                            BetaBadge()
                        }
                    }
                    NavigationLink(value: SettingsRoute.toolPassword(tool: .rmp)) {
                        HStack(spacing: 12) {
                            SetIcon(name: "SetIconRmp")
                            Text("RMP").foregroundColor(.primary)
                            BetaBadge()
                        }
                    }
                    NavigationLink(value: SettingsRoute.reserved) {
                        HStack(spacing: 12) {
                            SetIcon(name: "SetIconReserved", darkName: "SetIconReservedDark")
                            Text(store.t("more.reserved")).foregroundColor(.primary)
                            BetaBadge()
                        }
                    }
                }
            } else {
                // Entry password gate (user 2026-11-29): same style as
                // the tool password pages — nav back + Cancel / OK,
                // no full-width Back button.
                List {
                    Section {
                        SecureField(store.t("more.test.pw"), text: $gatePw)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled(true)
                            .onSubmit { unlockGate() }
                    }
                    Section {
                        HStack(spacing: 12) {
                            Button(store.t("native.cancel")) { dismiss() }
                                .buttonStyle(.bordered)
                            Spacer()
                            Button(store.t("more.test.ok")) { unlockGate() }
                                .buttonStyle(.borderedProminent)
                        }
                    }
                    if gateErr {
                        Section {
                            Text(store.t("more.test.wrong")).foregroundColor(.red).font(.footnote)
                        }
                    }
                }
            }
        }
        .navigationTitle(store.t("more.moreTools"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func unlockGate() {
        if gatePw.trimmingCharacters(in: .whitespacesAndNewlines) == "aB3xK8mP2vL5nQ4z" {
            gateErr = false
            gateUnlocked = true
        } else {
            gateErr = true
        }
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
    var title: String { self == .rmp ? "RMP" : "ViTool" }
}

/// Password gate for the toolbox web tools. Native page: navigation
/// back (top-left) + Cancel / OK only — no full-width Back button
/// (user 2026-11-29). Exiting via the nav back always works.
struct ToolPasswordView: View {
    @EnvironmentObject var store: SettingsStore
    @Environment(\.dismiss) private var dismiss
    let tool: ToolboxTool
    @State private var pw = ""
    @State private var pwErr = false
    @State private var unlocked = false

    var body: some View {
        Group {
            if unlocked {
                ToolWebView(url: tool.url, safariEmbed: tool == .vitool)
            } else {
                List {
                    Section {
                        SecureField(store.t("more.test.pw"), text: $pw)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled(true)
                            .onSubmit { unlock() }
                    }
                    Section {
                        HStack(spacing: 12) {
                            Button(store.t("native.cancel")) { dismiss() }
                                .buttonStyle(.bordered)
                            Spacer()
                            Button(store.t("more.test.ok")) { unlock() }
                                .buttonStyle(.borderedProminent)
                        }
                    }
                    if pwErr {
                        Section {
                            Text(store.t("more.test.wrong")).foregroundColor(.red).font(.footnote)
                        }
                    }
                }
            }
        }
        .navigationTitle(tool.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func unlock() {
        // Same check as the web's unlockTest (template.html).
        let want = tool == .rmp ? "ASDF-BJ-2184" : "ASDF-BJ-0211"
        if pw.trimmingCharacters(in: .whitespacesAndNewlines) == want {
            pwErr = false
            unlocked = true
        } else {
            pwErr = true
        }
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
        config.userContentController = ucc
        let wv = WKWebView(frame: .zero, configuration: config)
        if safariEmbed {
            wv.customUserAgent = Self.safariUserAgent
        }
        wv.navigationDelegate = context.coordinator
        wv.uiDelegate = context.coordinator
        wv.load(URLRequest(url: url))
        return wv
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
    static func dismantleUIView(_ uiView: WKWebView, coordinator: ToolWebCoordinator) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "toolDownload")
    }
}

/// china-emu.cn city page embedded in TrainsView (user 2026-11-29).
/// Same coordinator as the toolbox tools (download + in-place
/// navigation handling). Dark mode （user 2026-11-29: 深色模式只改
/// 背景，蓝色框也不动，文字也不动）: only the page-level background
/// goes dark — html/body plus full-page shell containers get a dark
/// background-color; text, line-color borders/blocks, card
/// backgrounds and images all keep the site's original colors.
/// The script also hides the site's own bottom tab bar and
/// breadcrumb row in both modes.
struct EmuCityWebView: UIViewRepresentable {
    let url: URL
    let dark: Bool
    func makeCoordinator() -> ToolWebCoordinator { ToolWebCoordinator() }
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let ucc = WKUserContentController()
        let proxy = WeakScriptHandler()
        proxy.target = context.coordinator
        ucc.add(proxy, name: "toolDownload")
        ucc.addUserScript(WKUserScript(source: ToolWebCoordinator.downloadScript,
                                       injectionTime: .atDocumentStart,
                                       forMainFrameOnly: false))
        ucc.addUserScript(WKUserScript(source: ToolWebCoordinator.emuDarkScript,
                                       injectionTime: .atDocumentStart,
                                       forMainFrameOnly: true))
        ucc.addUserScript(WKUserScript(source: "window.__emuDark && window.__emuDark(\(dark))",
                                       injectionTime: .atDocumentEnd,
                                       forMainFrameOnly: true))
        config.userContentController = ucc
        let wv = WKWebView(frame: .zero, configuration: config)
        wv.navigationDelegate = context.coordinator
        wv.uiDelegate = context.coordinator
        wv.isOpaque = false
        wv.backgroundColor = .systemBackground
        wv.scrollView.backgroundColor = .systemBackground
        context.coordinator.emuCityURL = url.absoluteString
        context.coordinator.emuDarkWanted = dark
        wv.load(URLRequest(url: url))
        return wv
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {
        let c = context.coordinator
        if c.emuCityURL != url.absoluteString {
            c.emuCityURL = url.absoluteString
            uiView.load(URLRequest(url: url))
        }
        if c.emuDarkWanted != dark {
            c.emuDarkWanted = dark
            uiView.evaluateJavaScript("window.__emuDark && window.__emuDark(\(dark))", completionHandler: nil)
        }
    }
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

    private var downloadDestinations: [ObjectIdentifier: URL] = [:]

    // MARK: china-emu embedded page (TrainsView) — unused on the
    // ToolWebView path (emuDarkWanted stays nil there).

    var emuCityURL: String?
    var emuDarkWanted: Bool?

    static let emuDarkScript = """
    (function(){
      if (window.__emuDark) return;
      var st = document.createElement('style');
      st.textContent = 'html.__emu-dark{background:#000!important}' +
        'html.__emu-dark body{background:#000!important}' +
        'html.__emu-dark .__emu-shell{background-color:#000!important}' +
        'html.__emu-dark .__emu-card{background-color:#000!important}' +
        'html.__emu-dark .__emu-wtxt{color:#fff!important}';
      (document.head || document.documentElement).appendChild(st);
      // Dark mode darkens backgrounds only (user 2026-11-29:
      // 深色模式只改背景，蓝色框也不动； follow-up same day:
      // 这个底色还是改为黑色 + 黑色的文字改成白色）: the page
      // background AND card backgrounds go black, and near-black /
      // dark-gray text sitting on a darkened background turns white
      // so it stays readable. Colored text, line-color
      // borders/blocks and images keep the site's original colors.
      // html/body are darkened by the CSS above; darkenShell tags
      // full-page shell containers (≥90% of the viewport wide, ≥85%
      // tall — the wrappers whose solid background-color is the
      // canvas showing between cards) so their background-color
      // goes dark too. background-image is never touched.
      function darkenShell(){
        if (!document.body) return;
        var vh = window.innerHeight || 0, vw = window.innerWidth || 0;
        if (!vh || !vw) return;
        var els = document.querySelectorAll('body *');
        for (var i = 0; i < els.length; i++) {
          var el = els[i];
          var tag = el.tagName;
          if (tag === 'SCRIPT' || tag === 'STYLE' || tag === 'LINK' || tag === 'META') continue;
          if (el.classList.contains('__emu-shell')) continue;
          try {
            var r = el.getBoundingClientRect();
            if (r.width < vw * 0.9 || r.height < vh * 0.85) continue;
            var bg = getComputedStyle(el).backgroundColor;
            if (!bg || bg === 'transparent' || bg === 'rgba(0, 0, 0, 0)') continue;
            el.classList.add('__emu-shell');
          } catch(e){}
        }
      }
      function parseRGB(s){
        var m = /rgba?\\((\\d+),\\s*(\\d+),\\s*(\\d+)(?:,\\s*([\\d.]+))?\\)/.exec(s || '');
        if (!m) return null;
        return {r: +m[1], g: +m[2], b: +m[3], a: (m[4] === undefined ? 1 : +m[4])};
      }
      // True when el's text actually sits on a background that dark
      // mode turned black: walk up to the nearest ancestor with any
      // background; a background-image (photo) or a semi-transparent
      // background (caption bar over a photo) stops the walk with
      // false, a solid background decides by whether that ancestor
      // is a tagged shell/card. Reaching body means the text sits
      // directly on the page background, which the CSS above forces
      // to #000 in dark mode — that counts as black too (headings
      // and paragraphs on train detail pages live there, outside
      // any card; user 2026-12-02: 文字应该是白色).
      function textOnBlack(el){
        var n = el;
        while (n && n !== document.body) {
          var cs = getComputedStyle(n);
          if (cs.backgroundImage && cs.backgroundImage !== 'none') return false;
          var bg = parseRGB(cs.backgroundColor);
          if (bg && bg.a > 0) {
            if (bg.a < 0.99) return false;
            return n.classList.contains('__emu-card') || n.classList.contains('__emu-shell');
          }
          n = n.parentElement;
        }
        return true;
      }
      // Darken card backgrounds and whiten dark text on them. A card
      // candidate has a solid near-white/light-gray background-color
      // (all channels ≥200, spread ≤30 — saturated line-color blocks
      // and badges never qualify), no background-image (photo areas
      // and the hero image are never touched), card-like size and
      // text inside. Then, anywhere the text really sits on a black
      // background (textOnBlack — a darkened card/shell, or the
      // CSS-blackened page background itself), elements whose text
      // color is near-black/dark-gray (max channel ≤140, spread
      // ≤40 — colored text such as line red never qualifies) get
      // their color turned white.
      function darkenCards(){
        if (!document.body) return;
        var els = document.querySelectorAll('body *');
        var i, el, tag;
        for (i = 0; i < els.length; i++) {
          el = els[i];
          tag = el.tagName;
          if (tag === 'SCRIPT' || tag === 'STYLE' || tag === 'LINK' || tag === 'META') continue;
          if (el.classList.contains('__emu-card') || el.classList.contains('__emu-shell')) continue;
          try {
            var cs = getComputedStyle(el);
            if (cs.backgroundImage && cs.backgroundImage !== 'none') continue;
            var bg = parseRGB(cs.backgroundColor);
            if (!bg || bg.a < 0.99) continue;
            var mn = Math.min(bg.r, bg.g, bg.b), mx = Math.max(bg.r, bg.g, bg.b);
            if (mn < 200 || mx - mn > 30) continue;
            var r = el.getBoundingClientRect();
            if (r.width < 40 || r.height < 20) continue;
            if (!((el.textContent || '').replace(/\\s+/g, ''))) continue;
            el.classList.add('__emu-card');
          } catch(e){}
        }
        for (i = 0; i < els.length; i++) {
          el = els[i];
          tag = el.tagName;
          if (tag === 'SCRIPT' || tag === 'STYLE' || tag === 'LINK' || tag === 'META') continue;
          if (el.classList.contains('__emu-wtxt')) continue;
          try {
            var fg = parseRGB(getComputedStyle(el).color);
            if (!fg || fg.a < 0.5) continue;
            var fmn = Math.min(fg.r, fg.g, fg.b), fmx = Math.max(fg.r, fg.g, fg.b);
            if (fmx > 140 || fmx - fmn > 40) continue;
            if (!textOnBlack(el)) continue;
            el.classList.add('__emu-wtxt');
          } catch(e){}
        }
      }
      // Hide the site's own bottom tab bar （动车组/线路/logo/旅程/话题）
      // in both modes — the app has its own tab bar below.
      function hideNav(){
        if (!document.body) return;
        var vh = window.innerHeight || 0;
        var done = false;
        var all = document.querySelectorAll('body *');
        for (var i = 0; i < all.length; i++) {
          var el = all[i];
          try {
            var cs = getComputedStyle(el);
            if (cs.position !== 'fixed') continue;
            var r = el.getBoundingClientRect();
            if (r.height === 0 || (vh > 0 && r.height > vh * 0.3)) continue;
            if (vh > 0 && Math.abs(r.bottom - vh) > 4) continue;
            var txt = el.textContent || '';
            if (txt.indexOf('动车组') !== -1 || txt.indexOf('话题') !== -1 || txt.indexOf('旅程') !== -1) {
              if (el.style.display !== 'none') el.style.setProperty('display', 'none', 'important');
              done = true;
            }
          } catch(e){}
        }
        if (!done) {
          var links = document.querySelectorAll('a');
          for (var j = 0; j < links.length && !done; j++) {
            var t = (links[j].textContent || '').replace(/\\s+/g, '');
            if (t !== '动车组' && t !== '话题' && t !== '旅程' && t !== '线路') continue;
            var node = links[j];
            for (var k = 0; k < 6 && node && node !== document.body; k++) {
              node = node.parentElement;
              if (!node) break;
              try {
                var ncs = getComputedStyle(node);
                var nr = node.getBoundingClientRect();
                if ((ncs.position === 'fixed' || ncs.position === 'sticky' ||
                     node.tagName === 'NAV' || node.tagName === 'FOOTER') &&
                    (vh === 0 || nr.height < vh * 0.3)) {
                  if (node.style.display !== 'none') node.style.setProperty('display', 'none', 'important');
                  done = true;
                  break;
                }
              } catch(e){}
            }
          }
        }
      }
      // Hide the site's breadcrumb row （主页 > 动车组列车 > 城市轨道交通 >
      // 北京的列车） in both modes — the app page already says where you are.
      // Anchor on the 主页 link, then take the smallest ancestor that also
      // carries another crumb label; the height cap keeps the hero image
      // and content cards above/below out of reach.
      function hideCrumb(){
        if (!document.body) return;
        var vh = window.innerHeight || 0;
        var links = document.querySelectorAll('a');
        for (var j = 0; j < links.length; j++) {
          var t = (links[j].textContent || '').replace(/\\s+/g, '');
          if (t !== '主页') continue;
          var node = links[j];
          for (var k = 0; k < 6 && node && node !== document.body; k++) {
            node = node.parentElement;
            if (!node || node === document.body) break;
            try {
              var txt = node.textContent || '';
              if (txt.indexOf('动车组列车') === -1 && txt.indexOf('城市轨道交通') === -1) continue;
              var r = node.getBoundingClientRect();
              if (r.height === 0 || r.height > 120 || (vh > 0 && r.height > vh * 0.2)) continue;
              if (node.style.display !== 'none') node.style.setProperty('display', 'none', 'important');
              break;
            } catch(e){}
          }
        }
      }
      // Hide the site footer (link columns 列车/线路/旅程/话题 +
      // 关于本站/使用协议与版权信息/隐私政策/参考文献/友情链接/京ICP备
      // + 慧伊创新 copyright line and logo) in both modes. Prefer a
      // real <footer>; otherwise anchor on a column entry （干线动车组
      // etc.) and take the smallest ancestor that also carries the
      // ICP filing / 友情链接 row — that is the footer box. The
      // copyright line and logo below it are hidden separately.
      // Position/height guards keep content cards out of reach.
      function hideFooter(){
        if (!document.body) return;
        var foots = document.querySelectorAll('footer');
        for (var i = 0; i < foots.length; i++) {
          if (foots[i].style.display !== 'none') foots[i].style.setProperty('display', 'none', 'important');
        }
        var docH = Math.max(document.body.scrollHeight || 0, document.documentElement.scrollHeight || 0);
        var yoff = window.pageYOffset || 0;
        var colMarks = ['干线动车组', '铁道搭乘指南', '高速综合检测列车', '全部内容'];
        var rowMarks = ['京ICP备', '友情链接', '关于本站'];
        var all = document.querySelectorAll('body *');
        for (var j = 0; j < all.length; j++) {
          var el = all[j];
          if (el.children.length > 0) continue;
          var txt = el.textContent || '';
          var hit = false;
          for (var m = 0; m < colMarks.length; m++) { if (txt.indexOf(colMarks[m]) !== -1) { hit = true; break; } }
          if (!hit) continue;
          var node = el;
          for (var k = 0; k < 8 && node && node !== document.body; k++) {
            node = node.parentElement;
            if (!node || node === document.body) break;
            try {
              var ntxt = node.textContent || '';
              var hasRow = false;
              for (var m2 = 0; m2 < rowMarks.length; m2++) { if (ntxt.indexOf(rowMarks[m2]) !== -1) { hasRow = true; break; } }
              if (!hasRow) continue;
              var r = node.getBoundingClientRect();
              if (r.height === 0) continue;
              if (docH > 0 && r.height > docH * 0.7) continue;
              if (docH > 0 && (r.top + yoff) < docH * 0.4) continue;
              if (node.style.display !== 'none') node.style.setProperty('display', 'none', 'important');
              break;
            } catch(e){}
          }
        }
        // Copyright line （慧伊创新 © …) and logo below the footer box.
        for (var c = 0; c < all.length; c++) {
          var cel = all[c];
          if (cel.children.length > 0) continue;
          var ctxt = cel.textContent || '';
          if (ctxt.indexOf('慧伊创新 ©') === -1 && ctxt.indexOf('慧伊创新©') === -1) continue;
          try {
            var cr = cel.getBoundingClientRect();
            if (docH > 0 && (cr.top + yoff) < docH * 0.4) continue;
            var cnode = cel;
            for (var ck = 0; ck < 2 && cnode.parentElement && cnode.parentElement !== document.body; ck++) {
              var pr = cnode.parentElement.getBoundingClientRect();
              if (pr.height > 120) break;
              cnode = cnode.parentElement;
            }
            if (cnode.style.display !== 'none') cnode.style.setProperty('display', 'none', 'important');
          } catch(e){}
        }
        var imgs = document.querySelectorAll('img');
        for (var n = 0; n < imgs.length; n++) {
          var im = imgs[n];
          var alt = im.getAttribute('alt') || '';
          var src = (im.getAttribute('src') || '').toLowerCase();
          if (alt.indexOf('慧伊') === -1 && src.indexOf('huyii') === -1) continue;
          try {
            var ir = im.getBoundingClientRect();
            if (docH > 0 && (ir.top + yoff) < docH * 0.4) continue;
            if (im.style.display !== 'none') im.style.setProperty('display', 'none', 'important');
          } catch(e){}
        }
      }
      // Hide the numbered reference list ([02]…[14] style entries) on
      // train detail pages. Anchor on an entry starting with [n],
      // then take the smallest ancestor holding at least three such
      // entries — that is the list container.
      function hideRefs(){
        if (!document.body) return;
        var inlineTags = {BR:1, SPAN:1, A:1, I:1, B:1, EM:1, STRONG:1, FONT:1, SUP:1, SUB:1};
        var all = document.querySelectorAll('body *');
        for (var i = 0; i < all.length; i++) {
          var el = all[i];
          var onlyInline = true;
          for (var q = 0; q < el.children.length; q++) {
            if (!inlineTags[el.children[q].tagName]) { onlyInline = false; break; }
          }
          if (!onlyInline) continue;
          var txt = el.textContent || '';
          if (!/^\\s*\\[\\d+\\]/.test(txt)) continue;
          var node = el;
          for (var k = 0; k < 5 && node && node !== document.body; k++) {
            node = node.parentElement;
            if (!node || node === document.body) break;
            try {
              var ntxt = node.textContent || '';
              var m = ntxt.match(/\\[\\d+\\]/g);
              if (!m || m.length < 3) continue;
              var r = node.getBoundingClientRect();
              if (r.height === 0) continue;
              if (node.style.display !== 'none') node.style.setProperty('display', 'none', 'important');
              break;
            } catch(e){}
          }
        }
        // A standalone 参考文献 heading above the list (not the
        // footer link of the same name).
        for (var h = 0; h < all.length; h++) {
          var hel = all[h];
          if (hel.tagName === 'A') continue;
          var ht = (hel.textContent || '').replace(/\\s+/g, '');
          if (ht !== '参考文献') continue;
          try {
            var hp = hel.parentElement;
            if (!hp) continue;
            var hm = (hp.textContent || '').match(/\\[\\d+\\]/g);
            if (!hm || hm.length < 3) continue;
            if (hel.style.display !== 'none') hel.style.setProperty('display', 'none', 'important');
          } catch(e){}
        }
      }
      // Hide the 简要说明 section (heading + body) on train detail
      // pages. Anchor on the exact heading text, then take the
      // smallest ancestor that also carries the body anchor
      // （本站并非CR或者CRRC官网…); fall back to heading + next
      // sibling when the body sits beside the heading.
      function hideBrief(){
        if (!document.body) return;
        var docH = Math.max(document.body.scrollHeight || 0, document.documentElement.scrollHeight || 0);
        var all = document.querySelectorAll('body *');
        for (var i = 0; i < all.length; i++) {
          var el = all[i];
          var t = (el.textContent || '').replace(/\\s+/g, '');
          if (t !== '简要说明') continue;
          // Innermost match only: skip wrappers whose child carries it.
          var inner = false;
          for (var q = 0; q < el.children.length; q++) {
            if ((el.children[q].textContent || '').replace(/\\s+/g, '') === '简要说明') { inner = true; break; }
          }
          if (inner) continue;
          try {
            var node = el;
            var hid = false;
            for (var k = 0; k < 4 && node && node !== document.body; k++) {
              node = node.parentElement;
              if (!node || node === document.body) break;
              var ntxt = node.textContent || '';
              if (ntxt.indexOf('本站并非') === -1) continue;
              var r = node.getBoundingClientRect();
              if (r.height === 0) continue;
              if (docH > 0 && r.height > docH * 0.6) continue;
              if (node.style.display !== 'none') node.style.setProperty('display', 'none', 'important');
              hid = true;
              break;
            }
            if (!hid) {
              if (el.style.display !== 'none') el.style.setProperty('display', 'none', 'important');
              var sib = el.nextElementSibling;
              if (sib && (sib.textContent || '').indexOf('本站并非') !== -1) {
                if (sib.style.display !== 'none') sib.style.setProperty('display', 'none', 'important');
              }
            }
          } catch(e){}
        }
      }
      var fixTimer = null;
      function fix(){
        if (fixTimer) clearTimeout(fixTimer);
        fixTimer = setTimeout(function(){
          if (document.documentElement.classList.contains('__emu-dark')) { darkenShell(); darkenCards(); }
          hideNav();
          hideCrumb();
          hideFooter();
          hideRefs();
          hideBrief();
        }, 60);
      }
      window.__emuFix = fix;
      window.__emuDark = function(on){
        document.documentElement.classList.toggle('__emu-dark', !!on);
        fix();
      };
      document.addEventListener('DOMContentLoaded', fix);
      window.addEventListener('load', fix);
      try {
        var mo = new MutationObserver(function(){ fix(); });
        mo.observe(document.documentElement, {childList: true, subtree: true, attributes: true, attributeFilter: ['style', 'class']});
      } catch(e){}
      fix();
    })();
    """

    /// ViTool anti-embed workaround (see ToolWebView.safariEmbed):
    /// the toolDownload handler is registered only after each page
    /// load finishes and removed when a new navigation starts, so
    /// centralgo.site's load-time check never sees a message handler.
    var deferToolDownloadHandler = false
    var toolDownloadProxy: WeakScriptHandler?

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
        if let on = emuDarkWanted {
            webView.evaluateJavaScript("window.__emuDark && window.__emuDark(\(on)); window.__emuFix && window.__emuFix()", completionHandler: nil)
        }
    }

    // MARK: WKNavigationDelegate

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if navigationAction.shouldPerformDownload {
            decisionHandler(.download)
            return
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
            webView.load(URLRequest(url: url))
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

    private func presentShare(for fileURL: URL) {
        DispatchQueue.main.async {
            guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
                  let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else { return }
            var top = root
            while let presented = top.presentedViewController { top = presented }
            let avc = UIActivityViewController(activityItems: [fileURL], applicationActivities: nil)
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
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: store.t("rsv.searchPh"))
        .navigationTitle(store.t("more.reserved"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { reserved.fetchChips(bridge: store.bridge) }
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
                               "nearestStation", "timetable", "lineMap", "diagram"]
    // iCloud shortcut links (user-provided 2026-11-29). Rows listed here open
    // the link in the Shortcuts app; the rest keep the donate/editor flow.
    // Note: firstTrain intentionally shares openApp's link and lineMap shares
    // timetable's — as given by the user, do not "fix" without confirmation.
    private let shortcutLinks: [String: String] = [
        "openApp": "https://www.icloud.com/shortcuts/75791ed0b4d3496f864643527cbb98fe",
        "firstTrain": "https://www.icloud.com/shortcuts/44042f220c974388b3e8220d9c18c13f",
        "lastTrain": "https://www.icloud.com/shortcuts/b80d284f6a6a45868b500a2f9c0e1ac4",
        "lastTrainAlert": "https://www.icloud.com/shortcuts/eb763857e6e440c6815e7cfedbca9530",
        "nextTrainArrival": "https://www.icloud.com/shortcuts/2f53116bd0504aca81122396b94c8350",
        "planRoute": "https://www.icloud.com/shortcuts/14f826c227b849a8bcb20e2369b064f0",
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
                               "nearestStation", "timetable", "lineMap", "diagram"]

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

// MARK: - Profile (local only) + Home City

struct ProfileView: View {
    @EnvironmentObject var store: SettingsStore
    @State private var nameDraft: String = ""
    @State private var avatarDraft: String = ""
    @State private var showPicker = false
    @State private var logoutArmed = false

    var body: some View {
        List {
            Section {
                HStack {
                    Spacer()
                    VStack(spacing: 8) {
                        Button(action: { showPicker = true }) {
                            avatarView(size: 88)
                        }
                        .buttonStyle(.plain)
                        Text(store.t("profile.avatarHint")).font(.footnote).foregroundColor(.secondary)
                    }
                    Spacer()
                }
                .padding(.vertical, 8)
            }
            Section {
                HStack {
                    Text(store.t("profile.name"))
                    TextField(store.t("profile.namePh"), text: $nameDraft)
                        .multilineTextAlignment(.trailing)
                        .onChange(of: nameDraft) { v in
                            if v.count > 24 { nameDraft = String(v.prefix(24)) }
                        }
                }
                HStack {
                    Text("ID")
                    Spacer()
                    Text(store.profile?.id ?? store.t("profile.idAuto")).foregroundColor(.secondary)
                }
                if let p = store.profile {
                    HStack {
                        Text(store.t("profile.since"))
                        Spacer()
                        Text(p.since).foregroundColor(.secondary)
                    }
                }
                NavigationLink(value: SettingsRoute.commonCity) {
                    HStack {
                        Text(store.t("profile.commonCity")).foregroundColor(.primary)
                        Spacer()
                        Text(commonCityName).foregroundColor(.secondary)
                    }
                }
            }
            Section {
                Button(action: { store.saveProfile(name: nameDraft, avatarDataURI: avatarDraft) }) {
                    HStack { Spacer(); Text(store.profile == nil ? store.t("profile.login") : store.t("profile.save")); Spacer() }
                }
            }
            if store.profile != nil {
                Section {
                    Button(action: {
                        if !logoutArmed {
                            logoutArmed = true
                            Task {
                                try? await Task.sleep(nanoseconds: 3_000_000_000)
                                logoutArmed = false
                            }
                        } else {
                            logoutArmed = false
                            store.logoutProfile()
                            nameDraft = ""
                            avatarDraft = ""
                        }
                    }) {
                        HStack { Spacer(); Text(logoutArmed ? store.t("profile.logoutConfirm") : store.t("profile.logout")).foregroundColor(.red); Spacer() }
                    }
                }
            }
        }
        .navigationTitle(store.t("profile.title"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            nameDraft = store.profile?.name ?? ""
            avatarDraft = store.profile?.avatar ?? ""
            store.refreshFromWeb()
        }
        .sheet(isPresented: $showPicker) {
            AvatarPicker { dataURI in avatarDraft = dataURI }
        }
    }

    private var commonCityName: String {
        guard let cc = store.profile?.commonCity,
              SettingsData.cities.contains(where: { $0.key == cc }) else {
            return store.t("profile.commonCityUnset")
        }
        return SettingsData.cityName(cc, lang: store.effectiveLanguage)
    }

    private func avatarView(size: CGFloat) -> some View {
        Group {
            if let data = Data(base64Encoded: avatarDraft.dataURIBody()), let img = UIImage(data: data) {
                Image(uiImage: img).resizable().scaledToFill().frame(width: size, height: size).clipShape(Circle())
            } else if let p = store.profile, !p.avatar.isEmpty,
                      let data = Data(base64Encoded: p.avatar.dataURIBody()), let img = UIImage(data: data) {
                Image(uiImage: img).resizable().scaledToFill().frame(width: size, height: size).clipShape(Circle())
            } else if let name = nameDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? store.profile?.name : nameDraft,
                      !name.isEmpty {
                Circle().fill(Color.accentColor).frame(width: size, height: size)
                    .overlay(Text(String(name.prefix(1))).font(.system(size: size * 0.4, weight: .semibold)).foregroundColor(.white))
            } else {
                Circle().fill(Color.secondary.opacity(0.2)).frame(width: size, height: size)
                    .overlay(Image(systemName: "person.fill").font(.system(size: size * 0.45)).foregroundColor(.secondary))
            }
        }
    }
}

struct CommonCityView: View {
    @EnvironmentObject var store: SettingsStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            Section {
                Button(action: {
                    store.recommendCommonCityByLoc()
                    dismiss()
                }) {
                    HStack {
                        Text(store.t("profile.commonCityLoc")).foregroundColor(.primary)
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote).foregroundColor(.secondary)
                    }
                }
            }
            Section {
                ForEach(SettingsData.cities, id: \.key) { city in
                    Button(action: {
                        store.setCommonCity(city.key)
                        dismiss()
                    }) {
                        HStack(spacing: 12) {
                            CityLogoImage(imageName: city.logoImageName)
                            Text(store.effectiveLanguage == .english ? city.nameEn :
                                 (store.effectiveLanguage == .zhHant ? city.nameHant : city.nameHans))
                                .foregroundColor(.primary)
                            Spacer()
                            if store.profile?.commonCity == city.key {
                                Image(systemName: "checkmark").foregroundColor(.accentColor)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(store.t("profile.commonCity"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// PHPicker (PhotosUI, no photo-library permission needed) — same
/// downscale as the web's onAvatarFile: max 256px, JPEG 0.85, white
/// background, returned as a data URI.
struct AvatarPicker: UIViewControllerRepresentable {
    var onPick: (String) -> Void

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.filter = .images
        config.selectionLimit = 1
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let onPick: (String) -> Void
        init(onPick: @escaping (String) -> Void) { self.onPick = onPick }
        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            picker.dismiss(animated: true)
            guard let provider = results.first?.itemProvider,
                  provider.canLoadObject(ofClass: UIImage.self) else { return }
            provider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
                guard let image = object as? UIImage else { return }
                // Downscale to <=256px on a white background, JPEG 0.85.
                let maxSide: CGFloat = 256
                let scale = min(1.0, maxSide / max(image.size.width, image.size.height))
                let size = CGSize(width: max(1, image.size.width * scale), height: max(1, image.size.height * scale))
                let renderer = UIGraphicsImageRenderer(size: size)
                let resized = renderer.image { _ in
                    UIColor.white.setFill()
                    UIRectFill(CGRect(origin: .zero, size: size))
                    image.draw(in: CGRect(origin: .zero, size: size))
                }
                guard let data = resized.jpegData(compressionQuality: 0.85) else { return }
                DispatchQueue.main.async {
                    self?.onPick("data:image/jpeg;base64," + data.base64EncodedString())
                }
            }
        }
    }
}

// MARK: - About

struct AboutView: View {
    @EnvironmentObject var store: SettingsStore
    @Environment(\.colorScheme) private var scheme

    private var appIcon: UIImage? {
        // Loose bundle files (decoded by build.sh from app/icons.json).
        // Dark variant by theme; light artwork as fallback.
        if scheme == .dark, let dark = UIImage(named: "AppIcon60x60@3x~dark") { return dark }
        return UIImage(named: "AppIcon60x60@3x")
    }

    var body: some View {
        List {
            Section {
                VStack(spacing: 8) {
                    if let icon = appIcon {
                        Image(uiImage: icon).resizable().scaledToFit().frame(width: 72, height: 72)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    Text(store.t("app.name")).font(.headline)
                    Text(store.t("more.about.desc")).font(.subheadline).foregroundColor(.secondary)
                    Button(action: { store.showFullVersion.toggle() }) {
                        Text(store.t("more.version", vars: ["v": store.showFullVersion
                            ? "v\(store.shortVersion) (\(store.buildVersion))"
                            : store.shortVersion]))
                            .font(.subheadline).foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .listRowSeparator(.hidden)
                Text(store.t("more.about.disclaimer")).font(.footnote).foregroundColor(.secondary)
            }
            Section {
                Button(action: { store.openRepo() }) {
                    HStack { Text(store.t("more.repo")).foregroundColor(.primary); Spacer(); Image(systemName: "chevron.right").font(.footnote).foregroundColor(.secondary) }
                }
                Button(action: { store.openRepo() }) {
                    HStack { Text(store.t("more.about.github")).foregroundColor(.primary); Spacer(); Text("Andy-transport").foregroundColor(.secondary); Image(systemName: "chevron.right").font(.footnote).foregroundColor(.secondary) }
                }
                Button(action: { store.openDouyin(userID: "351453703") }) {
                    HStack { Text(store.t("more.about.compile")).foregroundColor(.primary); Spacer(); Text("351453703").foregroundColor(.secondary); Image(systemName: "chevron.right").font(.footnote).foregroundColor(.secondary) }
                }
                Button(action: { store.openDouyin(userID: "xlcty199") }) {
                    HStack { Text(store.t("more.about.test")).foregroundColor(.primary); Spacer(); Text("xlcty199").foregroundColor(.secondary); Image(systemName: "chevron.right").font(.footnote).foregroundColor(.secondary) }
                }
                Button(action: { store.openDouyin(userID: "75387112248") }) {
                    HStack { Text(store.t("more.about.debug")).foregroundColor(.primary); Spacer(); Text("75387112248").foregroundColor(.secondary); Image(systemName: "chevron.right").font(.footnote).foregroundColor(.secondary) }
                }
            }
        }
        .navigationTitle(store.t("more.about"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
