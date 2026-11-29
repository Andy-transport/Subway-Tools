import SwiftUI
import WidgetKit
import ActivityKit

// Live Activity widget (build 65): renders the active trip on the Lock
// Screen and in the Dynamic Island. All labels and station names arrive
// pre-localized from the app (in TripAttributes / ContentState), so this
// view does no localization itself. The countdown uses Text(timer),
// which the system keeps ticking even when the app is suspended.

// One @main bundle for the whole extension: the Live Activity
// (16.1+) plus the first/last-train home-screen widget (17+,
// AppIntentConfiguration). The widget is added conditionally so
// the Live Activity keeps working on iOS 16.1–16.x.
@main
struct SubwayWidgets: WidgetBundle {
    var body: some Widget {
        LiveActivityWidget()
        if #available(iOS 17.0, *) {
            FirstLastTrainWidget()
        }
    }
}

struct LiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TripAttributes.self) { context in
            TripLockScreenView(context: context)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    TripIslandLeading(context: context)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    TripIslandTrailing(context: context)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    TripIslandBottom(context: context)
                }
            } compactLeading: {
                // 26H08: device showed the compact island stretched
                // almost full-width with a big empty gap. The default
                // Label (body-sized icon + title) is wider than this
                // content needs; use a caption-sized icon+number and
                // fixedSize() so the pill hugs the content instead
                // of taking a wide proposed width. (The trailing
                // timer needed a different fix — see below.)
                HStack(spacing: 3) {
                    Image(systemName: "tram.fill")
                        .font(.caption2)
                    Text("\(context.state.remainingStops)")
                        .font(.caption2).fontWeight(.semibold)
                        .monospacedDigit()
                        .lineLimit(1)
                }
                .fixedSize()
            } compactTrailing: {
                // 26H08: Text(.timer) reserves a huge ideal width
                // (the open-ended timer format), and fixedSize()
                // let that width win — on device the compact pill
                // stretched almost full-width and the digits were
                // pushed out of the visible trailing region. Pin
                // the timer to a snug fixed width sized for MM:SS
                // at caption2; minimumScaleFactor shrinks H:MM:SS
                // to fit instead of widening the pill.
                Text(context.state.arrivalDate, style: .timer)
                    .font(.caption2)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(width: 44, alignment: .trailing)
            } minimal: {
                Image(systemName: "tram.fill")
            }
        }
    }
}

// MARK: - Helpers

func colorFromHex(_ hex: String) -> Color {
    var h = hex.trimmingCharacters(in: .whitespacesAndNewlines)
    if h.hasPrefix("#") { h.removeFirst() }
    guard h.count == 6, let v = Int(h, radix: 16) else { return Color.blue }
    let r = Double((v >> 16) & 0xFF) / 255
    let g = Double((v >> 8) & 0xFF) / 255
    let b = Double(v & 0xFF) / 255
    return Color(red: r, green: g, blue: b)
}

func stopsText(_ format: String, _ n: Int) -> String {
    return format.replacingOccurrences(of: "{n}", with: "\(n)")
}

// MARK: - Lock Screen (banner)

struct TripLockScreenView: View {
    let context: ActivityViewContext<TripAttributes>
    var body: some View {
        // Badge colour/name come from the state (26H08) so they can
        // switch to the new line at a transfer.
        let theme = colorFromHex(context.state.themeHex)
        let state = context.state
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if !context.state.lineName.isEmpty {
                    Text(context.state.lineName)
                        .font(.caption2).fontWeight(.bold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(theme)
                        .clipShape(Capsule())
                }
                Text(context.attributes.fromName + " →")
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .allowsTightening(true)
                // Destination badge (26H08): the line that arrives
                // at the destination, static attributes — same
                // capsule style as the current-segment badge above.
                // On a single-segment trip both badges show the
                // same line, which is intended.
                if !context.attributes.destLineName.isEmpty {
                    Text(context.attributes.destLineName)
                        .font(.caption2).fontWeight(.bold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(colorFromHex(context.attributes.destThemeHex))
                        .clipShape(Capsule())
                        .fixedSize()
                }
                Text(context.attributes.toName)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .allowsTightening(true)
            }
            if state.status == "arrived" {
                Text(context.attributes.arrivedLabel)
                    .font(.subheadline).fontWeight(.semibold)
                    .foregroundColor(theme)
            } else {
                HStack {
                    Text(context.attributes.nextLabel + " " + state.nextStation)
                        .font(.subheadline).fontWeight(.semibold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .allowsTightening(true)
                    Spacer()
                    Text(stopsText(context.attributes.stopsFormat, state.remainingStops))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Text(state.arrivalDate, style: .timer)
                        .font(.subheadline).fontWeight(.bold)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
        }
        .padding(12)
    }
}

// MARK: - Dynamic Island

struct TripIslandLeading: View {
    let context: ActivityViewContext<TripAttributes>
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(context.attributes.fromName + " → " + context.attributes.toName)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .allowsTightening(true)
                // 26H08: device showed the first glyph half-clipped —
                // the scaled text still laid out at its unscaled
                // width, centered, overflowing the leading region's
                // left edge. Anchor it leading and let any residual
                // overflow truncate at the TAIL (ellipsis), never
                // clip the first character.
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            // 26H08: the line name moved from under the title to
            // the bottom "next station" row (TripIslandBottom) —
            // the title row is just "from → to" now.
        }
        // Keep the title clear of the island's rounded left edge.
        .padding(.leading, 4)
    }
}

struct TripIslandTrailing: View {
    let context: ActivityViewContext<TripAttributes>
    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text(context.state.arrivalDate, style: .timer)
                .font(.subheadline).fontWeight(.semibold)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(stopsText(context.attributes.stopsFormat, context.state.remainingStops))
                .font(.caption2)
                .foregroundColor(.secondary)
        }
    }
}

struct TripIslandBottom: View {
    let context: ActivityViewContext<TripAttributes>
    var body: some View {
        HStack {
            Label(context.attributes.nextLabel + " " + context.state.nextStation, systemImage: "tram.fill")
                .font(.subheadline)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .allowsTightening(true)
            // 26H08: current line name beside the next-station
            // label (moved here from under the island title).
            if !context.state.lineName.isEmpty {
                Text(context.state.lineName)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .fixedSize()
            }
            Spacer()
            Text(context.attributes.tripLabel)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        // 26H08: device showed this last row hugging the island's
        // bottom rounded corner with a slight clipped look — give
        // it breathing room above the bottom edge.
        .padding(.bottom, 6)
    }
}
