import SwiftUI
import WidgetKit
import ActivityKit

// Live Activity widget (build 65): renders the active trip on the Lock
// Screen and in the Dynamic Island. All labels and station names arrive
// pre-localized from the app (in TripAttributes / ContentState), so this
// view does no localization itself. The countdown uses Text(timer),
// which the system keeps ticking even when the app is suspended.

// One @main bundle for the whole extension: the Live Activity
// (16.1+) plus the first/last-train home-screen widgets
// (StaticConfiguration + the AppIntentConfiguration variant,
// re-registered 2026-11-30 for one more test — see below).
@main
struct SubwayWidgets: WidgetBundle {
    var body: some Widget {
        LiveActivityWidget()
        // FirstLastTrainWidget (AppIntentConfiguration) was
        // DEREGISTERED on 2026-11-30 after its timeline was
        // never delivered on device (eternal grey placeholder)
        // despite the probe/hardcoded-entry experiments, while
        // the StaticConfiguration widgets in the same appex
        // render fine. RE-REGISTERED later the same day for one
        // more test: WidgetStationQuery now has defaultResult()
        // and a light suggestedEntities() that never triggers
        // the full-index load during intent reconstruction.
        // The probe timeline stays in FirstLastProvider — if
        // 「时间线已送达」 shows, delivery works and the real
        // timeline can be restored.
        if #available(iOS 17.0, *) { FirstLastTrainWidget() }
        // TEMPORARY diagnostic (2026-11-29 grey-placeholder
        // investigation): StaticConfiguration widget to isolate
        // whether the fault is in the AppIntents/async layer.
        // Remove this line together with FirstLastDiagnosticWidget
        // in FirstLastTrainWidget.swift once diagnosed.
        FirstLastDiagnosticWidget()
        // The first/last-train home-screen widget (promoted from
        // the 2026-11-29 static comparison to the formal widget
        // on 2026-11-30): StaticConfiguration + real WidgetData,
        // station switchable via prev/next buttons. Kind stays
        // "FirstLastStaticWidget" so existing home-screen
        // instances keep working; only the display name dropped
        // the ·静态 suffix.
        FirstLastStaticWidget()
    }
}

struct LiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TripAttributes.self) { context in
            TripLockScreenView(context: context)
        } dynamicIsland: { context in
            DynamicIsland {
                // Now-Playing-style big card (user request): big
                // line-colour artwork square on the left, two text
                // lines in the centre, countdown on the right,
                // progress bar + status row along the bottom.
                DynamicIslandExpandedRegion(.leading) {
                    TripIslandArtwork(context: context)
                }
                DynamicIslandExpandedRegion(.center) {
                    TripIslandCenter(context: context)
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

// Big rounded square on the left of the expanded island, sized
// like Now Playing's album artwork: current line's colour with a
// white tram glyph. Follows the current segment via state.themeHex.
struct TripIslandArtwork: View {
    let context: ActivityViewContext<TripAttributes>
    var body: some View {
        let theme = colorFromHex(context.state.themeHex)
        ZStack {
            RoundedRectangle(cornerRadius: 14)
                .fill(theme)
            Image(systemName: "tram.fill")
                .font(.system(size: 28, weight: .semibold))
                .foregroundColor(.white)
        }
        .frame(width: 62, height: 62)
        // Keep the square clear of the island's rounded left edge.
        .padding(.leading, 4)
        .padding(.top, 2)
    }
}

// Two text lines beside the artwork, Now Playing style: bold
// "from → to" title on top, next station + line badge below.
struct TripIslandCenter: View {
    let context: ActivityViewContext<TripAttributes>
    var body: some View {
        let state = context.state
        let theme = colorFromHex(state.themeHex)
        VStack(alignment: .leading, spacing: 4) {
            Text(context.attributes.fromName + " → " + context.attributes.toName)
                // Large-card expanded island: bigger, bolder title.
                .font(.title3).fontWeight(.bold)
                .lineLimit(1)
                .minimumScaleFactor(0.45)
                .allowsTightening(true)
                // 26H08: device showed the first glyph half-clipped —
                // the scaled text still laid out at its unscaled
                // width, centered, overflowing the leading region's
                // left edge. Anchor it leading and let any residual
                // overflow truncate at the TAIL (ellipsis), never
                // clip the first character.
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 6) {
                if state.status == "arrived" {
                    Text(context.attributes.arrivedLabel)
                        .font(.headline)
                        .foregroundColor(theme)
                        .lineLimit(1)
                } else {
                    Text(context.attributes.nextLabel + " " + state.nextStation)
                        .font(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .allowsTightening(true)
                }
                // Current-segment line badge: line's own colour
                // and name from the state, same capsule style as
                // the lock-screen card.
                if !state.lineName.isEmpty {
                    Text(state.lineName)
                        .font(.caption).fontWeight(.bold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(theme)
                        .clipShape(Capsule())
                        .fixedSize()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct TripIslandTrailing: View {
    let context: ActivityViewContext<TripAttributes>
    var body: some View {
        // 26H08: tall-island layout — the trailing region keeps
        // just the countdown beside the title; the remaining-stops
        // text moved to the bottom region's last row.
        Text(context.state.arrivalDate, style: .timer)
            // Large-card expanded island: timer matches the title size.
            .font(.title3).fontWeight(.bold)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            // 26H08: Text(.timer) reserves a huge ideal width (same
            // root cause as the compact fix) — in the expanded island
            // it squeezed the leading title into tail truncation
            // ("工人体育场 → 朝…"). Pin the timer to a snug fixed
            // width sized for MM:SS at title3 so the title keeps the
            // rest of the row and can scale instead of truncating.
            .frame(width: 68, alignment: .trailing)
    }
}

struct TripIslandBottom: View {
    let context: ActivityViewContext<TripAttributes>
    var body: some View {
        let state = context.state
        let theme = colorFromHex(state.themeHex)
        // Progress from real data only: total stops (attributes)
        // minus remaining stops (state). If the total is missing
        // the bar is omitted rather than fabricated.
        let total = context.attributes.totalStops
        let fraction: Double? = total > 0
            ? min(1, max(0, Double(total - state.remainingStops) / Double(total)))
            : nil
        // Now-Playing-style big card: the bottom region carries
        // just the progress bar and the status row (next station
        // + badge moved up beside the artwork, TripIslandCenter).
        // Height stays in the same ballpark as the previous
        // three-row layout, which fit the system's expanded-area
        // cap on device — whitespace beats clipping (the earlier
        // bottom-row occlusion was an overflow).
        VStack(alignment: .leading, spacing: 7) {
            if let fraction = fraction {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.25))
                        Capsule()
                            .fill(theme)
                            .frame(width: max(0, geo.size.width * CGFloat(fraction)))
                    }
                }
                .frame(height: 7)
            }
            HStack {
                Text(stopsText(context.attributes.stopsFormat, state.remainingStops))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                Spacer()
                Text(context.attributes.tripLabel)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        // 26H08: device showed this last row hugging the island's
        // bottom rounded corner with a slight clipped look — give
        // it breathing room above the bottom edge. 6 was still too
        // tight on device (#207 screenshot), raised to 12.
        // Large-card pass: 14 to match the bigger type above.
        .padding(.bottom, 14)
    }
}
