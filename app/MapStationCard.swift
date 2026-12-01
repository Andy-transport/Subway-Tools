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
// The card's glass backplate stays UIKit (makeClearGlassEffectView
// on iOS 26+, solidCardColor() below) so the Liquid Glass slider
// keeps driving it through queryGlassViews exactly as before; the
// SwiftUI content rides transparent above it. 1.1.1 (26A01): a
// semi-opaque plate (mapCardBaseColor) now sits under the clear
// glass on iOS 26+ — without it the dark-mode map showed straight
// through the card text. The container is
// pinned 16pt from both edges and 84pt above the safe-area bottom
// — above the native tab bar, never under it
// (native_fullscreen_gating_pages skill).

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

    var onFrom: (() -> Void)?
    var onTo: (() -> Void)?
    var onPin: ((String) -> Void)?

    func update(name: String, rawLines: [[String: Any]], fromLabel: String, toLabel: String) {
        self.name = name
        self.fromLabel = fromLabel
        self.toLabel = toLabel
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

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                x = 0
                y += rowH + spacing
                rowH = 0
            }
            x += size.width + spacing
            rowH = max(rowH, size.height)
        }
        return CGSize(width: maxWidth == .infinity ? x : maxWidth, height: y + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        // Two passes: pack rows first, then place each item vertically
        // centered in its row (the transfer station names in the route
        // chain used to stick to the row top, user 2026-12-02).
        var rows: [[(sub: LayoutSubview, size: CGSize, x: CGFloat)]] = []
        var rowHeights: [CGFloat] = []
        var row: [(sub: LayoutSubview, size: CGSize, x: CGFloat)] = []
        var x = bounds.minX, rowH: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                rows.append(row)
                rowHeights.append(rowH)
                row = []
                x = bounds.minX
                rowH = 0
            }
            row.append((sub, size, x))
            x += size.width + spacing
            rowH = max(rowH, size.height)
        }
        if !row.isEmpty {
            rows.append(row)
            rowHeights.append(rowH)
        }
        var y = bounds.minY
        for (i, r) in rows.enumerated() {
            for item in r {
                item.sub.place(at: CGPoint(x: item.x, y: y + (rowHeights[i] - item.size.height) / 2),
                               proposal: ProposedViewSize(item.size))
            }
            y += rowHeights[i] + spacing
        }
    }
}

struct MapStationCardView: View {
    @ObservedObject var model: MapStationCardModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(model.name)
                .font(.title3.weight(.semibold))
                .foregroundColor(.primary)
                .lineLimit(1)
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

    func update(name: String, rawLines: [[String: Any]], fromLabel: String, toLabel: String) {
        model.update(name: name, rawLines: rawLines, fromLabel: fromLabel, toLabel: toLabel)
    }
}
