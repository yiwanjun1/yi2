import SwiftUI

struct DesignSummary: View {
    let design: GeneratedDesign

    private var usesAppShell: Bool {
        let name = design.pattern["name", default: ""].lowercased()
        let sections = design.pattern["sections", default: ""].lowercased()
        return name.contains("app shell") || sections.contains("sidebar")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            directionCard
            paletteCard
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    layoutCard.frame(minWidth: 264)
                    typographyCard.frame(minWidth: 202)
                }
                VStack(spacing: 16) {
                    layoutCard
                    typographyCard
                }
            }
            rationaleCard
        }
        .textSelection(.enabled)
    }

    private var directionCard: some View {
        ResultCard {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 9) {
                    ResultSectionTitle(title: "设计方向", icon: "sparkle")
                    Text(design.style["name", default: "界面预览"])
                        .font(.system(size: 32, weight: .regular, design: .serif))
                        .foregroundStyle(ResultColors.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if let context = nonempty(design.style["best_for"]) {
                        resultBody(context)
                    }
                }
                Spacer(minLength: 0)
                if design.colorMode == "light" || design.colorMode == "dark" {
                    Label(
                        design.colorMode == "dark" ? "深色" : "浅色",
                        systemImage: design.colorMode == "dark" ? "moon" : "sun.max"
                    )
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(ResultColors.accent)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(ResultColors.tint, in: Capsule())
                    .fixedSize()
                    .accessibilityLabel(design.colorMode == "dark" ? "当前为深色方案" : "当前为浅色方案")
                }
            }

            DesignSpecimen(design: design, appShell: usesAppShell)
                .frame(height: 178)
                .accessibilityHidden(true)
        }
    }

    private var paletteCard: some View {
        let swatches = [
            ColorSwatch(label: "主色", value: design.colors["primary"]),
            ColorSwatch(label: "辅色", value: design.colors["secondary"]),
            ColorSwatch(label: "强调色", value: design.colors["accent"] ?? design.colors["cta"]),
            ColorSwatch(label: "背景", value: design.colors["background"]),
            ColorSwatch(label: "文本", value: design.colors["foreground"] ?? design.colors["text"])
        ].filter { $0.value != nil }

        return ResultCard {
            ResultSectionTitle(title: "语义色板", icon: "swatchpalette")
            HStack(alignment: .top, spacing: 10) {
                ForEach(swatches) { SwatchView(swatch: $0) }
            }
        }
    }

    private var layoutCard: some View {
        ResultCard {
            ResultSectionTitle(title: "页面结构", icon: "rectangle.split.3x1")
            if let pattern = nonempty(design.pattern["name"]) {
                Text(pattern)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(ResultColors.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            let sections = design.pattern["sections", default: ""]
                .split(separator: ">")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            ForEach(Array(sections.enumerated()), id: \.offset) { index, title in
                HStack(alignment: .firstTextBaseline, spacing: 9) {
                    Text(String(index + 1))
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(ResultColors.accent)
                        .frame(minWidth: 13, alignment: .leading)
                    resultBody(title)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var typographyCard: some View {
        ResultCard {
            ResultSectionTitle(title: "排版组合", icon: "textformat")
            if let heading = nonempty(design.typography["heading"]) {
                FontRole(label: "标题", family: heading)
            }
            if let body = nonempty(design.typography["body"]) {
                FontRole(label: "正文", family: body)
            }
            if let mood = nonempty(design.typography["mood"]) {
                resultBody(mood)
            }
        }
    }

    @ViewBuilder
    private var rationaleCard: some View {
        let motion = [design.motionSnippet["Category"], design.motionSnippet["Duration"]]
            .compactMap(nonempty)
            .joined(separator: " · ")
        let rationale = [
            ("布局", nonempty(design.pattern["conversion"])),
            ("配色", nonempty(design.colors["notes"])),
            ("交互", nonempty(design.keyEffects)),
            ("动效建议", nonempty(motion)),
            ("避免", nonempty(design.antiPatterns))
        ].compactMap { label, value in value.map { (label, $0) } }

        if !rationale.isEmpty {
            ResultCard {
                ResultSectionTitle(title: "推荐依据", icon: "list.bullet.rectangle")
                ForEach(rationale, id: \.0) { label, value in
                    HStack(alignment: .firstTextBaseline, spacing: 14) {
                        Text(label)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(ResultColors.accent)
                            .fixedSize()
                        resultBody(value)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func nonempty(_ value: String?) -> String? {
        guard let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return value
    }
}

private struct ColorSwatch: Identifiable {
    let label: String
    let value: String?

    var id: String { label }
}

private struct SwatchView: View {
    let swatch: ColorSwatch

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            RoundedRectangle(cornerRadius: 5)
                .fill(ResultColors.fromHex(swatch.value) ?? ResultColors.tint)
                .overlay {
                    RoundedRectangle(cornerRadius: 5)
                        .strokeBorder(ResultColors.border, lineWidth: 1)
                }
                .frame(height: 42)
                .accessibilityHidden(true)
            Text(swatch.label)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(ResultColors.ink)
            if let value = swatch.value {
                Text(value)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(ResultColors.body)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

private struct ResultCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(ResultColors.paper, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(ResultColors.border, lineWidth: 1)
                .allowsHitTesting(false)
        }
    }
}

private struct ResultSectionTitle: View {
    let title: String
    let icon: String

    var body: some View {
        Label(title, systemImage: icon)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(ResultColors.accent)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct FontRole: View {
    let label: String
    let family: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(ResultColors.body)
            Text(family)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(ResultColors.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

private func resultBody(_ text: String) -> some View {
    Text(text)
        .font(.system(size: 12))
        .foregroundStyle(ResultColors.body)
        .lineSpacing(3)
        .fixedSize(horizontal: false, vertical: true)
}

private struct DesignSpecimen: View {
    let design: GeneratedDesign
    let appShell: Bool

    private var primary: Color { token("primary", fallback: ResultColors.accent) }
    private var secondary: Color { token("secondary", fallback: primary) }
    private var accent: Color { token("accent", fallback: secondary) }
    private var background: Color { token("background", fallback: ResultColors.paper) }
    private var foreground: Color { token("foreground", fallback: ResultColors.ink) }
    private var surface: Color { token("card", fallback: background) }
    private var divider: Color { foreground.opacity(0.14) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                ForEach(0..<3) { _ in
                    Circle().fill(foreground.opacity(0.21)).frame(width: 4, height: 4)
                }
                Spacer()
                Text(design.project)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(foreground.opacity(0.85))
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(surface)
            Rectangle().fill(divider).frame(height: 1)
            if appShell {
                appShellLayout
            } else {
                projectLayout
            }
        }
        .background(background)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(divider, lineWidth: 1)
        }
    }

    private var appShellLayout: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 9) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(primary)
                    .frame(width: 18, height: 18)
                line(primary, width: 37)
                line(foreground.opacity(0.30), width: 29)
                line(foreground.opacity(0.22), width: 34)
                Spacer()
            }
            .padding(10)
            .frame(width: 66, alignment: .leading)
            .frame(maxHeight: .infinity)
            .background(surface)
            Rectangle().fill(divider).frame(width: 1)
            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    line(foreground.opacity(0.52), width: 74, height: 6)
                    Spacer(minLength: 4)
                    line(primary, width: 42, height: 11)
                }
                HStack(spacing: 6) {
                    ForEach(Array([primary, secondary, accent].enumerated()), id: \.offset) { _, color in
                        VStack(alignment: .leading, spacing: 5) {
                            line(foreground.opacity(0.28), width: 16)
                            line(color, width: 21, height: 6)
                        }
                        .padding(6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(surface, in: RoundedRectangle(cornerRadius: 4))
                        .overlay {
                            RoundedRectangle(cornerRadius: 4).strokeBorder(divider, lineWidth: 1)
                        }
                    }
                }
                VStack(spacing: 6) {
                    ForEach(0..<3) { row in
                        HStack(spacing: 12) {
                            line(foreground.opacity(0.26), width: 30 + CGFloat(row) * 6)
                            Spacer()
                            line(foreground.opacity(0.18), width: 20)
                            line(row.isMultiple(of: 2) ? accent : secondary, width: 13)
                        }
                    }
                }
                .padding(.horizontal, 5)
            }
            .padding(11)
            .frame(maxWidth: .infinity)
        }
    }

    private var projectLayout: some View {
        HStack(alignment: .center, spacing: 17) {
            VStack(alignment: .leading, spacing: 8) {
                line(foreground.opacity(0.64), width: 96, height: 8)
                line(foreground.opacity(0.50), width: 67, height: 8)
                line(foreground.opacity(0.26), width: 97)
                line(foreground.opacity(0.20), width: 56)
                line(accent, width: 36, height: 13)
                    .padding(.top, 3)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            GeometryReader { geometry in
                let size = min(geometry.size.height, geometry.size.width)
                ZStack {
                    RoundedRectangle(cornerRadius: 7)
                        .fill(primary)
                    RoundedRectangle(cornerRadius: size * 0.40)
                        .fill(secondary)
                        .frame(width: size * 0.92, height: size * 0.92)
                        .offset(x: size * 0.16, y: size * 0.12)
                    Circle()
                        .fill(accent)
                        .frame(width: size * 0.42, height: size * 0.42)
                        .offset(x: -size * 0.32, y: -size * 0.20)
                }
                .clipShape(RoundedRectangle(cornerRadius: 7))
            }
            .frame(maxWidth: 230, maxHeight: 95)
        }
        .padding(.horizontal, 19)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func token(_ key: String, fallback: Color) -> Color {
        ResultColors.fromHex(design.colors[key]) ?? fallback
    }

    private func line(_ color: Color, width: CGFloat, height: CGFloat = 3) -> some View {
        RoundedRectangle(cornerRadius: height / 3)
            .fill(color)
            .frame(width: width, height: height)
    }
}

private enum ResultColors {
    static let paper = Color(red: 1, green: 252 / 255, blue: 247 / 255)
    static let border = Color(red: 229 / 255, green: 217 / 255, blue: 204 / 255)
    static let ink = Color(red: 39 / 255, green: 29 / 255, blue: 28 / 255)
    static let body = Color(red: 101 / 255, green: 85 / 255, blue: 79 / 255)
    static let accent = Color(red: 142 / 255, green: 64 / 255, blue: 47 / 255)
    static let tint = Color(red: 249 / 255, green: 236 / 255, blue: 226 / 255)

    static func fromHex(_ source: String?) -> Color? {
        guard let source, source.hasPrefix("#") else { return nil }
        let digits = source.dropFirst()
        guard digits.count == 6, let rgb = UInt32(digits, radix: 16) else { return nil }
        return Color(
            red: Double((rgb >> 16) & 0xff) / 255,
            green: Double((rgb >> 8) & 0xff) / 255,
            blue: Double(rgb & 0xff) / 255
        )
    }
}
