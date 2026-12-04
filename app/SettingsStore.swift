import Foundation
import Combine
import UIKit
import CoreLocation
import UserNotifications

// MARK: - Native Settings state (Settings tab, SDK 27.2 Apple UI)
//
// Single source of truth (evidence, all in this copy):
//  * city / theme / language live in UserDefaults — AppDelegate.swift
//    ~896-904: "UserDefaults is now the single source of truth" (the
//    web's file:// localStorage did not survive on the user's device,
//    so the native side injects _metroInitCity/_metroInitTheme/
//    _metroInitDark at document start and the web prefers them).
//  * Theme: applyAppearanceTheme (AppDelegate ~1749) writes
//    metro-theme + metro-dark to UserDefaults FIRST, then calls the
//    web's setTheme(). The web's themeState post only re-persists.
//  * City: pickCity (AppDelegate ~2117) writes metro-city to
//    UserDefaults FIRST, then calls the web's switchCity().
//  * Language is the one asymmetric case, by design (AppDelegate
//    ~1742 comment): applyLanguageChoice does NOT persist natively —
//    it calls the web's setLang(), the web posts langChanged, and
//    native setLang() (~795) persists metro-lang / metro-lang-explicit.
//    This store preserves that exact flow: setLanguage() only calls
//    the web, and refreshFromNative() picks up the persisted result.
//  * nearbySmart lives ONLY in the web (Vue + localStorage
//    'metro-nearby-smart', default on, template.html ~3238/~5435).
//    There is no UserDefaults key for it. The native Siri page reads
//    it through the web and writes it through window.__setNearbySmart,
//    which is the web's own setter (template.html ~7105).
//  * Beijing map type lives ONLY in the web (localStorage
//    'metro-bj-maptype', default 'track', template.html ~3250).
//    The native City page mirrors it in UserDefaults under the same
//    key name AND writes the web's localStorage + pickBjMapType()
//    through JS, so the two can never drift apart.
//  * Profile lives ONLY in the web (localStorage 'metro-profile',
//    {name, avatar, id, since}, template.html ~3260s). The native
//    Profile page owns it in UserDefaults under the same key name
//    (it survives, unlike file:// localStorage) and mirrors every
//    save/logout back into the web's localStorage. On first use it
//    migrates any profile already saved by the web.

/// The currently armed last-train alert, as stored by
/// SubwayNotify (AppIntents.swift) under UserDefaults key
/// "metro-lastTrainAlert" when the user sets one via Siri.
/// `line` is the line's display name; `date` is the last
/// train's departure time.
struct LastTrainAlertState {
    let station: String
    let line: String
    let dir: String
    let time: String
    let date: Date
}

enum SettingsLanguage: String, CaseIterable {
    case system
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case english = "en"

    /// Index into the web I18N triples (0 = zh-Hans, 1 = zh-Hant, 2 = en).
    var i18nIndex: Int {
        switch self {
        case .zhHans, .system: return 0 // resolved by effectiveLanguage
        case .zhHant: return 1
        case .english: return 2
        }
    }

    static func systemLanguage() -> SettingsLanguage {
        switch MapViewController.systemLang() {
        case "zh-Hant": return .zhHant
        case "en": return .english
        default: return .zhHans
        }
    }
}

/// The narrow bridge the native Settings pages use to reach the
/// MapViewController (city/theme/language application, Siri, location,
/// cache, external URLs, JS evaluation). Implemented by
/// MapViewController in SettingsHosting.swift so the store never
/// retains the controller and never touches the web view directly.
protocol SettingsBridge: AnyObject {
    var settingsCurrentCity: String { get }
    func settingsPickCity(_ key: String)
    /// Called after a city switch: the web lands on the transfer tab
    /// (web onCityRowTap), so the native Settings page closes too.
    func settingsCitySwitched()
    var settingsThemePref: String { get }
    func settingsApplyTheme(_ key: String)
    /// Timed theme (26H06): persist metro-theme=schedule + the two
    /// times natively, then hand them to the web (setThemeSchedule).
    func settingsApplySchedule(lightAt: String, darkAt: String)
    /// Liquid Glass slider (percent 0-100) -> web setGlass(), which
    /// posts glassSettings back so native persists metro-glass-*.
    func settingsApplyGlass(scope: String, percent: Int)
    /// Present the existing native AppearanceView (theme + schedule +
    /// Liquid Glass module) — reused, never rewritten.
    func settingsPresentAppearance()
    /// Last-train notification permission (notifAuth flow).
    func settingsRequestNotif()
    var settingsLangPref: String { get }
    func settingsApplyLanguage(_ key: String)
    func settingsEvaluateJS(_ js: String, completion: ((Any?) -> Void)?)
    func settingsPresentShortcut(_ id: String)
    func settingsRequestLocationPermission()
    func settingsClearCache()
    func settingsOpenExternal(_ url: URL, fallback: URL?)
}

struct UserProfile: Codable, Equatable {
    var name: String
    var avatar: String // JPEG data URI (<=256px, q0.85 on white), "" = none
    var id: String     // "CT" + 10 digits, minted at first save
    var since: String  // yyyy-MM-dd of first save
    var commonCity: String? // 常用城市 (26E122), nil = unset

    var initial: String { name.isEmpty ? "" : String(name.prefix(1)) }
}

final class SettingsStore: ObservableObject {
    weak var bridge: SettingsBridge?

    // Published state — the single values the whole native Settings UI reads.
    @Published var city: String = "bj"
    @Published var langPref: String = "system"
    @Published var theme: String = "system"
    @Published var nearbySmart: Bool = true
    @Published var bjMapType: String = "track"
    @Published var profile: UserProfile?
    @Published var cacheCleared: Bool = false
    /// Last-train notification authorization (26H08: the 通用 row shows
    /// live status; refreshed on page appear + after every request).
    @Published var notifStatus: UNAuthorizationStatus = .notDetermined
    /// Currently armed last-train alert (set via Siri's 末班车通知
    /// or a last-train query), read from the UserDefaults state
    /// SubwayNotify stores in AppIntents.swift. Shown on the Siri
    /// page's 「开启末班车通知」 card with a 关闭 button.
    @Published var lastTrainAlert: LastTrainAlertState? = nil
    @Published var showFullVersion: Bool = false
    // 26H06 additions: timed theme + Liquid Glass sliders (percent).
    @Published var themeLightAt: String = "07:00"
    @Published var themeDarkAt: String = "19:00"
    @Published var glassTab: Int = 0
    @Published var glassGeneral: Int = 0
    @Published var glassQuery: Int = 40
    // Download switches live in the web (localStorage), mirrored here.
    @Published var allowCellular: Bool = true
    @Published var allowWifi: Bool = true
    // Route-detail 查看结构图 (cube) button visibility (Settings >
    // General switch, default on). Native owns the value in
    // UserDefaults ('metro-route-struct-btn'); the web route detail
    // mirrors it in localStorage under the same key name.
    @Published var showRouteStructButton: Bool = true
    // Per-city map download state (web mapState: '' / loading / ready / error).
    @Published var mapState: [String: String] = [:]
    @Published var mapDownloadingAll: Bool = false
    // Per-city line-map sizes in bytes (bundled map-sizes.json,
    // generated at build time by web/gen_map_sizes.py from the
    // actual map files). Shown next to the Download buttons.
    let mapSizes: [String: Int] = {
        guard let url = Bundle.main.url(forResource: "map-sizes", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let dict = try? JSONDecoder().decode([String: Int].self, from: data) else { return [:] }
        return dict
    }()

    /// Effective language for strings (Follow System resolves to the iOS language).
    var effectiveLanguage: SettingsLanguage {
        if langPref == "system" { return SettingsLanguage.systemLanguage() }
        return SettingsLanguage(rawValue: langPref) ?? .zhHans
    }

    /// Name of the iOS system language, for the 跟随系统 row
    /// (mirrors the web's langDisplayName for the system language).
    func systemLangDisplayName() -> String {
        switch SettingsLanguage.systemLanguage() {
        case .zhHant: return t("more.lang.hant")
        case .english: return t("more.lang.en")
        default: return t("more.lang.hans")
        }
    }

    /// Current language's display name for the 通用 row value:
    /// the explicit choice's name, or the system language's
    /// name while following the system.
    func langDisplayName() -> String {
        switch langPref {
        case "zh-Hans": return t("more.lang.hans")
        case "zh-Hant": return t("more.lang.hant")
        case "en": return t("more.lang.en")
        default: return systemLangDisplayName()
        }
    }

    var shortVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? SettingsData.fallbackShortVersion
    }
    var buildVersion: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? SettingsData.fallbackBuild
    }

    func t(_ key: String, vars: [String: String] = [:]) -> String {
        SettingsStrings.t(key, lang: effectiveLanguage, vars: vars)
    }

    init() {
        reloadFromDefaults()
    }

    // MARK: - Load / refresh

    /// Read the UserDefaults-owned values (city/theme/language). Called
    /// at init and after the native side persists a language change.
    func reloadFromDefaults() {
        let d = UserDefaults.standard
        if let c = d.string(forKey: "metro-city"), SettingsData.cities.contains(where: { $0.key == c }) {
            city = c
        }
        if let th = d.string(forKey: "metro-theme"), ["system", "light", "dark", "schedule"].contains(th) {
            theme = th
        }
        // Timed theme (26H06): metro-theme-light-at / -dark-at.
        if let v = d.string(forKey: "metro-theme-light-at"), !v.isEmpty { themeLightAt = v }
        if let v = d.string(forKey: "metro-theme-dark-at"), !v.isEmpty { themeDarkAt = v }
        // Liquid Glass sliders: native persists 0-1 doubles
        // (metro-glass-tab/-general/-query); the UI works in percent.
        if let v = d.object(forKey: "metro-glass-tab") as? Double { glassTab = Int((v * 100).rounded()) }
        if let v = d.object(forKey: "metro-glass-general") as? Double { glassGeneral = Int((v * 100).rounded()) }
        if let v = d.object(forKey: "metro-glass-query") as? Double { glassQuery = Int((v * 100).rounded()) }
        // Language: only an explicit choice is stored (metro-lang-explicit).
        if d.bool(forKey: "metro-lang-explicit"), let l = d.string(forKey: "metro-lang") {
            langPref = l
        } else {
            langPref = "system"
        }
        if let m = d.string(forKey: "metro-bj-maptype"), ["track", "line"].contains(m) {
            bjMapType = m
        }
        // Route-detail struct button switch: absent key = on.
        if let v = d.object(forKey: "metro-route-struct-btn") as? Bool {
            showRouteStructButton = v
        }
        if let data = d.data(forKey: "metro-profile"),
           let p = try? JSONDecoder().decode(UserProfile.self, from: data) {
            profile = p
        }
    }

    /// Pull the web-only values (nearbySmart, bjMapType, profile
    /// migration) from the running web page. No-ops gracefully when the
    /// web is not ready yet — the UserDefaults values above stand.
    func refreshFromWeb() {
        bridge?.settingsEvaluateJS("window.metroApp ? window.metroApp.nearbySmart : null") { [weak self] result in
            if let v = result as? Bool { DispatchQueue.main.async { self?.nearbySmart = v } }
        }
        bridge?.settingsEvaluateJS("window.metroApp ? window.metroApp.bjMapType : null") { [weak self] result in
            if let v = result as? String, ["track", "line"].contains(v) {
                DispatchQueue.main.async {
                    self?.bjMapType = v
                    UserDefaults.standard.set(v, forKey: "metro-bj-maptype")
                }
            }
        }
        // One-time profile migration: if native has no profile yet, adopt
        // whatever the web already saved (then native owns it from here on).
        if profile == nil {
            bridge?.settingsEvaluateJS("try{window.localStorage.getItem('metro-profile')}catch(e){null}") { [weak self] result in
                guard let s = result as? String, let data = s.data(using: .utf8),
                      let p = try? JSONDecoder().decode(UserProfile.self, from: data) else { return }
                DispatchQueue.main.async {
                    self?.profile = p
                    self?.saveProfileToDefaults(p)
                }
            }
        } else {
            // The web's Home City picker writes commonCity into the web
            // profile; adopt it so the native page shows the same value.
            bridge?.settingsEvaluateJS("try{window.localStorage.getItem('metro-profile')}catch(e){null}") { [weak self] result in
                guard let s = result as? String, let data = s.data(using: .utf8),
                      let p = try? JSONDecoder().decode(UserProfile.self, from: data),
                      let cc = p.commonCity, !cc.isEmpty else { return }
                DispatchQueue.main.async {
                    guard var cur = self?.profile, cur.commonCity != cc else { return }
                    cur.commonCity = cc
                    self?.profile = cur
                    self?.saveProfileToDefaults(cur)
                }
            }
        }
        // Download switches (web-owned localStorage flags).
        bridge?.settingsEvaluateJS("window.metroApp ? window.metroApp.allowCellular : null") { [weak self] result in
            if let v = result as? Bool { DispatchQueue.main.async { self?.allowCellular = v } }
        }
        bridge?.settingsEvaluateJS("window.metroApp ? window.metroApp.allowWifi : null") { [weak self] result in
            if let v = result as? Bool { DispatchQueue.main.async { self?.allowWifi = v } }
        }
        // Route-detail struct button switch: native owns it, but
        // adopt the web's value if it ever diverges (same
        // read-back as bjMapType above).
        bridge?.settingsEvaluateJS("window.metroApp ? window.metroApp.showRouteStructBtn : null") { [weak self] result in
            if let v = result as? Bool {
                DispatchQueue.main.async {
                    self?.showRouteStructButton = v
                    UserDefaults.standard.set(v, forKey: "metro-route-struct-btn")
                }
            }
        }
        fetchMapState()
        refreshNotifStatus()
    }

    /// Called after native setLang() persists a language change
    /// (web langChanged post). AppDelegate.applyLanguage() also calls
    /// reloadFromDefaults() on the store, so SwiftUI re-renders in the
    /// new language; this is just the store-side half of that.
    func refreshFromNative() {
        reloadFromDefaults()
    }

    // MARK: - Actions (each preserves the existing sync flow)

    func setCity(_ key: String) {
        guard SettingsData.cities.contains(where: { $0.key == key }) else { return }
        city = key
        bridge?.settingsPickCity(key) // writes metro-city, then web switchCity()
        bridge?.settingsCitySwitched() // web lands on the transfer tab -> close Settings
    }

    func setTheme(_ key: String) {
        guard ["system", "light", "dark", "schedule"].contains(key) else { return }
        theme = key
        if key == "schedule" {
            bridge?.settingsApplySchedule(lightAt: themeLightAt, darkAt: themeDarkAt)
        } else {
            bridge?.settingsApplyTheme(key) // writes metro-theme/metro-dark, then web setTheme()
        }
    }

    /// Timed theme times (26H06): persisted natively by
    /// applyAppearanceSchedule, which also hands them to the web.
    func setThemeSchedule(lightAt: String, darkAt: String) {
        themeLightAt = lightAt
        themeDarkAt = darkAt
        theme = "schedule"
        bridge?.settingsApplySchedule(lightAt: lightAt, darkAt: darkAt)
    }

    /// Liquid Glass slider (percent 0-100). Goes through the web's
    /// setGlass(), which applies the CSS variables and posts
    /// glassSettings so native persists metro-glass-* (0-1).
    func setGlass(scope: String, percent: Int) {
        let v = max(0, min(100, percent))
        switch scope {
        case "tab": glassTab = v
        case "general": glassGeneral = v
        case "query": glassQuery = v
        default: return
        }
        bridge?.settingsApplyGlass(scope: scope, percent: v)
    }

    func setGlassMaster(percent: Int) {
        let v = max(0, min(100, percent))
        glassTab = v; glassGeneral = v; glassQuery = v
        bridge?.settingsApplyGlass(scope: "master", percent: v)
    }

    var glassMaster: Int { Int(((Double(glassTab) + Double(glassGeneral) + Double(glassQuery)) / 3).rounded()) }

    // Download switches: the web owns them; write through its own
    // setters (window.__setAllowCellular/__setAllowWifi, the same
    // callbacks the native UISwitch overlays use).
    func setAllowCellular(_ on: Bool) {
        guard on != allowCellular else { return }
        allowCellular = on
        bridge?.settingsEvaluateJS("window.__setAllowCellular && window.__setAllowCellular(\(on))", completion: nil)
    }

    func setAllowWifi(_ on: Bool) {
        guard on != allowWifi else { return }
        allowWifi = on
        bridge?.settingsEvaluateJS("window.__setAllowWifi && window.__setAllowWifi(\(on))", completion: nil)
    }

    // MARK: - City map downloads (web mapState mechanism)

    func fetchMapState() {
        bridge?.settingsEvaluateJS("JSON.stringify(window.metroApp ? window.metroApp.mapState : {})") { [weak self] result in
            guard let s = result as? String, let data = s.data(using: .utf8),
                  let dict = try? JSONDecoder().decode([String: String].self, from: data) else { return }
            DispatchQueue.main.async { self?.mapState = dict }
        }
        bridge?.settingsEvaluateJS("window.metroApp ? window.metroApp.mapDownloadingAll : null") { [weak self] result in
            if let v = result as? Bool { DispatchQueue.main.async { self?.mapDownloadingAll = v } }
        }
    }

    func downloadedMapCount() -> Int { mapState.values.filter { $0 == "ready" }.count }

    /// "1.4 MB" / "36.7 KB" (one decimal, units identical in all
    /// three languages). Empty when the size is unknown.
    static func fmtMapSize(_ bytes: Int) -> String {
        if bytes <= 0 { return "" }
        if bytes >= 1_048_576 { return String(format: "%.1f MB", Double(bytes) / 1_048_576) }
        return String(format: "%.1f KB", Double(bytes) / 1024)
    }

    func mapSizeText(for key: String) -> String {
        Self.fmtMapSize(mapSizes[key] ?? 0)
    }

    /// Sum of the not-yet-downloaded maps — what 下载全部 would
    /// actually fetch (downloadAllMaps skips ready cities).
    func remainingMapSizeText() -> String {
        let total = mapSizes.reduce(0) { $0 + (mapState[$1.key] == "ready" ? 0 : $1.value) }
        return Self.fmtMapSize(total)
    }

    func downloadCityMap(_ key: String) {
        mapState[key] = "loading"
        bridge?.settingsEvaluateJS("window.metroApp && window.metroApp.downloadCityMap('\(key)')", completion: nil)
    }

    func deleteCityMap(_ key: String) {
        bridge?.settingsEvaluateJS("window.metroApp && window.metroApp.deleteCityMap('\(key)')", completion: nil)
        mapState[key] = ""
    }

    func downloadAllMaps() {
        mapDownloadingAll = true
        bridge?.settingsEvaluateJS("window.metroApp && window.metroApp.downloadAllMaps()", completion: nil)
    }

    // MARK: - Home City (常用城市, 26E122)

    func setCommonCity(_ key: String) {
        guard var p = profile, SettingsData.cities.contains(where: { $0.key == key }) else { return }
        p.commonCity = key
        profile = p
        saveProfileToDefaults(p)
        mirrorProfileToWeb(p)
    }

    /// Location recommendation: the web runs the fix and posts
    /// recommendCity, which native confirms with an alert; the web
    /// then writes commonCity (adopted back on the next refresh).
    func recommendCommonCityByLoc() {
        bridge?.settingsEvaluateJS("window.metroApp && window.metroApp.recommendCommonCityByLoc()", completion: nil)
    }

    private func mirrorProfileToWeb(_ p: UserProfile) {
        if let data = try? JSONEncoder().encode(p), let json = String(data: data, encoding: .utf8) {
            let escaped = json.replacingOccurrences(of: "'", with: "\\'")
            bridge?.settingsEvaluateJS("try{window.localStorage.setItem('metro-profile','\(escaped)')}catch(e){}", completion: nil)
        }
    }

    func setLanguage(_ key: String) {
        guard ["system", "zh-Hans", "zh-Hant", "en"].contains(key) else { return }
        langPref = key
        bridge?.settingsApplyLanguage(key) // web setLang() -> langChanged -> native persists
    }

    func setNearbySmart(_ on: Bool) {
        nearbySmart = on
        // The web owns this value; __setNearbySmart calls its setNearbySmart(),
        // which writes localStorage 'metro-nearby-smart'.
        bridge?.settingsEvaluateJS("window.__setNearbySmart && window.__setNearbySmart(\(on))", completion: nil)
    }

    func setBjMapType(_ type: String) {
        let t = (type == "line") ? "line" : "track"
        bjMapType = t
        UserDefaults.standard.set(t, forKey: "metro-bj-maptype")
        // Write the web's localStorage too, then run its picker so an
        // already-Beijing map re-applies at once (web pickBjMapType).
        bridge?.settingsEvaluateJS(
            "try{window.localStorage.setItem('metro-bj-maptype','\(t)')}catch(e){};" +
            "window.metroApp && window.metroApp.pickBjMapType && window.metroApp.pickBjMapType('\(t)')",
            completion: nil)
    }

    func setShowRouteStructButton(_ on: Bool) {
        showRouteStructButton = on
        UserDefaults.standard.set(on, forKey: "metro-route-struct-btn")
        // Write the web's localStorage too, then run its setter so
        // an open web route detail hides/shows its struct-button
        // slot at once (web setRouteStructBtn).
        bridge?.settingsEvaluateJS(
            "try{window.localStorage.setItem('metro-route-struct-btn','\(on ? "1" : "0")')}catch(e){};" +
            "window.__setRouteStructBtn && window.__setRouteStructBtn(\(on))",
            completion: nil)
    }

    // MARK: - Profile (local only, no server)

    func saveProfile(name: String, avatarDataURI: String) {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = cleanName.isEmpty ? t("profile.defaultName") : cleanName
        let id = profile?.id ?? genAppUid()
        let since = profile?.since ?? fmtDate(Date())
        let p = UserProfile(name: finalName, avatar: avatarDataURI, id: id, since: since,
                            commonCity: profile?.commonCity)
        profile = p
        saveProfileToDefaults(p)
        mirrorProfileToWeb(p)
    }

    func logoutProfile() {
        profile = nil
        UserDefaults.standard.removeObject(forKey: "metro-profile")
        bridge?.settingsEvaluateJS("try{window.localStorage.removeItem('metro-profile')}catch(e){}", completion: nil)
    }

    private func saveProfileToDefaults(_ p: UserProfile) {
        if let data = try? JSONEncoder().encode(p) {
            UserDefaults.standard.set(data, forKey: "metro-profile")
        }
    }

    private func genAppUid() -> String {
        // Same scheme as the web (template.html genAppUid): "CT" + 10 digits.
        var s = "CT"
        for _ in 0..<10 { s += String(Int.random(in: 0...9)) }
        return s
    }

    private func fmtDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    // MARK: - Location / Siri / cache / links

    var locationStatus: CLAuthorizationStatus { CLLocationManager.authorizationStatus() }

    func locationStatusText() -> String {
        switch locationStatus {
        case .authorizedWhenInUse, .authorizedAlways: return t("more.loc.granted")
        case .denied: return t("more.loc.denied")
        case .restricted: return t("more.loc.restricted")
        default: return t("more.loc.unknown")
        }
    }

    func requestLocation() {
        bridge?.settingsRequestLocationPermission()
    }

    func addShortcut(_ id: String) {
        bridge?.settingsPresentShortcut(id)
    }

    func presentAppearance() {
        bridge?.settingsPresentAppearance()
    }

    /// Refresh the published notification authorization status from
    /// UNUserNotificationCenter (page appear + after a request).
    func refreshNotifStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async { self?.notifStatus = settings.authorizationStatus }
        }
    }

    func notifStatusText() -> String {
        switch notifStatus {
        case .authorized, .provisional, .ephemeral: return t("more.loc.granted")
        case .denied: return t("more.loc.denied")
        default: return t("more.loc.unknown")
        }
    }

    /// Reload the armed last-train alert from the UserDefaults
    /// state SubwayNotify (AppIntents.swift) writes when an
    /// alert is set via Siri: key "metro-lastTrainAlert", fields
    /// station / line / dir / time / date. An alert whose
    /// departure has already passed counts as no alert (and the
    /// stale state is cleared).
    func refreshLastTrainAlert() {
        let key = "metro-lastTrainAlert"
        guard let d = UserDefaults.standard.dictionary(forKey: key),
              let station = d["station"] as? String,
              let line = d["line"] as? String,
              let dir = d["dir"] as? String,
              let time = d["time"] as? String,
              let ts = d["date"] as? Double else {
            lastTrainAlert = nil
            return
        }
        let date = Date(timeIntervalSince1970: ts)
        guard date > Date() else {
            UserDefaults.standard.removeObject(forKey: key)
            lastTrainAlert = nil
            return
        }
        lastTrainAlert = LastTrainAlertState(station: station, line: line,
                                             dir: dir, time: time, date: date)
    }

    /// 关闭 button on the Siri page's alert card: remove the
    /// pending last-train notifications (identifiers match the
    /// ones SubwayNotify schedules) and clear the stored state.
    func cancelLastTrainAlert() {
        if let a = lastTrainAlert {
            UNUserNotificationCenter.current()
                .removePendingNotificationRequests(withIdentifiers: [
                    "lasttrain-warn-\(a.station)-\(a.time)",
                    "lasttrain-now-\(a.station)",
                ])
        }
        UserDefaults.standard.removeObject(forKey: "metro-lastTrainAlert")
        lastTrainAlert = nil
    }

    /// 「开启末班车通知」permission step (26H08): always gives feedback.
    /// notDetermined -> system prompt, then refresh the row status;
    /// already decided (allowed or denied) -> jump to system Settings
    /// where the user can change it. Previously this only prompted
    /// when undecided and silently did nothing once decided.
    /// Completion reports whether notifications may be scheduled now.
    func requestNotif(completion: ((Bool) -> Void)? = nil) {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async { self?.notifStatus = settings.authorizationStatus }
            switch settings.authorizationStatus {
            case .notDetermined:
                center.requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] granted, _ in
                    self?.refreshNotifStatus()
                    DispatchQueue.main.async { completion?(granted) }
                }
            case .authorized, .provisional, .ephemeral:
                DispatchQueue.main.async { completion?(true) }
            default:
                DispatchQueue.main.async {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                    completion?(false)
                }
            }
        }
    }

    /// 「开启末班车通知」row tap (26H08): permission first (prompt
    /// when undecided, system Settings when denied — requestNotif),
    /// then present the 末班车提醒 shortcut's add/run entry
    /// (addShortcut flow; the shortcut asks 线路 then 车站 and arms
    /// the alerts via SubwayNotify).
    func openLastTrainAlertShortcut() {
        requestNotif { [weak self] granted in
            if granted { self?.addShortcut("lastTrainAlert") }
        }
    }

    /// Permission ask for the in-app last-train picker
    /// (2026-12-02, user: 不要跳转快捷指令）: prompt when
    /// undecided, report the outcome, never jump to system
    /// Settings — on denial the switch snaps back off and the
    /// row shows siri.notif.denied. Unlike requestNotif above
    /// (which opens system Settings when already denied).
    func requestNotifPermission(completion: @escaping (Bool) -> Void) {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async { self?.notifStatus = settings.authorizationStatus }
            switch settings.authorizationStatus {
            case .notDetermined:
                center.requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] granted, _ in
                    self?.refreshNotifStatus()
                    DispatchQueue.main.async { completion(granted) }
                }
            case .authorized, .provisional, .ephemeral:
                DispatchQueue.main.async { completion(true) }
            default:
                DispatchQueue.main.async { completion(false) }
            }
        }
    }

    /// Arm a last-train alert picked in-app (Settings 通用
    /// switch, 2026-12-02): the exact line/direction the user
    /// chose, scheduled through the same SubwayNotify logic
    /// as the Siri path (immediate notice + 10-minute warning,
    /// replaces any previously armed alert), then reload the
    /// stored state so the row/switch follow. Completion
    /// reports whether an alert is actually armed now (a
    /// departure too close for the warning stores nothing).
    func armLastTrainAlert(station: String, line: String, dir: String, time: String, date: Date,
                           completion: @escaping (Bool) -> Void) {
        Task { [weak self] in
            await SubwayNotify.armLastTrainAlert(station: station, line: line, dir: dir, time: time, date: date)
            await MainActor.run {
                self?.refreshLastTrainAlert()
                completion(self?.lastTrainAlert != nil)
            }
        }
    }

    func clearCache() {
        bridge?.settingsClearCache()
        // Native briefing/trains caches live in UserDefaults too; clear them.
        UserDefaults.standard.removeObject(forKey: "metro-briefing")
        UserDefaults.standard.removeObject(forKey: "metro-trains")
        cacheCleared = true
    }

    func openRepo() {
        bridge?.settingsOpenExternal(URL(string: "https://github.com/Andy-transport/Subway-Tools")!, fallback: nil)
    }

    func openDouyin(userID: String) {
        // Same mechanism as the web (template.html openDouyin*): try the
        // Douyin app scheme, fall back to the web search page.
        let appURL = URL(string: "snssdk1128://user/profile/\(userID)")
        let webURL = URL(string: "https://www.douyin.com/search/\(userID)")
        if let appURL = appURL, UIApplication.shared.canOpenURL(appURL) {
            bridge?.settingsOpenExternal(appURL, fallback: webURL)
        } else if let webURL = webURL {
            bridge?.settingsOpenExternal(webURL, fallback: nil)
        }
    }

    // MARK: - Web station list (for the Structure page)

    struct WebStation: Decodable, Hashable { let n: String; let py: String; let ini: String }

    /// Station names for the current city, read from the running web page
    /// (same source the web's own structure search uses). Falls back to
    /// the structure-index station names when the web is not ready.
    func fetchWebStations(completion: @escaping ([WebStation]) -> Void) {
        bridge?.settingsEvaluateJS(
            "JSON.stringify((window.metroApp && window.metroApp.stations ? window.metroApp.stations : []).map(function(s){return {n:s.n,py:(s.py||''),ini:(s.ini||'')}}))") { result in
            guard let s = result as? String, let data = s.data(using: .utf8),
                  let list = try? JSONDecoder().decode([WebStation].self, from: data), !list.isEmpty else {
                completion([])
                return
            }
            completion(list)
        }
        if bridge == nil { completion([]) }
    }
}

// MARK: - Briefing / trains / structure seed stores
//
// Seeds are the verbatim JSON embedded in SettingsSeedData.swift (the
// JSON files themselves are not bundle resources — build.sh copies only
// web/offline/index.html). Online refresh uses the same URLs as the web
// (briefing via cdn.jsdelivr.net/gh/Andy-transport/Subway-Tools@main/web/briefing.json)
// and caches under the same key names the web uses in localStorage,
// but in UserDefaults (the native store).

struct BriefingItem: Decodable, Identifiable, Hashable {
    let id: String
    let city: String?
    let color: String
    let date: String
    let date_en: String?
    let source: String?
    let source_en: String?
    let title: String
    let title_en: String?
    let summary: String
    let summary_en: String?
    func text(_ zh: String, _ en: String?, lang: SettingsLanguage) -> String {
        lang == .english ? (en ?? zh) : zh
    }
}

struct BriefingSeed: Decodable { let items: [BriefingItem]; let updated: String? }

final class BriefingStore: ObservableObject {
    @Published var items: [BriefingItem] = []
    @Published var updated: String = ""
    private let refreshURL = URL(string: "https://cdn.jsdelivr.net/gh/Andy-transport/Subway-Tools@main/web/briefing.json")!

    init() {
        loadSeed()
        if let data = UserDefaults.standard.data(forKey: "metro-briefing"),
           let seed = try? JSONDecoder().decode(BriefingSeed.self, from: data), !seed.items.isEmpty {
            items = seed.items
            updated = seed.updated ?? updated
        }
    }

    func loadSeed() {
        guard let data = SettingsSeedData.briefingJSON.data(using: .utf8),
              let seed = try? JSONDecoder().decode(BriefingSeed.self, from: data) else { return }
        if items.isEmpty { items = seed.items }
        if updated.isEmpty { updated = seed.updated ?? "" }
    }

    func items(for cityKey: String) -> [BriefingItem] {
        items.filter { (($0.city ?? String(($0.id).prefix(2))).lowercased() == cityKey) }
    }

    /// Same refresh as the web (template.html refreshBriefing): fetch,
    /// replace, cache. Offline keeps the seed/cached copy.
    func refresh() {
        URLSession.shared.dataTask(with: refreshURL) { [weak self] data, response, _ in
            guard let data = data, (response as? HTTPURLResponse)?.statusCode == 200,
                  let seed = try? JSONDecoder().decode(BriefingSeed.self, from: data), !seed.items.isEmpty else { return }
            DispatchQueue.main.async {
                self?.items = seed.items
                self?.updated = seed.updated ?? ""
                UserDefaults.standard.set(data, forKey: "metro-briefing")
            }
        }.resume()
    }
}

struct TrainEntry: Decodable, Hashable {
    let model: String; let maker: String; let line: String; let spec: String?; let img: String?; let color: String?
}
struct TrainCity: Decodable, Hashable {
    let key: String; let name: String; let name_en: String?; let trains: [TrainEntry]
}
struct TrainsSeed: Decodable { let cities: [TrainCity]; let updated: String?; let source: String? }

final class TrainsStore: ObservableObject {
    @Published var cities: [TrainCity] = []
    @Published var updated: String = ""

    // Fully offline (user 2026-12-04): bundled seed only — no network
    // refresh, no cached override, so the page opens with no network.
    init() {
        loadSeed()
    }

    func loadSeed() {
        guard let data = SettingsSeedData.trainsJSON.data(using: .utf8),
              let seed = try? JSONDecoder().decode(TrainsSeed.self, from: data) else { return }
        if cities.isEmpty { cities = seed.cities }
        if updated.isEmpty { updated = seed.updated ?? "" }
    }

    /// Same matching as the web (template.html trainResults): strip
    /// 地铁/轨道交通/城市轨道交通 + whitespace, then city-name hit shows
    /// the whole city, city+line narrows by line, else model/maker/line hit.
    func results(for rawQuery: String) -> [(city: TrainCity, trains: [TrainEntry])] {
        var q = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return [] }
        q = q.replacingOccurrences(of: "城市轨道交通", with: "").replacingOccurrences(of: "轨道交通", with: "")
            .replacingOccurrences(of: "地铁", with: "").replacingOccurrences(of: " ", with: "")
        if q.isEmpty { return [] }
        var out: [(TrainCity, [TrainEntry])] = []
        for c in cities {
            let cn = c.name.lowercased(), en = (c.name_en ?? "").lowercased()
            let cityHit = (!cn.isEmpty && cn.contains(q)) || (!en.isEmpty && en.contains(q))
            var trains: [TrainEntry] = []
            if cityHit {
                trains = c.trains
            } else if (!cn.isEmpty && q.contains(cn)) || (!en.isEmpty && q.contains(en)) {
                var rest = q
                if !cn.isEmpty { rest = rest.replacingOccurrences(of: cn, with: "") }
                if !en.isEmpty { rest = rest.replacingOccurrences(of: en, with: "") }
                trains = c.trains.filter { lineMatches(rest, line: $0.line) }
            } else {
                trains = c.trains.filter {
                    (($0.model + " " + $0.maker + " " + $0.line).lowercased().contains(q))
                }
            }
            if !trains.isEmpty { out.append((c, trains)) }
        }
        return out
    }

    private func lineMatches(_ rest: String, line: String) -> Bool {
        // Verbatim web rule (template.html lineMatches): a purely numeric
        // remainder matches only a line whose LEADING number equals it
        // (so "1" does not also match 10/11/12/13/16/17/18/19); otherwise
        // either string containing the other matches.
        let r = rest.lowercased(), l = line.lowercased()
        guard !r.isEmpty, !l.isEmpty else { return false }
        if r.allSatisfy({ $0.isNumber }) {
            let leading = l.prefix(while: { $0.isNumber })
            return !leading.isEmpty && String(leading) == r
        }
        return l.contains(r) || r.contains(l)
    }

    /// Trains of one city (empty when the city has no bundled data).
    func trains(forCity key: String) -> [TrainEntry] {
        cities.first { $0.key == key }?.trains ?? []
    }
}

struct StructEntry: Decodable {
    let spatial: String?
    let plan: String?
    let sources: [String: String]?
    let urls: [String: String]?
}

final class StructureStore: ObservableObject {
    @Published var index: [String: StructEntry] = [:]
    @Published var imageCache: [String: UIImage] = [:]
    @Published var loadingKeys: Set<String> = []

    init() {
        guard let data = SettingsSeedData.structureIndexJSON.data(using: .utf8),
              let idx = try? JSONDecoder().decode([String: StructEntry].self, from: data) else { return }
        index = idx
    }

    func entry(city: String, station: String) -> StructEntry? { index["\(city):\(station)"] }

    func stationsWithDiagrams(city: String) -> [String] {
        index.keys.compactMap { k -> String? in
            guard k.hasPrefix(city + ":") else { return nil }
            return String(k.dropFirst(city.count + 1))
        }.sorted()
    }

    /// Fetch a structure image: the jsDelivr URL returns base64 text
    /// (same as the web's loadStructImg), decoded to a UIImage.
    func image(for file: String, url: String, completion: @escaping (UIImage?) -> Void) {
        if let img = imageCache[file] { completion(img); return }
        guard let u = URL(string: url) else { completion(nil); return }
        DispatchQueue.main.async { self.loadingKeys.insert(file) }
        URLSession.shared.dataTask(with: u) { [weak self] data, response, _ in
            DispatchQueue.main.async { self?.loadingKeys.remove(file) }
            guard let data = data, (response as? HTTPURLResponse)?.statusCode == 200,
                  let text = String(data: data, encoding: .utf8) else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            let b64 = text.replacingOccurrences(of: "\\s+", with: "", options: .regularExpression)
            guard let raw = Data(base64Encoded: b64), let img = UIImage(data: raw) else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            DispatchQueue.main.async {
                self?.imageCache[file] = img
                completion(img)
            }
        }.resume()
    }
}

// MARK: - Passenger flow (客流) seed store
//
// Seed = web/flow.json + web/flow-daily.json (SettingsSeedData).
// Daily figures refresh online from the same jsDelivr URL the web
// uses (template.html loadFlowDaily / manualRefreshFlowDaily), cached
// under the same key name in UserDefaults ('metro-flow-daily').

struct FlowLineAvg: Decodable, Hashable { let line: String; let dailyAvgWan: Double?; let period: String? }
struct FlowBusyStation: Decodable, Hashable { let station: String; let dailyWan: Double?; let period: String? }
struct FlowCity: Decodable, Hashable {
    let key: String
    let city: String?
    let dailyAvgWan: Double?
    let dailyAvgPeriod: String?
    let dailyAvgDerived: Bool?
    let annualYi: Double?
    let annualYear: Int?
    let peakDayWan: Double?
    let peakDayDate: String?
    let lines: [FlowLineAvg]?
    let busiestStations: [FlowBusyStation]?
}
struct FlowSeed: Decodable { let cities: [FlowCity] }
struct FlowDailyLine: Decodable, Hashable { let line: String; let dailyWan: Double? }
struct FlowDailyEntry: Decodable, Hashable { let date: String?; let dailyWan: Double?; let source: String?; let lines: [FlowDailyLine]? }
struct FlowDailySeed: Decodable { let updated: String?; let cities: [String: FlowDailyEntry] }

final class FlowStore: ObservableObject {
    @Published var cities: [FlowCity] = []
    @Published var daily: [String: FlowDailyEntry] = [:]
    @Published var refreshing: Bool = false
    private let dailyURL = URL(string: "https://cdn.jsdelivr.net/gh/Andy-transport/Subway-Tools@test/structure/web/flow-daily.json")!

    init() {
        if let data = SettingsSeedData.flowJSON.data(using: .utf8),
           let seed = try? JSONDecoder().decode(FlowSeed.self, from: data) {
            cities = seed.cities
        }
        if let data = SettingsSeedData.flowDailyJSON.data(using: .utf8),
           let seed = try? JSONDecoder().decode(FlowDailySeed.self, from: data) {
            daily = seed.cities
        }
        if let data = UserDefaults.standard.data(forKey: "metro-flow-daily"),
           let seed = try? JSONDecoder().decode(FlowDailySeed.self, from: data), !seed.cities.isEmpty {
            daily = seed.cities
        }
    }

    /// Ranked list (web flowList): sorted by daily average desc, rank = position.
    var ranked: [(city: FlowCity, rank: Int)] {
        let sorted = cities.sorted { ($0.dailyAvgWan ?? 0) > ($1.dailyAvgWan ?? 0) }
        return sorted.enumerated().map { (city: $0.element, rank: $0.offset + 1) }
    }

    func city(for key: String) -> (city: FlowCity, rank: Int)? {
        ranked.first(where: { $0.city.key == key })
    }

    func refreshDaily() {
        guard !refreshing else { return }
        refreshing = true
        var req = URLRequest(url: dailyURL)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        URLSession.shared.dataTask(with: req) { [weak self] data, response, _ in
            DispatchQueue.main.async { self?.refreshing = false }
            guard let data = data, (response as? HTTPURLResponse)?.statusCode == 200,
                  let seed = try? JSONDecoder().decode(FlowDailySeed.self, from: data), !seed.cities.isEmpty else { return }
            DispatchQueue.main.async {
                self?.daily = seed.cities
                UserDefaults.standard.set(data, forKey: "metro-flow-daily")
            }
        }.resume()
    }
}

// MARK: - Reserved structures (预留检索) seed store
//
// Seed = the reservedData() list from web/template.html (30 Beijing
// entries). Opened-line chips (names + colours) come from the web's
// own reservedOpenedChips() so colours match the web exactly.

struct ReservedEntry: Decodable, Hashable {
    let lines: String?
    let station: String
    let reserved: String?
    let location: String?
    let status: String?
}
struct ReservedChip: Decodable, Hashable { let name: String; let color: String; let text: String }

final class ReservedStore: ObservableObject {
    @Published var entries: [ReservedEntry] = []
    @Published var chips: [String: [ReservedChip]] = [:] // station -> chips

    /// Seed entries without an instance (native Timetable page's
    /// station reserved section reads the same list).
    static let seedEntries: [ReservedEntry] = {
        guard let data = SettingsSeedData.reservedJSON.data(using: .utf8),
              let list = try? JSONDecoder().decode([ReservedEntry].self, from: data) else { return [] }
        return list
    }()

    init() {
        if let data = SettingsSeedData.reservedJSON.data(using: .utf8),
           let list = try? JSONDecoder().decode([ReservedEntry].self, from: data) {
            entries = list
        }
    }

    /// Sort key for a reserved group header: the first line's
    /// number ("13号线/昌平线" → 13, "4/16号线" → 4); named lines
    /// with no leading number （昌平线） sort last.
    static func lineSortKey(_ lines: String) -> Int {
        var digits = ""
        for ch in lines {
            if ch.isNumber { digits.append(ch) } else { break }
        }
        return Int(digits) ?? Int.max
    }

    /// Grouped + filtered like the web's reservedGroups.
    func groups(query: String) -> [(lines: String, items: [ReservedEntry])] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = entries.filter { e in
            q.isEmpty || e.station.contains(q) || (e.reserved ?? "").contains(q)
                || (e.lines ?? "").contains(q) || (e.status ?? "").contains(q) || (e.location ?? "").contains(q)
        }
        var order: [String] = []
        var byKey: [String: [ReservedEntry]] = [:]
        for e in filtered {
            let k = e.lines ?? ""
            if byKey[k] == nil { order.append(k); byKey[k] = [] }
            byKey[k]?.append(e)
        }
        // 2026-12-04 (user): groups ordered by line number 1→18,
        // named lines （昌平线） last; multi-line entries sort by
        // their first line. Ties keep data order.
        let sorted = order.enumerated()
            .sorted { (Self.lineSortKey($0.element), $0.offset) < (Self.lineSortKey($1.element), $1.offset) }
            .map { $0.element }
        return sorted.map { (lines: $0, items: byKey[$0] ?? []) }
    }

    /// Ask the web for the opened-line chips (colours from its routes table).
    func fetchChips(bridge: SettingsBridge?) {
        bridge?.settingsEvaluateJS(
            "JSON.stringify((window.metroApp ? window.metroApp.reservedData() : []).map(function(e){return {station:e.station,chips:window.metroApp.reservedOpenedChips(e).map(function(c){return {name:c.name,color:c.color,text:c.text}})}}))") { [weak self] result in
            struct Row: Decodable { let station: String; let chips: [ReservedChip] }
            guard let s = result as? String, let data = s.data(using: .utf8),
                  let rows = try? JSONDecoder().decode([Row].self, from: data) else { return }
            DispatchQueue.main.async {
                for r in rows { self?.chips[r.station] = r.chips }
            }
        }
    }
}
