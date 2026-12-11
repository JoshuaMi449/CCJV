import SwiftUI

private enum MarkdownColumnAlignment {
    case leading
    case center
    case trailing
}

private struct MarkdownBlock: Identifiable {
    enum Kind {
        case paragraph(String)
        case heading(Int, String)
        case code(String, String)
        case listItem(String, String, Int)
        case taskItem(String, Bool, Int)
        case quote(String)
        case table(headers: [String], alignments: [MarkdownColumnAlignment], rows: [[String]])
        case rule
    }

    let id: Int
    let kind: Kind
}

extension AttributedString {
    mutating func highlightOccurrences(of query: String?) {
        let q = query?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !q.isEmpty else { return }

        let plain = String(characters)
        var searchStart = plain.startIndex

        while searchStart < plain.endIndex,
              let range = plain.range(
                  of: q,
                  options: [.caseInsensitive, .diacriticInsensitive],
                  range: searchStart..<plain.endIndex
              ) {
            let lower = plain.distance(from: plain.startIndex, to: range.lowerBound)
            let upper = plain.distance(from: plain.startIndex, to: range.upperBound)
            let start = index(startIndex, offsetByCharacters: lower)
            let end = index(startIndex, offsetByCharacters: upper)

            self[start..<end].foregroundColor = Theme.accent
            self[start..<end].backgroundColor = Theme.searchHighlight
            self[start..<end].inlinePresentationIntent = .stronglyEmphasized

            if range.isEmpty { break }
            searchStart = range.upperBound
        }
    }
}

struct MarkdownMessageView: View {
    let text: String
    var highlightQuery: String?

    private var blocks: [MarkdownBlock] {
        MarkdownParser.parse(text)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(blocks) { block in
                blockView(block)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func blockView(_ block: MarkdownBlock) -> some View {
        switch block.kind {
        case .paragraph(let content):
            inlineText(content)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(Theme.textSoft)
                .lineSpacing(6)
                .textSelection(.enabled)

        case .heading(let level, let content):
            inlineText(content)
                .font(.system(
                    size: level == 1 ? 20 : level == 2 ? 16.5 : 14.5,
                    weight: .semibold
                ))
                .foregroundStyle(Theme.text)
                .padding(.top, level <= 2 ? 4 : 2)
                .textSelection(.enabled)

        case .code(let language, let code):
            CodeBlockView(language: language, code: code, highlightQuery: highlightQuery)

        case .listItem(let marker, let content, let indent):
            HStack(alignment: .top, spacing: 7) {
                Text(marker)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(minWidth: 12, alignment: .trailing)
                inlineText(content)
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundStyle(Theme.textSoft)
                    .lineSpacing(5.5)
                    .textSelection(.enabled)
            }
            .padding(.leading, CGFloat(indent) * 12)

        case .taskItem(let content, let checked, let indent):
            HStack(alignment: .top, spacing: 7) {
                Image(systemName: checked ? "checkmark.square.fill" : "square")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(checked ? Theme.accent : Theme.faint)
                    .padding(.top, 2)
                inlineText(content)
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundStyle(checked ? Theme.faint : Theme.textSoft)
                    .strikethrough(checked, color: Theme.faint)
                    .lineSpacing(5.5)
                    .textSelection(.enabled)
            }
            .padding(.leading, CGFloat(indent) * 12)

        case .quote(let content):
            HStack(alignment: .top, spacing: 10) {
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(Theme.accent.opacity(0.32))
                    .frame(width: 3)
                inlineText(content)
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundStyle(Theme.muted)
                    .lineSpacing(5.5)
                    .textSelection(.enabled)
            }
            .fixedSize(horizontal: false, vertical: true)

        case .table(let headers, let alignments, let rows):
            tableBlock(headers: headers, alignments: alignments, rows: rows)

        case .rule:
            Rectangle()
                .fill(Theme.divider)
                .frame(height: 1)
                .padding(.vertical, 3)
        }
    }

    private func tableBlock(
        headers: [String],
        alignments: [MarkdownColumnAlignment],
        rows: [[String]]
    ) -> some View {
        let columns = max(headers.count, 1)
        return Grid(alignment: .topLeading, horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                ForEach(0..<columns, id: \.self) { index in
                    tableCell(
                        headers[safe: index] ?? "",
                        alignment: alignments[safe: index] ?? .leading,
                        header: true,
                        last: index == columns - 1
                    )
                }
            }

            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                GridRow {
                    ForEach(0..<columns, id: \.self) { index in
                        tableCell(
                            row[safe: index] ?? "",
                            alignment: alignments[safe: index] ?? .leading,
                            header: false,
                            last: index == columns - 1
                        )
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Theme.divider, lineWidth: 1)
        }
    }

    private func tableCell(
        _ text: String,
        alignment: MarkdownColumnAlignment,
        header: Bool,
        last: Bool
    ) -> some View {
        inlineText(text)
            .font(.system(size: 12.2, weight: header ? .semibold : .regular))
            .foregroundStyle(header ? Theme.text : Theme.textSoft)
            .multilineTextAlignment(textAlignment(alignment))
            .lineSpacing(3)
            .frame(minWidth: 56, maxWidth: 340, alignment: frameAlignment(alignment))
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(header ? Theme.subtleFill : Color.clear)
            .overlay(alignment: .bottom) {
                Rectangle().fill(Theme.divider).frame(height: 1)
            }
            .overlay(alignment: .trailing) {
                if !last {
                    Rectangle().fill(Theme.divider).frame(width: 1)
                }
            }
    }

    private func textAlignment(_ alignment: MarkdownColumnAlignment) -> TextAlignment {
        switch alignment {
        case .leading: return .leading
        case .center: return .center
        case .trailing: return .trailing
        }
    }

    private func frameAlignment(_ alignment: MarkdownColumnAlignment) -> Alignment {
        switch alignment {
        case .leading: return .leading
        case .center: return .center
        case .trailing: return .trailing
        }
    }

    private func inlineText(_ string: String) -> Text {
        var attributed = (try? AttributedString(
            markdown: string,
            options: AttributedString.MarkdownParsingOptions(
                interpretedSyntax: .inlineOnlyPreservingWhitespace
            )
        )) ?? AttributedString(string)
        attributed.highlightOccurrences(of: highlightQuery)
        return Text(attributed)
    }
}

private struct CodeBlockView: View {
    let language: String
    let code: String
    var highlightQuery: String?
    @State private var expanded = false

    private var lineCount: Int {
        code.split(separator: "\n", omittingEmptySubsequences: false).count
    }

    private var firstLine: String {
        code.split(separator: "\n", omittingEmptySubsequences: false).first.map(String.init) ?? ""
    }

    private func highlighted(_ value: String) -> AttributedString {
        var attributed = AttributedString(value)
        attributed.highlightOccurrences(of: highlightQuery)
        return attributed
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.snappy(duration: 0.18)) { expanded.toggle() }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "chevron.left.forwardslash.chevron.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Theme.orange)
                    Text(language.isEmpty ? "CODE" : language.uppercased())
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Theme.textSoft)
                    Spacer()
                    Text("\(lineCount) 行")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(Theme.faint)
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(Theme.orange)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 9)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .focusable(false)

            if expanded {
                Rectangle().fill(Theme.stroke).frame(height: 1)
                ScrollView([.horizontal, .vertical], showsIndicators: true) {
                    Text(highlighted(code))
                        .font(.system(size: 11.5, weight: .regular, design: .monospaced))
                        .foregroundStyle(Theme.textSoft)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                }
                .frame(maxHeight: 380)
            } else {
                Text(highlighted(firstLine.isEmpty ? " " : firstLine))
                    .font(.system(size: 10.5, weight: .regular, design: .monospaced))
                    .foregroundStyle(Theme.faint)
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Theme.sunken)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(Theme.stroke, lineWidth: 1)
        )
    }
}

private enum MarkdownParser {
    static func parse(_ text: String) -> [MarkdownBlock] {
        let lines = text.components(separatedBy: "\n")
        var blocks: [MarkdownBlock] = []
        var paragraph: [String] = []
        var index = 0
        var blockID = 0

        func flushParagraph() {
            guard !paragraph.isEmpty else { return }
            let content = paragraph.joined(separator: "\n")
            blocks.append(MarkdownBlock(id: blockID, kind: .paragraph(content)))
            blockID += 1
            paragraph.removeAll()
        }

        while index < lines.count {
            let line = lines[index]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.hasPrefix("```") {
                flushParagraph()
                let language = String(trimmed.dropFirst(3))
                    .trimmingCharacters(in: .whitespaces)
                var code: [String] = []
                index += 1
                while index < lines.count {
                    let candidate = lines[index].trimmingCharacters(in: .whitespaces)
                    if candidate.hasPrefix("```") { break }
                    code.append(lines[index])
                    index += 1
                }
                if index < lines.count { index += 1 }
                blocks.append(MarkdownBlock(
                    id: blockID,
                    kind: .code(language, code.joined(separator: "\n"))
                ))
                blockID += 1
                continue
            }

            if trimmed.isEmpty {
                flushParagraph()
                index += 1
                continue
            }

            if trimmed.contains("|"),
               index + 1 < lines.count,
               isTableSeparator(lines[index + 1]) {
                flushParagraph()
                let headers = splitTableRow(line)
                let alignments = splitTableRow(lines[index + 1]).map(columnAlignment(for:))
                index += 2
                var rows: [[String]] = []
                while index < lines.count {
                    let rowLine = lines[index]
                    let rowTrimmed = rowLine.trimmingCharacters(in: .whitespaces)
                    guard !rowTrimmed.isEmpty,
                          rowTrimmed.contains("|"),
                          !rowTrimmed.hasPrefix("```") else { break }
                    rows.append(splitTableRow(rowLine))
                    index += 1
                }
                blocks.append(MarkdownBlock(
                    id: blockID,
                    kind: .table(headers: headers, alignments: alignments, rows: rows)
                ))
                blockID += 1
                continue
            }

            if trimmed == "---" || trimmed == "***" || trimmed == "___" {
                flushParagraph()
                blocks.append(MarkdownBlock(id: blockID, kind: .rule))
                blockID += 1
                index += 1
                continue
            }

            let hashes = trimmed.prefix { $0 == "#" }.count
            if hashes > 0, hashes <= 6 {
                let rest = trimmed.dropFirst(hashes)
                if rest.hasPrefix(" ") {
                    flushParagraph()
                    let content = rest.trimmingCharacters(in: .whitespaces)
                    blocks.append(MarkdownBlock(id: blockID, kind: .heading(hashes, content)))
                    blockID += 1
                    index += 1
                    continue
                }
            }

            let indent = (line.prefix { $0 == " " }.count) / 2
            let taskPrefixes = ["- [ ] ", "- [x] ", "- [X] ", "* [ ] ", "* [x] ", "* [X] "]
            if let taskPrefix = taskPrefixes.first(where: { trimmed.hasPrefix($0) }) {
                flushParagraph()
                let checked = taskPrefix.contains("[x]") || taskPrefix.contains("[X]")
                blocks.append(MarkdownBlock(
                    id: blockID,
                    kind: .taskItem(
                        String(trimmed.dropFirst(taskPrefix.count)),
                        checked,
                        indent
                    )
                ))
                blockID += 1
                index += 1
                continue
            }

            if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("+ ") {
                flushParagraph()
                blocks.append(MarkdownBlock(
                    id: blockID,
                    kind: .listItem("•", String(trimmed.dropFirst(2)), indent)
                ))
                blockID += 1
                index += 1
                continue
            }

            if let dot = trimmed.firstIndex(of: "."),
               let number = Int(trimmed[..<dot]),
               trimmed[trimmed.index(after: dot)...].hasPrefix(" ") {
                flushParagraph()
                let content = String(trimmed[trimmed.index(after: dot)...])
                    .trimmingCharacters(in: .whitespaces)
                blocks.append(MarkdownBlock(
                    id: blockID,
                    kind: .listItem("\(number).", content, indent)
                ))
                blockID += 1
                index += 1
                continue
            }

            if trimmed.hasPrefix(">") {
                flushParagraph()
                var quoteLines: [String] = []
                while index < lines.count {
                    let candidate = lines[index].trimmingCharacters(in: .whitespaces)
                    guard candidate.hasPrefix(">") else { break }
                    var content = String(candidate.dropFirst())
                    if content.hasPrefix(" ") { content.removeFirst() }
                    quoteLines.append(content)
                    index += 1
                }
                blocks.append(MarkdownBlock(
                    id: blockID,
                    kind: .quote(quoteLines.joined(separator: "\n"))
                ))
                blockID += 1
                continue
            }

            paragraph.append(line)
            index += 1
        }

        flushParagraph()
        return blocks
    }

    private static func isTableSeparator(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.contains("|") else { return false }
        let cells = splitTableRow(trimmed)
        guard !cells.isEmpty else { return false }
        return cells.allSatisfy { cell in
            let value = cell.trimmingCharacters(in: .whitespaces)
            guard !value.isEmpty else { return false }
            let stripped = value.replacingOccurrences(of: ":", with: "")
            return stripped.count >= 3 && stripped.allSatisfy { $0 == "-" }
        }
    }

    private static func splitTableRow(_ line: String) -> [String] {
        let escape = "\u{0001}"
        var text = line
            .replacingOccurrences(of: "\\|", with: escape)
            .trimmingCharacters(in: .whitespaces)
        if text.hasPrefix("|") { text.removeFirst() }
        if text.hasSuffix("|") { text.removeLast() }
        return text
            .components(separatedBy: "|")
            .map {
                $0.replacingOccurrences(of: escape, with: "|")
                    .trimmingCharacters(in: .whitespaces)
            }
    }

    private static func columnAlignment(for cell: String) -> MarkdownColumnAlignment {
        let value = cell.trimmingCharacters(in: .whitespaces)
        let left = value.hasPrefix(":")
        let right = value.hasSuffix(":")
        if left && right { return .center }
        if right { return .trailing }
        return .leading
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
