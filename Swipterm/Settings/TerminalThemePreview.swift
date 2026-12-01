import Foundation
import GhosttyTheme
import SwiftUI

struct TerminalThemePalette: Equatable {
    var background: Color
    var foreground: Color
    var cursorColor: Color
    var cursorText: Color
    var selectionBackground: Color
    var selectionForeground: Color
    var ansi: [Int: Color]

    init(theme: GhosttyThemeDefinition) {
        let background = Self.parseHexColor(theme.background) ?? .black
        let foreground = Self.parseHexColor(theme.foreground) ?? .white
        self.background = background
        self.foreground = foreground
        cursorColor = theme.cursorColor.flatMap(Self.parseHexColor) ?? foreground
        cursorText = theme.cursorText.flatMap(Self.parseHexColor) ?? background
        selectionBackground = theme.selectionBackground.flatMap(Self.parseHexColor) ?? foreground.opacity(0.25)
        selectionForeground = theme.selectionForeground.flatMap(Self.parseHexColor) ?? foreground
        var parsedANSI: [Int: Color] = [:]
        for (index, rawColor) in theme.palette {
            if let color = Self.parseHexColor(rawColor) {
                parsedANSI[index] = color
            }
        }
        ansi = parsedANSI
    }

    private init(isDark: Bool) {
        let background: Color = isDark ? Color(.sRGB, red: 0.12, green: 0.12, blue: 0.12, opacity: 1) : .white
        let foreground: Color = isDark ? Color(.sRGB, red: 0.9, green: 0.9, blue: 0.9, opacity: 1) : .black
        self.background = background
        self.foreground = foreground
        cursorColor = foreground
        cursorText = background
        selectionBackground = foreground.opacity(0.25)
        selectionForeground = foreground
        ansi = [:]
    }

    static func resolve(
        themeName: String,
        customConfig: String,
        fallbackThemeName: String,
        isDark: Bool
    ) -> Self {
        if !themeName.isEmpty, let theme = GhosttyThemeCatalog.theme(named: themeName) {
            return Self(theme: theme)
        }
        var palette = GhosttyThemeCatalog.theme(named: fallbackThemeName).map(Self.init(theme:))
            ?? Self(isDark: isDark)
        guard themeName.isEmpty else {
            return palette
        }
        palette.applyCustomConfig(customConfig)
        return palette
    }

    func ansiColor(_ index: Int, fallback: Color? = nil) -> Color {
        ansi[index] ?? fallback ?? foreground
    }

    private mutating func applyCustomConfig(_ customConfig: String) {
        for rawLine in customConfig.split(separator: "\n") {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.hasPrefix("#"), let separator = line.firstIndex(of: "=") else { continue }
            let key = line[..<separator].trimmingCharacters(in: .whitespaces)
            let value = line[line.index(after: separator)...].trimmingCharacters(in: .whitespaces)
            guard !key.isEmpty, !value.isEmpty else { continue }
            switch key {
            case "theme":
                if let theme = GhosttyThemeCatalog.theme(named: value) {
                    self = Self(theme: theme)
                }
            case "background":
                if let color = Self.parseHexColor(value) {
                    background = color
                }
            case "foreground":
                if let color = Self.parseHexColor(value) {
                    foreground = color
                }
            case "cursor-color":
                if let color = Self.parseHexColor(value) {
                    cursorColor = color
                }
            case "cursor-text":
                if let color = Self.parseHexColor(value) {
                    cursorText = color
                }
            case "selection-background":
                if let color = Self.parseHexColor(value) {
                    selectionBackground = color
                }
            case "selection-foreground":
                if let color = Self.parseHexColor(value) {
                    selectionForeground = color
                }
            case "palette":
                if let eq = value.firstIndex(of: "=") {
                    let indexPart = value[..<eq].trimmingCharacters(in: .whitespaces)
                    let colorPart = value[value.index(after: eq)...].trimmingCharacters(in: .whitespaces)
                    if let index = Int(indexPart), let color = Self.parseHexColor(colorPart) {
                        ansi[index] = color
                    }
                }
            default:
                break
            }
        }
    }

    private static func parseHexColor(_ raw: String) -> Color? {
        var hex = raw.trimmingCharacters(in: .whitespaces)
        if hex.hasPrefix("#") {
            hex.removeFirst()
        }
        if hex.count == 3 {
            hex = hex.map { "\($0)\($0)" }.joined()
        }
        guard hex.count == 6, let value = UInt32(hex, radix: 16) else {
            return nil
        }
        let red = Double((value >> 16) & 0xFF) / 255.0
        let green = Double((value >> 8) & 0xFF) / 255.0
        let blue = Double(value & 0xFF) / 255.0
        return Color(.sRGB, red: red, green: green, blue: blue, opacity: 1)
    }
}

struct TerminalThemePreview: View {
    let palette: TerminalThemePalette
    var fontFamily: String = ""
    var fontSize: Double = 12

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(promptCommandLine)
                .lineLimit(1)
                .truncationMode(.tail)
            Text(gitStatusLine)
                .lineLimit(1)
                .truncationMode(.tail)
            Text(outputSelectionLine)
                .lineLimit(1)
                .truncationMode(.tail)
            Text(cursorPromptLine)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .font(previewFont)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.background)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
        }
        .accessibilityElement(children: .ignore)
    }

    private var previewFont: Font {
        let clampedSize = min(max(fontSize, 10), 15)
        if fontFamily.isEmpty {
            return .system(size: clampedSize, design: .monospaced)
        }
        return .custom(fontFamily, size: clampedSize)
    }

    private var promptCommandLine: AttributedString {
        styled("user@swipterm", foreground: palette.ansiColor(2))
            + styled(":", foreground: palette.foreground)
            + styled("~/app", foreground: palette.ansiColor(4))
            + styled(" (main)", foreground: palette.ansiColor(5))
            + styled("$ git status -s", foreground: palette.foreground)
    }

    private var gitStatusLine: AttributedString {
        styled(" M", foreground: palette.ansiColor(3))
            + styled(" main.swift  ", foreground: palette.foreground)
            + styled("??", foreground: palette.ansiColor(1))
            + styled(" theme.conf", foreground: palette.foreground)
    }

    private var outputSelectionLine: AttributedString {
        styled("✓", foreground: palette.ansiColor(10, fallback: palette.ansiColor(2)))
            + styled(" ready ", foreground: palette.ansiColor(6))
            + styled("0.4s  ", foreground: palette.ansiColor(8, fallback: palette.foreground.opacity(0.6)))
            + styled("selected", foreground: palette.selectionForeground, background: palette.selectionBackground)
    }

    private var cursorPromptLine: AttributedString {
        styled("user@swipterm", foreground: palette.ansiColor(2))
            + styled(":", foreground: palette.foreground)
            + styled("~/app", foreground: palette.ansiColor(4))
            + styled("$ ", foreground: palette.foreground)
            + styled(" ", foreground: palette.cursorText, background: palette.cursorColor)
    }

    private func styled(_ text: String, foreground: Color, background: Color? = nil) -> AttributedString {
        var attributed = AttributedString(text)
        attributed.foregroundColor = foreground
        if let background {
            attributed.backgroundColor = background
        }
        return attributed
    }
}
