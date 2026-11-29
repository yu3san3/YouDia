struct VerticalTextLayout {
    private static let ellipsis: Character = "…"

    let rowCount: Int
    let maxColumnCount: Int

    func columns(of text: String) -> [[Character]] {
        guard
            rowCount > 0,
            maxColumnCount > 0
        else { return [] }

        let lines = text.split(
            omittingEmptySubsequences: false,
            whereSeparator: \.isNewline
        )
        let linesWithoutTrailingEmptyLines = Array(
            lines.reversed().drop(while: \.isEmpty).reversed())
        let columns = linesWithoutTrailingEmptyLines.flatMap { line -> [[Character]] in
            let characters = Array(line)
            guard !characters.isEmpty else { return [[]] }

            return stride(
                from: 0,
                to: characters.count,
                by: rowCount
            ).map { start in
                Array(characters[start..<min(start + rowCount, characters.count)])
            }
        }
        guard columns.count > maxColumnCount else { return columns }

        var visibleColumns = Array(columns.prefix(maxColumnCount))
        var lastColumn = visibleColumns.removeLast()
        if lastColumn.count == rowCount {
            lastColumn.removeLast()
        }
        lastColumn.append(Self.ellipsis)
        return visibleColumns + [lastColumn]
    }
}
