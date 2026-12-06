import UIKit
import SwiftUI

// MARK: - Map station card, SwiftUI edition (26H08)
//
// The station tap card on the line-map page, rebuilt as a SwiftUI
// view (SDK 27.2 Apple UI) in place of the 26E124 UIKit card. The
// bridge is unchanged: the web posts the card state through
// `mapCardFrame` (name + line badges + the two button labels, all
// already localized by the web's i18n), and taps come back through
// `window.__mapCardTap('from'|'to'|'pin', key)` — the exact web
// methods the old card ran. State (mapCard / pinKey) still lives in
// the web; this side only renders and forwards taps.
//
// Layout mirrors the UIKit card it replaces: 20pt corner radius,
// 16pt side / 14pt vertical insets, 8pt row spacing, badges at the
// 26F129 footprint (38pt number, 14pt zh, 9pt en, official line
// colour, pinned = white 3.5pt ring, no border otherwise
// (user 2026-12-02 「都不要」; the pinned ring stays as the
// only state mark).
//
// 26H08 (user 2026-11-29 "把这个改原生"): the two action buttons
// are real system buttons now — Liquid Glass style (.glass) on
// iOS 26+, .bordered below — tinted system blue (from) / the same
// red as before (to), at the native large control size, replacing
// the hand-drawn 12%-grey plates. The station name uses the native
// title3 text style so it follows Dynamic Type like system UI.
//
// The card's glass backplate stays UIKit (native untinted
// UIGlassEffect .regular on iOS 26+ since 26A17,
// solidCardColor() below); the SwiftUI content rides
// transparent above it. The container is
// pinned 16pt from both edges and 84pt above the safe-area bottom
// — above the native tab bar, never under it
// (native_fullscreen_gating_pages skill).
//
// 26A17 (user 2026-12-05 「线路图和配线图也加上出入口和
// 服务设施」): the card gains the real-map card's two
// collapsible sections (RealMapInfoSection, collapsed by
// default), fed natively from station-info/<city>.json via
// TransferDataLoader — Beijing + Shenyang bundled, other
// cities show 暂无数据. This one card serves both the
// 线路图 and 配线图 modes of the line-map page, so both
// get the sections.
//
// 26A18 (user 2026-12-05 「右上角的关闭按钮呢？」): title row
// gains the real-map card's top-right ✕ (native glass circle),
// closing through the bridge's existing 'close' action.
//
// 26A22 (user 2026-12-06 前门截图：服务设施展开后卡片顶出
// 屏幕、站名挤到状态栏；同日「卡片背景太透、文字看不清」):
// badges + sections moved into CardScrollArea (capped +
// scrollable, title/buttons fixed), and the UIKit glass
// container got its 0.85 readability plate back
// (AppDelegate setupMapCard) plus a top ceiling constraint
// so the card can never reach the status bar.

struct MapStationCardLine: Identifiable {
    let key: String
    let colorHex: String
    let textHex: String
    let left: String
    let top: String
    let bottom: String
    let pinned: Bool
    var id: String { key }
}

final class MapStationCardModel: ObservableObject {
    @Published var name: String = ""
    @Published var lines: [MapStationCardLine] = []
    @Published var fromLabel: String = ""
    @Published var toLabel: String = ""
    // 26A17 (user 2026-12-05 「线路图和配线图也加上出入口和
    // 服务设施」): the two collapsible sections the real-map
    // card already has, fed from the same station-info data.
    // Titles/no-data copy arrive localized from AppDelegate's
    // L() table, like fromLabel/toLabel arrive from the web.
    @Published var exits: [String] = []
    @Published var facilities: [String] = []
    @Published var exitsTitle: String = ""
    @Published var facilitiesTitle: String = ""
    @Published var noDataText: String = ""

    var onFrom: (() -> Void)?
    var onTo: (() -> Void)?
    var onPin: ((String) -> Void)?
    // 26A18 (user 2026-12-05 「右上角的关闭按钮呢？」): the
    // top-right ✕ the card lost when the exits/facilities
    // sections landed (26A17) — closes through the same
    // __mapCardTap bridge ('close', already handled web-side).
    var onClose: (() -> Void)?

    // station-info/<city>.json, shaped
    // { "<station>": { "exits": [...], "facilities": [...] } } —
    // same source as RealMapStore.stationInfo (Beijing +
    // Shenyang bundled; cities without the file stay empty and
    // the sections show 暂无数据 — nothing invented). Cached
    // per city so a city switch reloads instead of serving the
    // previous city's data.
    private var infoCity: String?
    private var infoByStation: [String: TransferJSON] = [:]

    private func stationInfo(city: String, name: String) -> TransferJSON? {
        if infoCity != city {
            infoCity = city
            infoByStation = [:]
            if let url = TransferDataLoader.urlForPath("station-info/\(city).json"),
               let data = try? Data(contentsOf: url),
               let root = TransferJSON.parse(data), let pairs = root.obj {
                for (k, v) in pairs { infoByStation[k] = v }
            }
        }
        return infoByStation[name]
    }

    func update(name: String, city: String, rawLines: [[String: Any]],
                fromLabel: String, toLabel: String,
                exitsTitle: String, facilitiesTitle: String, noDataText: String) {
        self.name = name
        self.fromLabel = fromLabel
        self.toLabel = toLabel
        self.exitsTitle = exitsTitle
        self.facilitiesTitle = facilitiesTitle
        self.noDataText = noDataText
        let info = stationInfo(city: city, name: name)
        exits = (info?["exits"]?.arr ?? []).compactMap { $0.str }
        facilities = (info?["facilities"]?.arr ?? []).compactMap { $0.str }
        lines = rawLines.map { line in
            MapStationCardLine(
                key: line["key"] as? String ?? "",
                colorHex: line["color"] as? String ?? "",
                textHex: line["text"] as? String ?? "",
                left: line["left"] as? String ?? "",
                top: line["top"] as? String ?? "",
                bottom: line["bottom"] as? String ?? "",
                pinned: (line["pinned"] as? Bool) == true
            )
        }
    }
}

// Same hex parsing as MapViewController.colorFromHex (kept local so
// this file stays self-contained).
private func mapCardColor(fromHex hex: String) -> Color? {
    var h = hex.trimmingCharacters(in: .whitespaces)
    if h.hasPrefix("#") { h = String(h.dropFirst()) }
    if h.count == 3 {
        var out = ""
        for ch in h { out.append(ch); out.append(ch) }
        h = out
    }
    guard h.count == 6, let v = UInt32(h, radix: 16) else { return nil }
    return Color(red: Double((v >> 16) & 0xff) / 255.0,
                 green: Double((v >> 8) & 0xff) / 255.0,
                 blue: Double(v & 0xff) / 255.0)
}

struct MapStationBadgeView: View {
    let line: MapStationCardLine
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let bg = mapCardColor(fromHex: line.colorHex) ?? .gray
        let fg = mapCardColor(fromHex: line.textHex) ?? .white
        // Official rectangular plate (user 2026-12-01;
        // proportions re-measured against the official badge
        // grid 2026-12-02): NO border (user 2026-12-02 final:
        // 「不要边」); pinned keeps a white 3.5pt ring as the
        // only state mark — with borderless badges the ring
        // stays clearly visible. Named lines Chinese over
        // English, centred like the official plates.
        Group {
            if line.top.isEmpty {
                VStack(alignment: .center, spacing: 1) {
                    Text(line.left)
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(fg)
                        .lineLimit(1)
                        .fixedSize()
                    if !line.bottom.isEmpty {
                        Text(line.bottom)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(fg.opacity(0.92))
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
            } else {
                HStack(spacing: 6) {
                    Text(line.left)
                        .font(.system(size: 46, weight: .bold))
                        .foregroundColor(fg)
                        .lineLimit(1)
                        .fixedSize()
                    VStack(alignment: .leading, spacing: 1) {
                        Text(line.top)
                            .font(.system(size: 19, weight: .bold))
                            .foregroundColor(fg)
                            .lineLimit(1)
                            .fixedSize()
                        Text(line.bottom)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(fg.opacity(0.92))
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
            }
        }
        .padding(.leading, 8)
        .padding(.trailing, 8)
        .padding(.vertical, 2)
        .background(bg)
        .cornerRadius(2.5)
        .overlay {
            if line.pinned {
                RoundedRectangle(cornerRadius: 2.5)
                    .stroke(Color.white, lineWidth: 3.5)
            }
        }
    }
}

// Left-aligned wrapping row layout for the badges (iOS 16 Layout
// protocol) — replaces the manual x/y packing the UIKit card did.
struct MapBadgeFlowLayout: Layout {
    var spacing: CGFloat = 6

    // One row-packing pass shared by measuring and placing, so the
    // reported height always matches the rows actually placed
    // (2026-12-06: the two passes used different widths — measured
    // with an unspecified proposal as one row, placed wrapped into
    // two — and the second badge row drew outside the fields card
    // onto the search button). Callers inside stacks should give
    // this layout a finite width (e.g. .frame(maxWidth: .infinity))
    // so the measure pass sees the same width as placement.
    private func pack(subviews: Subviews, maxWidth: CGFloat)
        -> (rows: [[(sub: LayoutSubview, size: CGSize, x: CGFloat)]],
            rowHeights: [CGFloat], height: CGFloat, width: CGFloat) {
        var rows: [[(sub: LayoutSubview, size: CGSize, x: CGFloat)]] = []
        var rowHeights: [CGFloat] = []
        var row: [(sub: LayoutSubview, size: CGSize, x: CGFloat)] = []
        var x: CGFloat = 0, rowH: CGFloat = 0, contentW: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                rows.append(row)
                rowHeights.append(rowH)
                contentW = max(contentW, x - spacing)
                row = []
                x = 0
                rowH = 0
            }
            row.append((sub, size, x))
            x += size.width + spacing
            rowH = max(rowH, size.height)
        }
        if !row.isEmpty {
            rows.append(row)
            rowHeights.append(rowH)
            contentW = max(contentW, x - spacing)
        }
        let height = rowHeights.reduce(0, +) + spacing * CGFloat(max(0, rowHeights.count - 1))
        return (rows, rowHeights, height, contentW)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        let packed = pack(subviews: subviews, maxWidth: maxWidth)
        return CGSize(width: maxWidth == .infinity ? packed.width : maxWidth,
                      height: packed.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        // Pack rows first, then place each item vertically centered
        // in its row (the transfer station names in the route chain
        // used to stick to the row top, user 2026-12-02).
        let packed = pack(subviews: subviews, maxWidth: bounds.width)
        var y = bounds.minY
        for (i, r) in packed.rows.enumerated() {
            for item in r {
                item.sub.place(at: CGPoint(x: bounds.minX + item.x,
                                           y: y + (packed.rowHeights[i] - item.size.height) / 2),
                               proposal: ProposedViewSize(item.size))
            }
            y += packed.rowHeights[i] + spacing
        }
    }
}

struct MapStationCardView: View {
    @ObservedObject var model: MapStationCardModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Title row with the top-right ✕ (26A18, user
            // 2026-12-05 「右上角的关闭按钮呢？」) — same native
            // glass circle as the real-map card's close button;
            // sits in the title row so the expanded sections
            // below never cover it.
            HStack(alignment: .top) {
                Text(model.name)
                    .font(.title3.weight(.semibold))
                    .foregroundColor(.primary)
                    .lineLimit(1)
                Spacer()
                Button { model.onClose?() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 36, height: 36)
                }
                .modifier(NativeGlassCircleButtonStyle())
                .controlSize(.regular)
            }
            // 26A22 (user 2026-12-06 前门截图：服务设施展开后
            // 卡片顶出屏幕、站名挤到状态栏）: badges + the
            // two info sections scroll inside CardScrollArea
            // (height-capped, shared with the real-map card);
            // the title row above (✕) and the endpoint
            // buttons below stay fixed and always tappable.
            CardScrollArea {
            if !model.lines.isEmpty {
                MapBadgeFlowLayout(spacing: 6) {
                    ForEach(model.lines) { line in
                        Button {
                            model.onPin?(line.key)
                        } label: {
                            MapStationBadgeView(line: line)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            // 出入口 / 服务设施（26A17): the real-map card's
            // collapsible sections, reused as-is (collapsed by
            // default, 暂无数据 when the city/station has no
            // station-info data). .id 带站名，换站后回到收起。
            RealMapInfoSection(title: model.exitsTitle,
                               items: model.exits,
                               noDataText: model.noDataText)
                .id(model.name + "|exits")
            RealMapInfoSection(title: model.facilitiesTitle,
                               items: model.facilities,
                               noDataText: model.noDataText)
                .id(model.name + "|facilities")
            }
            HStack(spacing: 10) {
                cardButton(title: model.fromLabel,
                           tint: Color(uiColor: .systemBlue)) { model.onFrom?() }
                cardButton(title: model.toLabel,
                           tint: Color(red: 229.0 / 255.0, green: 72.0 / 255.0, blue: 77.0 / 255.0)) { model.onTo?() }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    // Native system buttons (SDK 27.2): Liquid Glass style on
    // iOS 26+, bordered below; tint carries the from/to colour
    // coding the old plates used.
    @ViewBuilder
    private func cardButton(title: String, tint: Color, action: @escaping () -> Void) -> some View {
        if #available(iOS 26.0, *) {
            Button(title, action: action)
                .buttonStyle(.glass)
                .tint(tint)
                .controlSize(.large)
                .frame(maxWidth: .infinity)
        } else {
            Button(title, action: action)
                .buttonStyle(.bordered)
                .tint(tint)
                .controlSize(.large)
                .frame(maxWidth: .infinity)
        }
    }
}

// Owns the hosting controller so AppDelegate never needs SwiftUI
// types: it adds `viewController` as a child inside the existing
// glass container and forwards mapCardFrame dicts to `update`.
final class MapStationCardHost {
    let model = MapStationCardModel()
    let viewController: UIHostingController<MapStationCardView>

    init() {
        viewController = UIHostingController(rootView: MapStationCardView(model: model))
        viewController.view.backgroundColor = .clear
        // The card height follows the SwiftUI content (station name
        // + wrapped badge rows + buttons), same as the old stack.
        viewController.sizingOptions = [.intrinsicContentSize]
    }

    func update(name: String, city: String, rawLines: [[String: Any]],
                fromLabel: String, toLabel: String,
                exitsTitle: String, facilitiesTitle: String, noDataText: String) {
        model.update(name: name, city: city, rawLines: rawLines,
                     fromLabel: fromLabel, toLabel: toLabel,
                     exitsTitle: exitsTitle, facilitiesTitle: facilitiesTitle,
                     noDataText: noDataText)
    }
}
