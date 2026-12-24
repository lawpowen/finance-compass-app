import 'package:finance_app/src/core/settings/app_theme_style.dart';
import 'package:finance_app/src/core/theme/finance_theme.dart';
import 'package:finance_app/src/features/ai/ai_markdown_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pumpMarkdown(
  WidgetTester tester,
  String data, {
  AppThemeStyle theme = AppThemeStyle.monochrome,
  Size size = const Size(390, 844),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    theme: buildFinanceTheme(theme),
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: AiMarkdownView(data: data),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

List<TextSpan> _collectSpans(WidgetTester tester) {
  final spans = <TextSpan>[];
  void walk(InlineSpan span) {
    if (span is TextSpan) {
      spans.add(span);
      final children = span.children;
      if (children != null) {
        for (final child in children) {
          walk(child);
        }
      }
    }
  }

  for (final widget in tester.widgetList<Text>(find.byType(Text))) {
    if (widget.textSpan != null) {
      walk(widget.textSpan!);
    }
  }
  return spans;
}

void main() {
  testWidgets(
      'renders headings, inline formatting, lists, quotes, divider and code blocks',
      (tester) async {
    const md = '''
# 月度总览

## 关键指标

### 明细说明

本月支出 **MYR 49.73**，含 *餐饮*、***重点项***、~~已撤销~~、行内代码 `MYR`、转义 \\*星号\\*、变量 net_worth_myr 与算式 2 * 3 * 4。

- 餐饮：__MYR 30.00__
  - 早餐：MYR 12.00
- 交通：MYR 19.73

1. 信用卡账单
2. 贷款月供

> 提示：预算剩余 **MYR 150.27**。

---

```text
total = 49.73
```
''';

    await _pumpMarkdown(tester, md);

    expect(find.byType(SelectionArea), findsOneWidget);
    expect(find.byType(Divider), findsOneWidget);
    expect(find.text('月度总览'), findsOneWidget);
    expect(find.text('关键指标'), findsOneWidget);
    expect(find.text('明细说明'), findsOneWidget);
    expect(find.textContaining('MYR 49.73'), findsOneWidget);
    expect(find.textContaining('net_worth_myr'), findsOneWidget);
    expect(find.textContaining('2 * 3 * 4'), findsOneWidget);
    expect(find.textContaining('*星号*'), findsOneWidget);
    expect(find.text('•'), findsNWidgets(2));
    expect(find.text('◦'), findsOneWidget);
    expect(find.text('1.'), findsOneWidget);
    expect(find.text('2.'), findsOneWidget);
    expect(find.text('total = 49.73'), findsOneWidget);

    final spans = _collectSpans(tester);
    expect(
      spans.any((s) =>
          s.text == 'MYR 49.73' && s.style?.fontWeight == FontWeight.w700),
      isTrue,
    );
    expect(
      spans
          .any((s) => s.text == '餐饮' && s.style?.fontStyle == FontStyle.italic),
      isTrue,
    );
    expect(
      spans.any((s) =>
          s.text == '重点项' &&
          s.style?.fontWeight == FontWeight.w700 &&
          s.style?.fontStyle == FontStyle.italic),
      isTrue,
    );
    expect(
      spans.any((s) =>
          s.text == '已撤销' && s.style?.decoration == TextDecoration.lineThrough),
      isTrue,
    );
    expect(
      spans.any((s) => s.text == 'MYR' && s.style?.fontFamily == 'monospace'),
      isTrue,
    );
    expect(
      spans.any((s) =>
          s.text == 'MYR 30.00' && s.style?.fontWeight == FontWeight.w700),
      isTrue,
    );
    // Raw markdown delimiters should not appear around formatted tokens.
    expect(find.textContaining('**MYR 49.73**'), findsNothing);
    expect(find.textContaining('### 明细说明'), findsNothing);
  });

  testWidgets(
      'renders GFM pipe tables with alignment and horizontal scroll across themes at 360px',
      (tester) async {
    const tableMd = '''
| 分类 | 笔数 | 金额 (MYR) | 占总支出比例 | 备注 |
| :--- | :---: | ---: | ---: | :--- |
| **餐饮** | 12 | 820.50 | 41.2% | 含外卖\\|堂食 |
| 交通 | 6 | 195.00 | 9.8% | 地铁与加油 |
''';

    for (final theme in AppThemeStyle.selectableStyles) {
      await _pumpMarkdown(
        tester,
        tableMd,
        theme: theme,
        size: const Size(360, 740),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(Table), findsOneWidget);
      expect(find.text('分类'), findsOneWidget);
      expect(find.text('820.50'), findsOneWidget);
      expect(find.text('含外卖|堂食'), findsOneWidget);

      final table = tester.widget<Table>(find.byType(Table));
      expect(table.children.length, 3);
      // Verify right alignment on numeric column (index 2).
      final amountCell = tester.widget<Text>(find.text('820.50'));
      expect(amountCell.textAlign, TextAlign.right);
      final countCell = tester.widget<Text>(find.text('12'));
      expect(countCell.textAlign, TextAlign.center);
    }
  });

  testWidgets('handles streaming partial and unclosed markdown gracefully',
      (tester) async {
    const partial = '''
**正在计算中

| 分类 | 金额 |

```
partial code line''';

    await _pumpMarkdown(tester, partial);
    expect(tester.takeException(), isNull);
    expect(find.textContaining('**正在计算中'), findsOneWidget);
    expect(find.textContaining('| 分类 | 金额 |'), findsOneWidget);
    expect(find.text('partial code line'), findsOneWidget);
    expect(find.byType(Table), findsNothing);
  });

  testWidgets(
      'never renders clickable links, images or HTML as interactive elements',
      (tester) async {
    const unsafe =
        '请查看 [链接](https://example.invalid) 与 ![图片](https://example.invalid/a.png) 和 <script>alert(1)</script>。';

    await _pumpMarkdown(tester, unsafe);
    expect(tester.takeException(), isNull);
    expect(find.byType(Image), findsNothing);
    final spans = _collectSpans(tester);
    expect(spans.every((s) => s.recognizer == null), isTrue);
    expect(
        find.textContaining('[链接](https://example.invalid)'), findsOneWidget);
    expect(find.textContaining('<script>alert(1)</script>'), findsOneWidget);
  });
}
