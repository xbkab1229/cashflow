import AppKit
import SwiftUI

enum CashflowMotion {
    /// Critically damped — glides briskly with zero bounce or wobble.
    static let tabPill: Animation = .spring(response: 0.24, dampingFraction: 0.94)
    /// Calm cross-fade for swapping views inside a fixed container.
    static let contentFade: Animation = .easeOut(duration: 0.14)
    /// Smooth in-card sheet reveal/dismiss.
    static let sheet: Animation = .spring(response: 0.26, dampingFraction: 0.92)
    /// Crisp hover & privacy feedback.
    static let micro: Animation = .easeOut(duration: 0.10)
    /// Smooth rolling numbers & progress bar.
    static let numeric: Animation = .easeOut(duration: 0.18)
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r: UInt64
        let g: UInt64
        let b: UInt64
        let a: UInt64
        switch cleaned.count {
        case 6:
            (a, r, g, b) = (255, (int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = ((int >> 24) & 0xFF, (int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 26, 115, 232)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: Double(a) / 255.0
        )
    }
}

extension NSColor {
    convenience init(hexString: String) {
        let cleaned = hexString.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = CGFloat((int >> 16) & 0xFF) / 255.0
        let g = CGFloat((int >> 8) & 0xFF) / 255.0
        let b = CGFloat(int & 0xFF) / 255.0
        self.init(srgbRed: r, green: g, blue: b, alpha: 1.0)
    }
}

struct GooglePalette {
    let background: Color
    let surface: Color
    let surfaceHover: Color
    let border: Color
    let divider: Color
    let text: Color
    let muted: Color
    let subtle: Color
    let accent: Color
    let accentBg: Color
    let accentText: Color
    let primaryButtonBg: Color
    let primaryButtonText: Color
    let green: Color
    let greenBg: Color
    let red: Color
    let redBg: Color
    let inputBg: Color
    let tabTrack: Color
    let tabActive: Color
    let progressTrack: Color
    let progressStart: Color
    let progressEnd: Color

    static func resolve(for colorScheme: ColorScheme) -> GooglePalette {
        if colorScheme == .dark {
            return GooglePalette(
                background: Color(hex: "#202124"),
                surface: Color(hex: "#292A2D"),
                surfaceHover: Color(hex: "#35373C"),
                border: Color(hex: "#3C4043"),
                divider: Color(hex: "#323438"),
                text: Color(hex: "#E8EAED"),
                muted: Color(hex: "#9AA0A6"),
                subtle: Color(hex: "#71767C"),
                accent: Color(hex: "#8AB4F8"),
                accentBg: Color(hex: "#8AB4F8").opacity(0.16),
                accentText: Color(hex: "#AECBFA"),
                primaryButtonBg: Color(hex: "#8AB4F8"),
                primaryButtonText: Color(hex: "#172B4D"),
                green: Color(hex: "#81C995"),
                greenBg: Color(hex: "#81C995").opacity(0.16),
                red: Color(hex: "#F28B82"),
                redBg: Color(hex: "#F28B82").opacity(0.16),
                inputBg: Color(hex: "#17181A"),
                tabTrack: Color(hex: "#2D2F33"),
                tabActive: Color(hex: "#3C4043"),
                progressTrack: Color(hex: "#3C4043"),
                progressStart: Color(hex: "#8AB4F8"),
                progressEnd: Color(hex: "#81C995")
            )
        } else {
            return GooglePalette(
                background: Color(hex: "#FFFFFF"),
                surface: Color(hex: "#F8F9FA"),
                surfaceHover: Color(hex: "#EEF0F3"),
                border: Color(hex: "#E0E2E0"),
                divider: Color(hex: "#ECEEF1"),
                text: Color(hex: "#202124"),
                muted: Color(hex: "#5F6368"),
                subtle: Color(hex: "#80868B"),
                accent: Color(hex: "#1A73E8"),
                accentBg: Color(hex: "#E8F0FE"),
                accentText: Color(hex: "#174EA6"),
                primaryButtonBg: Color(hex: "#1A73E8"),
                primaryButtonText: Color(hex: "#FFFFFF"),
                green: Color(hex: "#137333"),
                greenBg: Color(hex: "#E6F4EA"),
                red: Color(hex: "#C5221F"),
                redBg: Color(hex: "#FCE8E6"),
                inputBg: Color(hex: "#FFFFFF"),
                tabTrack: Color(hex: "#F1F3F4"),
                tabActive: Color(hex: "#FFFFFF"),
                progressTrack: Color(hex: "#E8EAED"),
                progressStart: Color(hex: "#1A73E8"),
                progressEnd: Color(hex: "#137333")
            )
        }
    }
}

/// Firm, desktop-native press feedback with zero rubbery scaling wobble.
struct SolidPressButtonStyle: ButtonStyle {
    var pressedOpacity: Double = 0.72

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? pressedOpacity : 1.0)
            .animation(CashflowMotion.micro, value: configuration.isPressed)
    }
}

struct HoverCircleIconButton: View {
    let systemImage: String
    var isActive: Bool = false
    let palette: GooglePalette
    var tooltip: String = ""
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(isActive ? palette.accentText : (isHovering ? palette.text : palette.muted))
                .frame(width: 32, height: 32)
                .background(
                    Circle()
                        .fill(isActive ? palette.accentBg : (isHovering ? palette.surfaceHover : Color.clear))
                )
                .contentShape(Circle())
        }
        .buttonStyle(SolidPressButtonStyle())
        .help(tooltip)
        .onHover { isHovering = $0 }
        .animation(CashflowMotion.micro, value: isHovering)
        .animation(CashflowMotion.micro, value: isActive)
    }
}

struct SlidingSegmentedControl<Option: Hashable>: View {
    let options: [Option]
    let selection: Option
    let title: (Option) -> String
    let palette: GooglePalette
    var height: CGFloat = 32
    var cornerRadius: CGFloat = 10
    var fontSize: CGFloat = 12.5
    let onSelect: (Option) -> Void

    @Namespace private var pillNS
    @State private var hovered: Option?

    var body: some View {
        let innerRadius = max(5, cornerRadius - 2)
        HStack(spacing: 3) {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selection
                let isHovered = hovered == option && !isSelected

                Button {
                    if option != selection {
                        withAnimation(CashflowMotion.tabPill) {
                            onSelect(option)
                        }
                    }
                } label: {
                    ZStack {
                        if isSelected {
                            RoundedRectangle(cornerRadius: innerRadius, style: .continuous)
                                .fill(palette.tabActive)
                                .shadow(color: .black.opacity(0.07), radius: 1.5, y: 1)
                                .matchedGeometryEffect(id: "activePill", in: pillNS)
                        } else if isHovered {
                            RoundedRectangle(cornerRadius: innerRadius, style: .continuous)
                                .fill(palette.surfaceHover.opacity(0.70))
                        }

                        Text(title(option))
                            .font(.system(size: fontSize, weight: isSelected ? .semibold : .medium))
                            .foregroundStyle(
                                isSelected ? palette.text : (isHovered ? palette.text.opacity(0.85) : palette.muted)
                            )
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
                    .contentShape(RoundedRectangle(cornerRadius: innerRadius, style: .continuous))
                }
                .buttonStyle(SolidPressButtonStyle(pressedOpacity: 0.85))
                .onHover { hovering in
                    withAnimation(CashflowMotion.micro) {
                        if hovering {
                            hovered = option
                        } else if hovered == option {
                            hovered = nil
                        }
                    }
                }
            }
        }
        .padding(3)
        .background(palette.tabTrack, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

struct HoverBackgroundModifier: ViewModifier {
    let hoverColor: Color
    let idleColor: Color
    let cornerRadius: CGFloat
    @State private var isHovering = false

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(isHovering ? hoverColor : idleColor)
            )
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .onHover { isHovering = $0 }
            .animation(CashflowMotion.micro, value: isHovering)
    }
}

extension View {
    func hoverSurface(idle: Color, hover: Color, cornerRadius: CGFloat = 10) -> some View {
        modifier(HoverBackgroundModifier(hoverColor: hover, idleColor: idle, cornerRadius: cornerRadius))
    }
}
