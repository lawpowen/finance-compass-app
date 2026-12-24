import 'package:flutter/material.dart';

import '../../core/theme/finance_theme.dart';

/// Renders safe, streaming-resilient Markdown for AI Finance Assistant replies.
///
/// Supports headings, paragraphs, bold/italic/strikethrough/inline code,
/// unordered/ordered lists (with nesting), blockquotes, horizontal rules,
/// fenced code blocks, and GFM pipe tables.
///
/// By design, raw HTML, images, and clickable links are never parsed or rendered
/// as interactive elements.
class AiMarkdownView extends StatelessWidget {
  const AiMarkdownView({super.key, required this.data});

  final String data;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final baseStyle = (Theme.of(context).textTheme.bodyMedium ??
            const TextStyle(fontSize: 14))
        .copyWith(color: palette.textPrimary, height: 1.55);
    final blocks = _parseBlocks(data);
    if (blocks.isEmpty) {
      return SelectionArea(
        child: Text(data, style: baseStyle),
      );
    }
    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < blocks.length; i++)
            _buildBlock(
              context,
              blocks[i],
              baseStyle,
              palette,
              isFirst: i == 0,
              isLast: i == blocks.length - 1,
            ),
        ],
      ),
    );
  }

  Widget _buildBlock(
    BuildContext context,
    _MdBlock block,
    TextStyle baseStyle,
    FinanceThemePalette palette, {
    required bool isFirst,
    required bool isLast,
  }) {
    final bottomGap = isLast ? 0.0 : 8.0;
    return switch (block) {
      _MdHeadingBlock(:final level, :final text) => Padding(
          padding: EdgeInsets.only(
            top: isFirst ? 0 : (level <= 2 ? 10 : 8),
            bottom: isLast ? 0 : (level <= 2 ? 4 : 3),
          ),
          child: Text.rich(
            TextSpan(
              children: _buildInlineSpans(
                text,
                baseStyle.copyWith(
                  fontSize: switch (level) {
                    1 => 18,
                    2 => 16.5,
                    _ => 15,
                  },
                  fontWeight: FontWeight.w700,
                  height: level <= 2 ? 1.35 : 1.4,
                ),
                palette,
              ),
            ),
          ),
        ),
      _MdDividerBlock() => Padding(
          padding: EdgeInsets.only(bottom: isLast ? 0 : 4),
          child: Divider(height: 16, thickness: 1, color: palette.border),
        ),
      _MdCodeBlock(:final code) => Padding(
          padding: EdgeInsets.only(bottom: bottomGap),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: palette.surfaceAlt,
              border: Border.all(color: palette.border),
              borderRadius: BorderRadius.circular(8),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Text(
                code,
                style: baseStyle.copyWith(
                  fontFamily: 'monospace',
                  fontFamilyFallback: const ['Consolas', 'Courier New'],
                  fontSize: (baseStyle.fontSize ?? 14) - 1,
                  height: 1.45,
                ),
              ),
            ),
          ),
        ),
      _MdQuoteBlock(:final children) => Padding(
          padding: EdgeInsets.only(bottom: bottomGap),
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
            decoration: BoxDecoration(
              color: palette.surfaceAlt.withValues(alpha: 0.65),
              border: Border(
                left: BorderSide(
                  color: palette.accent.withValues(alpha: 0.55),
                  width: 3,
                ),
              ),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < children.length; i++)
                  _buildBlock(
                    context,
                    children[i],
                    baseStyle.copyWith(color: palette.textMuted),
                    palette,
                    isFirst: i == 0,
                    isLast: i == children.length - 1,
                  ),
              ],
            ),
          ),
        ),
      _MdListBlock(:final items) => Padding(
          padding: EdgeInsets.only(bottom: bottomGap),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < items.length; i++)
                Padding(
                  padding: EdgeInsets.only(
                    left: items[i].indentLevel * 14.0,
                    bottom: i == items.length - 1 ? 0 : 4,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        items[i].marker,
                        style: baseStyle.copyWith(
                          color: palette.textMuted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: _buildInlineSpans(
                              items[i].text,
                              baseStyle,
                              palette,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      _MdTableBlock(:final headers, :final alignments, :final rows) => Padding(
          padding: EdgeInsets.only(bottom: bottomGap),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: palette.border),
                borderRadius: BorderRadius.circular(8),
              ),
              clipBehavior: Clip.antiAlias,
              child: Table(
                defaultColumnWidth: const IntrinsicColumnWidth(),
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                border: TableBorder.symmetric(
                  inside: BorderSide(color: palette.border, width: 0.5),
                ),
                children: [
                  TableRow(
                    decoration: BoxDecoration(color: palette.surfaceAlt),
                    children: [
                      for (var col = 0; col < headers.length; col++)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          child: Text.rich(
                            TextSpan(
                              children: _buildInlineSpans(
                                headers[col],
                                baseStyle.copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                                palette,
                              ),
                            ),
                            textAlign: alignments[col],
                          ),
                        ),
                    ],
                  ),
                  for (final row in rows)
                    TableRow(
                      children: [
                        for (var col = 0; col < headers.length; col++)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            child: Text.rich(
                              TextSpan(
                                children: _buildInlineSpans(
                                  col < row.length ? row[col] : '',
                                  baseStyle.copyWith(
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                  palette,
                                ),
                              ),
                              textAlign: alignments[col],
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      _MdParagraphBlock(:final text) => Padding(
          padding: EdgeInsets.only(bottom: bottomGap),
          child: Text.rich(
            TextSpan(
              children: _buildInlineSpans(text, baseStyle, palette),
            ),
          ),
        ),
    };
  }
}

sealed class _MdBlock {
  const _MdBlock();
}

final class _MdHeadingBlock extends _MdBlock {
  const _MdHeadingBlock(this.level, this.text);
  final int level;
  final String text;
}

final class _MdDividerBlock extends _MdBlock {
  const _MdDividerBlock();
}

final class _MdCodeBlock extends _MdBlock {
  const _MdCodeBlock(this.code);
  final String code;
}

final class _MdQuoteBlock extends _MdBlock {
  const _MdQuoteBlock(this.children);
  final List<_MdBlock> children;
}

final class _MdListItem {
  const _MdListItem({
    required this.indentLevel,
    required this.marker,
    required this.text,
  });
  final int indentLevel;
  final String marker;
  final String text;
}

final class _MdListBlock extends _MdBlock {
  const _MdListBlock(this.items);
  final List<_MdListItem> items;
}

final class _MdTableBlock extends _MdBlock {
  const _MdTableBlock({
    required this.headers,
    required this.alignments,
    required this.rows,
  });
  final List<String> headers;
  final List<TextAlign> alignments;
  final List<List<String>> rows;
}

final class _MdParagraphBlock extends _MdBlock {
  const _MdParagraphBlock(this.text);
  final String text;
}

final _headingRe = RegExp(r'^(#{1,6})\s+(.+?)\s*#*$');
final _dividerRe = RegExp(r'^([-*_])(?:\s*\1){2,}$');
final _tableDelimiterRe =
    RegExp(r'^\s*\|?\s*:?-{3,}:?(?:\s*\|\s*:?-{3,}:?)*\s*\|?\s*$');
final _unorderedItemRe = RegExp(r'^(\s*)[-*+]\s+(.*)$');
final _orderedItemRe = RegExp(r'^(\s*)(\d+)\.\s+(.*)$');
final _quoteLineRe = RegExp(r'^\s*>\s?(.*)$');
final _fenceOpenRe = RegExp(r'^\s*(`{3,})');

List<_MdBlock> _parseBlocks(String raw, {int depth = 0}) {
  final normalized = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final lines = normalized.split('\n');
  final blocks = <_MdBlock>[];
  var i = 0;

  while (i < lines.length) {
    final line = lines[i];
    final trimmed = line.trim();

    if (trimmed.isEmpty) {
      i++;
      continue;
    }

    // 1. Fenced code block (closed or unclosed mid-stream).
    final fenceMatch = _fenceOpenRe.firstMatch(line);
    if (fenceMatch != null) {
      final fence = fenceMatch.group(1)!;
      final codeLines = <String>[];
      i++;
      while (i < lines.length) {
        final currentTrimmed = lines[i].trim();
        if (currentTrimmed.startsWith(fence) &&
            currentTrimmed.replaceAll('`', '').isEmpty) {
          i++;
          break;
        }
        codeLines.add(lines[i]);
        i++;
      }
      blocks.add(_MdCodeBlock(codeLines.join('\n')));
      continue;
    }

    // 2. ATX Heading.
    final headingMatch = _headingRe.firstMatch(trimmed);
    if (headingMatch != null) {
      blocks.add(_MdHeadingBlock(
        headingMatch.group(1)!.length,
        headingMatch.group(2)!.trim(),
      ));
      i++;
      continue;
    }

    // 3. Horizontal rule.
    if (_dividerRe.hasMatch(trimmed)) {
      blocks.add(const _MdDividerBlock());
      i++;
      continue;
    }

    // 4. GFM Pipe Table (requires header + delimiter row).
    if (i + 1 < lines.length && _isTableStart(line, lines[i + 1])) {
      final headers = _splitTableRow(line);
      final alignments = _parseAlignments(lines[i + 1], headers.length);
      i += 2;
      final rows = <List<String>>[];
      while (i < lines.length) {
        final rowLine = lines[i];
        if (rowLine.trim().isEmpty || !rowLine.contains('|')) break;
        rows.add(_normalizeRow(_splitTableRow(rowLine), headers.length));
        i++;
      }
      blocks.add(_MdTableBlock(
        headers: headers,
        alignments: alignments,
        rows: rows,
      ));
      continue;
    }

    // 5. Blockquote (recursion capped at depth 3).
    if (_quoteLineRe.hasMatch(line)) {
      final quoteLines = <String>[];
      while (i < lines.length) {
        final qm = _quoteLineRe.firstMatch(lines[i]);
        if (qm == null) break;
        quoteLines.add(qm.group(1)!);
        i++;
      }
      final innerText = quoteLines.join('\n');
      final children = depth < 3
          ? _parseBlocks(innerText, depth: depth + 1)
          : [_MdParagraphBlock(innerText)];
      blocks.add(_MdQuoteBlock(
        children.isEmpty ? [const _MdParagraphBlock('')] : children,
      ));
      continue;
    }

    // 6. Unordered or ordered list.
    if (_isListLine(line)) {
      final items = <_MdListItem>[];
      while (i < lines.length) {
        final current = lines[i];
        final uMatch = _unorderedItemRe.firstMatch(current);
        final oMatch =
            uMatch == null ? _orderedItemRe.firstMatch(current) : null;
        if (uMatch != null) {
          final indent = (uMatch.group(1)!.length ~/ 2).clamp(0, 3);
          items.add(_MdListItem(
            indentLevel: indent,
            marker: indent == 0 ? '•' : '◦',
            text: uMatch.group(2)!.trimRight(),
          ));
          i++;
        } else if (oMatch != null) {
          final indent = (oMatch.group(1)!.length ~/ 2).clamp(0, 3);
          items.add(_MdListItem(
            indentLevel: indent,
            marker: '${oMatch.group(2)!}.',
            text: oMatch.group(3)!.trimRight(),
          ));
          i++;
        } else if (current.trim().isNotEmpty &&
            current.startsWith('  ') &&
            items.isNotEmpty &&
            !_startsSpecialBlock(lines, i)) {
          final last = items.removeLast();
          items.add(_MdListItem(
            indentLevel: last.indentLevel,
            marker: last.marker,
            text: '${last.text}\n${current.trim()}',
          ));
          i++;
        } else {
          break;
        }
      }
      blocks.add(_MdListBlock(items));
      continue;
    }

    // 7. Paragraph (preserves single newlines between consecutive plain lines).
    final paraLines = <String>[line.trimRight()];
    i++;
    while (i < lines.length) {
      final next = lines[i];
      if (next.trim().isEmpty || _startsSpecialBlock(lines, i)) break;
      paraLines.add(next.trimRight());
      i++;
    }
    blocks.add(_MdParagraphBlock(paraLines.join('\n')));
  }

  return blocks;
}

bool _isListLine(String line) =>
    _unorderedItemRe.hasMatch(line) || _orderedItemRe.hasMatch(line);

bool _isTableStart(String headerLine, String delimiterLine) {
  if (!headerLine.contains('|')) return false;
  if (!_tableDelimiterRe.hasMatch(delimiterLine)) return false;
  final delimiterTrimmed = delimiterLine.trim();
  if (!delimiterTrimmed.contains('|') &&
      !(delimiterTrimmed.startsWith('|') && delimiterTrimmed.endsWith('|'))) {
    return false;
  }
  final headerCells = _splitTableRow(headerLine);
  final delimCells = _splitTableRow(delimiterLine);
  return headerCells.isNotEmpty &&
      delimCells.isNotEmpty &&
      (headerCells.length >= 2 ||
          (headerLine.trim().startsWith('|') &&
              headerLine.trim().endsWith('|')));
}

bool _startsSpecialBlock(List<String> lines, int index) {
  final line = lines[index];
  final trimmed = line.trim();
  if (_fenceOpenRe.hasMatch(line)) return true;
  if (_headingRe.hasMatch(trimmed)) return true;
  if (_dividerRe.hasMatch(trimmed)) return true;
  if (_quoteLineRe.hasMatch(line)) return true;
  if (_isListLine(line)) return true;
  if (index + 1 < lines.length && _isTableStart(line, lines[index + 1])) {
    return true;
  }
  return false;
}

List<String> _splitTableRow(String line) {
  var s = line.trim();
  if (s.startsWith('|')) s = s.substring(1);
  if (s.endsWith('|') && !s.endsWith(r'\|')) {
    s = s.substring(0, s.length - 1);
  }
  final cells = <String>[];
  final buf = StringBuffer();
  var escaped = false;
  for (var i = 0; i < s.length; i++) {
    final ch = s[i];
    if (escaped) {
      buf.write(ch);
      escaped = false;
    } else if (ch == r'\' && i + 1 < s.length && s[i + 1] == '|') {
      escaped = true;
    } else if (ch == '|') {
      cells.add(buf.toString().trim());
      buf.clear();
    } else {
      buf.write(ch);
    }
  }
  cells.add(buf.toString().trim());
  return cells;
}

List<TextAlign> _parseAlignments(String delimiterLine, int columnCount) {
  final cells = _splitTableRow(delimiterLine);
  return List<TextAlign>.generate(columnCount, (idx) {
    if (idx >= cells.length) return TextAlign.left;
    final token = cells[idx].trim();
    final left = token.startsWith(':');
    final right = token.endsWith(':');
    if (left && right) return TextAlign.center;
    if (right) return TextAlign.right;
    return TextAlign.left;
  });
}

List<String> _normalizeRow(List<String> cells, int columnCount) {
  if (cells.length == columnCount) return cells;
  if (cells.length < columnCount) {
    return [...cells, ...List.filled(columnCount - cells.length, '')];
  }
  return cells.sublist(0, columnCount);
}

const _escapableChars = r'\*_`~#|[]';

bool _isAsciiAlnum(int codeUnit) =>
    (codeUnit >= 0x30 && codeUnit <= 0x39) ||
    (codeUnit >= 0x41 && codeUnit <= 0x5A) ||
    (codeUnit >= 0x61 && codeUnit <= 0x7A);

bool _hasWordBoundaryBefore(String text, int index) =>
    index == 0 || !_isAsciiAlnum(text.codeUnitAt(index - 1));

bool _hasWordBoundaryAfter(String text, int indexAfter) =>
    indexAfter >= text.length || !_isAsciiAlnum(text.codeUnitAt(indexAfter));

int _findClosing(
  String text,
  String marker,
  int from, {
  bool requireWordBoundaryAfter = false,
  bool disallowLeadingTrailingSpace = false,
}) {
  var pos = from;
  while (pos <= text.length - marker.length) {
    final idx = text.indexOf(marker, pos);
    if (idx < 0) return -1;
    // Skip escaped marker.
    var backslashes = 0;
    var k = idx - 1;
    while (k >= from && text[k] == r'\') {
      backslashes++;
      k--;
    }
    if (backslashes.isOdd) {
      pos = idx + 1;
      continue;
    }
    if (idx > from) {
      if (disallowLeadingTrailingSpace && text[idx - 1].trim().isEmpty) {
        pos = idx + 1;
        continue;
      }
      if (!requireWordBoundaryAfter ||
          _hasWordBoundaryAfter(text, idx + marker.length)) {
        return idx;
      }
    }
    pos = idx + 1;
  }
  return -1;
}

List<InlineSpan> _buildInlineSpans(
  String text,
  TextStyle baseStyle,
  FinanceThemePalette palette, {
  int depth = 0,
}) {
  if (text.isEmpty || depth >= 4) {
    return [TextSpan(text: text, style: baseStyle)];
  }
  final spans = <InlineSpan>[];
  final plain = StringBuffer();

  void flushPlain() {
    if (plain.isNotEmpty) {
      spans.add(TextSpan(text: plain.toString(), style: baseStyle));
      plain.clear();
    }
  }

  var i = 0;
  while (i < text.length) {
    final ch = text[i];

    // 1. Backslash escape.
    if (ch == r'\' &&
        i + 1 < text.length &&
        _escapableChars.contains(text[i + 1])) {
      plain.write(text[i + 1]);
      i += 2;
      continue;
    }

    // 2. Inline code `...`.
    if (ch == '`') {
      final close = text.indexOf('`', i + 1);
      if (close > i + 1) {
        flushPlain();
        spans.add(TextSpan(
          text: text.substring(i + 1, close),
          style: baseStyle.copyWith(
            fontFamily: 'monospace',
            fontFamilyFallback: const ['Consolas', 'Courier New'],
            fontSize: (baseStyle.fontSize ?? 14) - 1,
            backgroundColor: palette.surfaceAlt,
          ),
        ));
        i = close + 1;
        continue;
      }
    }

    // 3. Bold + Italic ***...***.
    if (text.startsWith('***', i)) {
      final close = _findClosing(text, '***', i + 3);
      if (close > i + 3) {
        flushPlain();
        spans.addAll(_buildInlineSpans(
          text.substring(i + 3, close),
          baseStyle.copyWith(
            fontWeight: FontWeight.w700,
            fontStyle: FontStyle.italic,
          ),
          palette,
          depth: depth + 1,
        ));
        i = close + 3;
        continue;
      }
    }

    // 4. Bold **...**.
    if (text.startsWith('**', i)) {
      final close = _findClosing(text, '**', i + 2);
      if (close > i + 2) {
        flushPlain();
        spans.addAll(_buildInlineSpans(
          text.substring(i + 2, close),
          baseStyle.copyWith(fontWeight: FontWeight.w700),
          palette,
          depth: depth + 1,
        ));
        i = close + 2;
        continue;
      }
    }

    // 5. Bold __...__ (word-bounded so foo__bar stays literal).
    if (text.startsWith('__', i) && _hasWordBoundaryBefore(text, i)) {
      final close = _findClosing(
        text,
        '__',
        i + 2,
        requireWordBoundaryAfter: true,
      );
      if (close > i + 2) {
        flushPlain();
        spans.addAll(_buildInlineSpans(
          text.substring(i + 2, close),
          baseStyle.copyWith(fontWeight: FontWeight.w700),
          palette,
          depth: depth + 1,
        ));
        i = close + 2;
        continue;
      }
    }

    // 6. Strikethrough ~~...~~.
    if (text.startsWith('~~', i)) {
      final close = _findClosing(text, '~~', i + 2);
      if (close > i + 2) {
        flushPlain();
        spans.addAll(_buildInlineSpans(
          text.substring(i + 2, close),
          baseStyle.copyWith(
            decoration: TextDecoration.lineThrough,
            color: palette.textMuted,
          ),
          palette,
          depth: depth + 1,
        ));
        i = close + 2;
        continue;
      }
    }

    // 7. Italic *...* (non-space edges so arithmetic "2 * 3 * 4" stays literal).
    if (ch == '*' &&
        !text.startsWith('**', i) &&
        i + 1 < text.length &&
        text[i + 1].trim().isNotEmpty) {
      final close = _findClosing(
        text,
        '*',
        i + 1,
        disallowLeadingTrailingSpace: true,
      );
      if (close > i + 1) {
        flushPlain();
        spans.addAll(_buildInlineSpans(
          text.substring(i + 1, close),
          baseStyle.copyWith(fontStyle: FontStyle.italic),
          palette,
          depth: depth + 1,
        ));
        i = close + 1;
        continue;
      }
    }

    // 8. Italic _..._ (word-bounded so snake_case like net_worth_myr stays literal).
    if (ch == '_' &&
        !text.startsWith('__', i) &&
        _hasWordBoundaryBefore(text, i) &&
        i + 1 < text.length &&
        text[i + 1].trim().isNotEmpty) {
      final close = _findClosing(
        text,
        '_',
        i + 1,
        requireWordBoundaryAfter: true,
        disallowLeadingTrailingSpace: true,
      );
      if (close > i + 1) {
        flushPlain();
        spans.addAll(_buildInlineSpans(
          text.substring(i + 1, close),
          baseStyle.copyWith(fontStyle: FontStyle.italic),
          palette,
          depth: depth + 1,
        ));
        i = close + 1;
        continue;
      }
    }

    plain.write(ch);
    i++;
  }

  flushPlain();
  return spans;
}
