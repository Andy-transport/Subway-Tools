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
// colour, pinned = 2pt ring in the badge text colour, white in
// dark mode — 26H03/26H08), two 41pt buttons (from = system blue,
// to = the same red as before) on a 12%-grey rounded plate.
//
// The card's glass backplate stays UIKit (makeClearGlassEffectView
// on iOS 26+, solidCardColor() below) so the Liquid Glass slider
// keeps driving it through queryGlassViews exactly as before; the
// SwiftUI content rides transparent above it. The container is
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
        HStack(spacing: 6) {
            Text(line.left)
                .font(.system(size: 38, weight: .heavy))
                .foregroundColor(fg)
                .lineLimit(1)
                .fixedSize()
            if line.top.isEmpty {
                Text(line.bottom)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(fg.opacity(0.92))
                    .lineLimit(1)
                    .fixedSize()
            } else {
                VStack(alignment: .leading, spacing: 1) {
                    Text(line.top)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(fg)
                        .lineLimit(1)
                        .fixedSize()
                    Text(line.bottom)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(fg.opacity(0.92))
                        .lineLimit(1)
                        .fixedSize()
                }
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, 11)
        .padding(.vertical, 3)
        .background(bg)
        .cornerRadius(7)
        .overlay(
            RoundedRectangle(cornerRadius: 7)
                .stroke(line.pinned ? (colorScheme == .dark ? Color.white : fg) : Color.clear,
                        lineWidth: 2)
        )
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
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowH + spacing
                rowH = 0
            }
            sub.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowH = max(rowH, size.height)
        }
    }
}

struct MapStationCardView: View {
    @ObservedObject var model: MapStationCardModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(model.name)
                .font(.system(size: 17, weight: .bold))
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
                           color: Color(uiColor: .systemBlue)) { model.onFrom?() }
                cardButton(title: model.toLabel,
                           color: Color(red: 229.0 / 255.0, green: 72.0 / 255.0, blue: 77.0 / 255.0)) { model.onTo?() }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private func cardButton(title: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(color)
                .frame(maxWidth: .infinity)
                .frame(height: 41)
                .background(Color(red: 120.0 / 255.0, green: 120.0 / 255.0, blue: 128.0 / 255.0).opacity(0.12))
                .cornerRadius(12)
        }
        .buttonStyle(.plain)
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
