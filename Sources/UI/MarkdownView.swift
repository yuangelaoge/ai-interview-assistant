import AppKit
import SwiftUI

struct MarkdownContentView: View {
    let text: String
    var fontSize: CGFloat = 13.5
    var isTeleprompter: Bool = false

    private enum Block: Identifiable {
        case heading(id: Int, level: Int, text: String)
        case bullet(id: Int, text: String)
        case numbered(id: Int, prefix: String, text: String)
        case code(id: Int, language: String, content: String)
        case paragraph(id: Int, text: String)

        var id: Int {
            switch self {
            case .heading(let id, _, _),
                 .bullet(let id, _),
                 .numbered(let id, _, _),
                 .code(let id, _, _),
                 .paragraph(let id, _):
                return id
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: isTeleprompter ? 7 : 8) {
            ForEach(parseBlocks(text)) { block in
                switch block {
                case .heading(_, let level, let content):
                    inlineMarkdownText(content, size: level <= 2 ? fontSize + 2 : fontSize + 0.8, weight: .bold)
                        .foregroundStyle(HUDTheme.accentMint)
                        .padding(.top, 3)

                case .bullet(_, let content):
                    HStack(alignment: .top, spacing: 7) {
                        Circle()
                            .fill(isTeleprompter ? HUDTheme.accentMint : HUDTheme.accentSky)
                            .frame(width: 5, height: 5)
                            .padding(.top, isTeleprompter ? 7 : 6)
                        inlineMarkdownText(content, size: fontSize, weight: isTeleprompter ? .medium : .regular)
                            .foregroundStyle(HUDTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                case .numbered(_, let prefix, let content):
                    HStack(alignment: .top, spacing: 6) {
                        Text(prefix)
                            .font(.system(size: fontSize - 0.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(HUDTheme.accentAmber)
                        inlineMarkdownText(content, size: fontSize, weight: .regular)
                            .foregroundStyle(HUDTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                case .code(_, let language, let code):
                    CodeBlockCard(language: language, code: code)

                case .paragraph(_, let content):
                    inlineMarkdownText(
                        content,
                        size: isTeleprompter ? fontSize + 1.2 : fontSize,
                        weight: isTeleprompter ? .semibold : .regular
                    )
                    .foregroundStyle(HUDTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func inlineMarkdownText(_ raw: String, size: CGFloat, weight: Font.Weight) -> Text {
        if let attr = try? AttributedString(
            markdown: raw,
            options: AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        ) {
            return Text(attr).font(.system(size: size, weight: weight))
        }
        return Text(raw).font(.system(size: size, weight: weight))
    }

    private func parseBlocks(_ source: String) -> [Block] {
        let lines = source.components(separatedBy: .newlines)
        var blocks: [Block] = []
        var idx = 0
        var blockId = 0

        while idx < lines.count {
            let raw = lines[idx]
            let trimmed = raw.trimmingCharacters(in: .whitespaces)

            if trimmed.isEmpty {
                idx += 1
                continue
            }

            if trimmed.hasPrefix("```") {
                let lang = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                idx += 1
                var codeLines: [String] = []
                while idx < lines.count && !lines[idx].trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                    codeLines.append(lines[idx])
                    idx += 1
                }
                if idx < lines.count { idx += 1 }
                blocks.append(.code(id: blockId, language: lang.isEmpty ? "code" : lang, content: codeLines.joined(separator: "\n")))
                blockId += 1
                continue
            }

            if trimmed.hasPrefix("### ") {
                blocks.append(.heading(id: blockId, level: 3, text: String(trimmed.dropFirst(4))))
                blockId += 1
                idx += 1
                continue
            }
            if trimmed.hasPrefix("## ") {
                blocks.append(.heading(id: blockId, level: 2, text: String(trimmed.dropFirst(3))))
                blockId += 1
                idx += 1
                continue
            }
            if trimmed.hasPrefix("# ") {
                blocks.append(.heading(id: blockId, level: 1, text: String(trimmed.dropFirst(2))))
                blockId += 1
                idx += 1
                continue
            }

            if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("• ") {
                blocks.append(.bullet(id: blockId, text: String(trimmed.dropFirst(2))))
                blockId += 1
                idx += 1
                continue
            }

            if let dotIdx = trimmed.firstIndex(of: "."),
               let num = Int(trimmed[..<dotIdx]), num > 0, num < 30 {
                let afterDot = trimmed.index(after: dotIdx)
                if afterDot < trimmed.endIndex, trimmed[afterDot] == " " {
                    let rest = String(trimmed[trimmed.index(after: afterDot)...])
                    blocks.append(.numbered(id: blockId, prefix: "\(num).", text: rest))
                    blockId += 1
                    idx += 1
                    continue
                }
            }

            blocks.append(.paragraph(id: blockId, text: trimmed))
            blockId += 1
            idx += 1
        }

        return blocks
    }
}

private struct CodeBlockCard: View {
    let language: String
    let code: String
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(language.uppercased())
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(HUDTheme.accentSky)
                Spacer()
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(code, forType: .string)
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        copied = false
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        Text(copied ? "已复制" : "复制代码")
                    }
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(copied ? HUDTheme.accentMint : HUDTheme.textSecondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.06))

            ScrollView(.horizontal, showsIndicators: false) {
                Text(code)
                    .font(.system(size: 12, weight: .regular, design: .monospaced))
                    .foregroundStyle(Color(red: 0.86, green: 0.94, blue: 0.98))
                    .padding(10)
                    .textSelection(.enabled)
            }
        }
        .background(Color.black.opacity(0.38), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(HUDTheme.borderHairline, lineWidth: 0.7))
    }
}
