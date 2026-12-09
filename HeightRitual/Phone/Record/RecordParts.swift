import SwiftUI

/// A full-width rounded button of the redesign. On the wall it names its controller button:
/// "Save (✓)", "Retake (↩)".
struct PillButton: View {
    enum Style { case primary, secondary, record }

    let surface: Surface
    let title: Text
    var systemImage: String?
    var control: ControlIcon.Glyph?
    var style: Style = .primary
    var size: CGSize
    var action: () -> Void = {}

    var body: some View {
        let fontSize = surface.v(17, 26)
        let label = HStack(spacing: surface.v(6, 8)) {
            if let systemImage {
                Image(systemName: systemImage)
            }
            title
            if surface == .wall, let control {
                HStack(spacing: 2) {
                    Text(verbatim: "(")
                    ControlIcon(glyph: control, size: fontSize * 1.15)
                    Text(verbatim: ")")
                }
            }
        }
        .font(Theme.label(fontSize))
        .foregroundStyle(foreground)
        .frame(width: size.width, height: size.height)
        .background(background, in: Capsule())

        if surface == .phone {
            Button(action: action) { label }
                .buttonStyle(PressStyle())
        } else {
            label
        }
    }

    private var foreground: Color {
        switch style {
        case .primary, .record: return Theme.paper
        case .secondary: return surface == .wall ? Theme.paper : Theme.ink
        }
    }

    private var background: Color {
        switch style {
        case .primary: return Theme.accent
        case .record: return Theme.record
        case .secondary: return surface == .wall ? Theme.wallSecondaryButton : Theme.secondaryButton
        }
    }
}

/// Fills from empty to full over the five seconds of filming.
struct FilmProgressBar: View {
    var width: CGFloat
    var height: CGFloat
    var track: Color = Theme.progressTrack
    var fill: Color = Theme.progress
    @State private var fraction = 0.0

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(track)
            Capsule().fill(fill).frame(width: max(height, width * fraction))
        }
        .frame(width: width, height: height)
        .onAppear {
            fraction = 0
            withAnimation(.linear(duration: Double(AppState.filmSeconds))) { fraction = 1 }
        }
        .accessibilityHidden(true)
    }
}

/// The height dial (drawn after the reference picture in the redesign): a scale of centimetres
/// on a curve that turns under a fixed needle. The value is animatable, so the scale glides when
/// the knob steps it. On the phone it is dragged sideways.
struct HeightDial: View, Animatable {
    let surface: Surface
    var valueCM: Double
    let width: CGFloat
    let height: CGFloat

    var animatableData: Double {
        get { valueCM }
        set { valueCM = newValue }
    }

    /// Degrees of arc per centimetre.
    static let degreesPerCM = 14.0
    /// Marks fade out to nothing at this angle on either side.
    static let visibleDegrees = 60.0

    var radius: CGFloat { surface.v(176, 232) }

    var body: some View {
        Canvas { ctx, size in
            let k = surface.v(1, 1.32)
            let center = CGPoint(x: size.width / 2, y: surface.v(77, 102) + radius)
            func point(_ degrees: Double, _ r: CGFloat) -> CGPoint {
                let a = degrees * .pi / 180
                return CGPoint(x: center.x + r * CGFloat(Darwin.sin(a)), y: center.y - r * CGFloat(Darwin.cos(a)))
            }

            // One track of marks, all centred on the same radius: a dot every millimetre, a short
            // line at the half and a long one at the whole centimetre, with its number. They fade
            // out towards the sides, so no number is cut off at the edge.
            let track = radius + 19 * k
            let first = Int(((valueCM - 5) * 10).rounded(.down)), last = Int(((valueCM + 5) * 10).rounded(.up))
            for tenth in first...last {
                let cm = Double(tenth) / 10
                let degrees = (cm - valueCM) * Self.degreesPerCM
                guard abs(degrees) < Self.visibleDegrees else { continue }
                let fade = Darwin.cos(degrees / Self.visibleDegrees * .pi / 2)
                let whole = tenth % 10 == 0, half = tenth % 5 == 0
                if whole || half {
                    let reach = (whole ? 11 : 5.5) * k
                    var tick = Path()
                    tick.move(to: point(degrees, track - reach))
                    tick.addLine(to: point(degrees, track + reach))
                    ctx.stroke(tick, with: .color(Theme.ink.opacity(fade * (whole ? 0.75 : 0.45))),
                               style: StrokeStyle(lineWidth: 2 * k, lineCap: .round))
                } else {
                    let p = point(degrees, track), r = 1.35 * k
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)),
                             with: .color(Theme.ink.opacity(fade * 0.4)))
                }
                if whole {
                    // Grows and rises a little as it comes under the needle.
                    let near = max(0, 1 - abs(cm - valueCM) / 0.6)
                    let label = Text(verbatim: "\(Int(cm))")
                        .font(.system(size: (16 + 7 * near) * k, weight: near > 0.5 ? .semibold : .regular).monospacedDigit())
                        .foregroundColor(Theme.ink.opacity(fade * (0.5 + 0.5 * near)))
                    ctx.draw(label, at: point(degrees, radius + (47 + 9 * near) * k), anchor: .center)
                }
            }

            // The needle, fixed in the middle; a paper edge keeps the marks from touching it.
            var needle = Path()
            needle.move(to: CGPoint(x: center.x, y: center.y - track - 17 * k))
            needle.addLine(to: CGPoint(x: center.x, y: center.y - track + 17 * k))
            ctx.stroke(needle, with: .color(Theme.paper), style: StrokeStyle(lineWidth: 10 * k, lineCap: .round))
            ctx.stroke(needle, with: .color(Theme.dialNeedle), style: StrokeStyle(lineWidth: 4.5 * k, lineCap: .round))
        }
        .frame(width: width, height: height)
        .accessibilityHidden(true)
    }
}

/// The record being made, as a black card: the clip if there is one, otherwise the outline at
/// the height on the dial, so turning the dial visibly grows or shrinks it.
struct DraftPreview: View {
    let size: CGSize
    @Environment(AppState.self) private var state

    var body: some View {
        let mm = state.draft?.heightMM ?? FootGuide.firstRecordMM
        ZStack {
            Color.black
            if let url = state.draft?.clip.rawVideoURL ?? state.draft?.clip.videoURL {
                LoopingVideo(url: url)
            } else {
                FootGuideOverlay(guide: FootGuide.make(camera: state.settings.camera, outlineMM: mm),
                                 accent: Theme.guide)
                    .animation(.spring(response: 0.35, dampingFraction: 0.8), value: mm)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: size.width * 0.06, style: .continuous))
    }
}
