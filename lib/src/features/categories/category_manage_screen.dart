import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/finance_repository.dart';
import '../../core/models/category.dart';
import '../../core/providers/mutations/category_mutations.dart';
import '../../core/providers/repository_provider.dart';
import '../../core/theme/finance_theme.dart';
import '../shared/category_icons.dart';
import '../shared/compass_ui.dart';
import 'category_form_dialog.dart';

class CategoryManageScreen extends ConsumerStatefulWidget {
  const CategoryManageScreen({super.key, required this.repository});

  final FinanceRepository repository;

  @override
  ConsumerState<CategoryManageScreen> createState() =>
      _CategoryManageScreenState();
}

class _CategoryManageScreenState extends ConsumerState<CategoryManageScreen> {
  final searchController = TextEditingController();
  CategoryType? selectedType;

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final repository =
        ref.watch(financeRepositoryProvider).valueOrNull ?? widget.repository;
    final real = repository.sortedCategories();
    final query = searchController.text.trim().toLowerCase();
    final categories = real.where((item) {
      final typeMatch = selectedType == null || item.type == selectedType;
      final queryMatch =
          query.isEmpty || item.name.toLowerCase().contains(query);
      return typeMatch && queryMatch;
    }).toList();
    final expense =
        categories.where((item) => item.type == CategoryType.expense).toList();
    final income =
        categories.where((item) => item.type == CategoryType.income).toList();
    final investment = categories
        .where((item) => item.type == CategoryType.investment)
        .toList();
    final transfer =
        categories.where((item) => item.type == CategoryType.transfer).toList();

    final hasNoResults = categories.isEmpty;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CompassBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: compassSubpageMaxWidth),
              child: Stack(
                children: [
                  ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                    children: [
                      CompassPageHeader(
                        leading: const CompassBackButton(),
                        title: '类别管理',
                        subtitle: '共 ${real.length} 个类别 · 支持子类别层级与 28 款图标',
                      ),
                      const SizedBox(height: 14),
                      _TypeTabBar(
                        selected: selectedType,
                        counts: {
                          null: real.length,
                          CategoryType.expense: real
                              .where((item) => item.type == CategoryType.expense)
                              .length,
                          CategoryType.income: real
                              .where((item) => item.type == CategoryType.income)
                              .length,
                          CategoryType.investment: real
                              .where(
                                  (item) => item.type == CategoryType.investment)
                              .length,
                          CategoryType.transfer: real
                              .where(
                                  (item) => item.type == CategoryType.transfer)
                              .length,
                        },
                        onChanged: (value) =>
                            setState(() => selectedType = value),
                      ),
                      const SizedBox(height: 12),
                      CompassCard(
                        radius: compassCompactCardRadius,
                        padding: const EdgeInsets.symmetric(
                          horizontal: compassSpace12,
                          vertical: compassSpace4,
                        ),
                        child: TextField(
                          controller: searchController,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            filled: false,
                            fillColor: Colors.transparent,
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              color: palette.textMuted,
                              size: 20,
                            ),
                            suffixIcon: searchController.text.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: '清空搜索',
                                    icon: const Icon(Icons.close_rounded,
                                        size: 18),
                                    onPressed: () {
                                      searchController.clear();
                                      setState(() {});
                                    },
                                  ),
                            hintText: '搜索类别',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (hasNoResults)
                        CompassEmptyState(
                          icon: Icons.category_outlined,
                          title: query.isEmpty ? '当前分组暂无类别' : '未找到匹配的类别',
                          subtitle: query.isEmpty
                              ? '点右下角加号新建类别，便于更精细地统计收支与预算。'
                              : '换个关键词试试，或清空搜索条件查看全部类别。',
                          action: query.isEmpty
                              ? CompassPrimaryButton(
                                  label: '新建类别',
                                  icon: Icons.add_rounded,
                                  height: 44,
                                  onPressed: () => _showCategoryDialog(context),
                                )
                              : CompassPrimaryButton(
                                  label: '清空搜索',
                                  outlined: true,
                                  height: 44,
                                  onPressed: () {
                                    searchController.clear();
                                    setState(() {});
                                  },
                                ),
                        )
                      else ...[
                        if (selectedType == null ||
                            selectedType == CategoryType.expense)
                          _CategorySection(
                            title: '支出',
                            count: expense.length,
                            color: palette.expense,
                            rows: _buildHierarchicalRows(
                              expense,
                              repository,
                              fallbackColor: palette.expense,
                            ),
                            onEdit: (row) {
                              if (row.source != null) {
                                _showCategoryDialog(context, row.source!);
                              }
                            },
                          ),
                        if (selectedType == null ||
                            selectedType == CategoryType.income)
                          _CategorySection(
                            title: '收入',
                            count: income.length,
                            color: palette.income,
                            rows: _buildHierarchicalRows(
                              income,
                              repository,
                              fallbackColor: palette.income,
                            ),
                            onEdit: (row) {
                              if (row.source != null) {
                                _showCategoryDialog(context, row.source!);
                              }
                            },
                          ),
                        if (selectedType == null ||
                            selectedType == CategoryType.investment)
                          _CategorySection(
                            title: '投资',
                            count: investment.length,
                            color: palette.seed,
                            rows: _buildHierarchicalRows(
                              investment,
                              repository,
                              fallbackColor: palette.seed,
                            ),
                            onEdit: (row) {
                              if (row.source != null) {
                                _showCategoryDialog(context, row.source!);
                              }
                            },
                          ),
                        if (selectedType == null ||
                            selectedType == CategoryType.transfer)
                          _CategorySection(
                            title: '转账',
                            count: transfer.length,
                            color: palette.seed,
                            rows: _buildHierarchicalRows(
                              transfer,
                              repository,
                              fallbackColor: palette.seed,
                            ),
                            onEdit: (row) {
                              if (row.source != null) {
                                _showCategoryDialog(context, row.source!);
                              }
                            },
                          ),
                      ],
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          '有子类别或关联记录的类别不可删除',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                  Positioned(
                    right: 18,
                    bottom: 18,
                    child: CompassActionBubble(
                      heroTag: 'category_add',
                      icon: Icons.add_rounded,
                      color: palette.resolvedPrimaryAction,
                      onPressed: () => _showCategoryDialog(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showCategoryDialog(BuildContext context,
      [Category? category]) async {
    final repository =
        ref.read(financeRepositoryProvider).valueOrNull ?? widget.repository;
    final typeLocked =
        category != null && !await repository.canDeleteCategory(category.id);
    if (!context.mounted) return;
    final result = await showDialog<CategoryFormResult>(
      context: context,
      builder: (_) => CategoryFormDialog(
        categories: repository.sortedCategories(),
        initialCategory: category,
        typeLocked: typeLocked,
      ),
    );
    if (result == null || !mounted) return;
    final mutations = ref.read(categoryMutationsProvider.notifier);
    try {
      if (result.isEdit) {
        await mutations.updateCategory(result.category);
      } else {
        await mutations.addCategory(result.category);
      }
    } on ArgumentError catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${error.message}')),
        );
      }
    }
  }
}

class _TypeTabBar extends StatelessWidget {
  const _TypeTabBar({
    required this.selected,
    required this.counts,
    required this.onChanged,
  });
  final CategoryType? selected;
  final Map<CategoryType?, int> counts;
  final ValueChanged<CategoryType?> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final isLiquidGlass = palette.glassHighlightColor != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeBg = palette.resolvedPrimaryAction;
    final activeFg = financeForegroundOn(activeBg);
    const values = <CategoryType?>[
      null,
      CategoryType.expense,
      CategoryType.income,
      CategoryType.investment,
      CategoryType.transfer,
    ];
    const labels = ['全部', '支出', '收入', '投资', '转账'];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var index = 0; index < values.length; index++) ...[
            if (index > 0) const SizedBox(width: 8),
            () {
              final active = selected == values[index];
              final chipRadius = BorderRadius.circular(8);
              final pill = Material(
                color: active
                    ? activeBg
                    : (isLiquidGlass
                        ? Colors.white.withValues(alpha: isDark ? .09 : .58)
                        : palette.surfaceAlt.withValues(alpha: .82)),
                shape: RoundedRectangleBorder(
                  borderRadius: chipRadius,
                  side: BorderSide(
                    color: active
                        ? Colors.transparent
                        : (isLiquidGlass
                            ? Colors.white.withValues(alpha: isDark ? .18 : .76)
                            : palette.border),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onChanged(values[index]),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: compassSpace12,
                      vertical: 7,
                    ),
                    child: Text(
                      '${labels[index]} ${counts[values[index]] ?? 0}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                        color: active ? activeFg : palette.textPrimary,
                        fontFeatures: compassTabularFigures,
                      ),
                    ),
                  ),
                ),
              );
              return pill;
            }(),
          ],
        ],
      ),
    );
  }
}

class _CategorySection extends StatefulWidget {
  const _CategorySection({
    required this.title,
    required this.count,
    required this.color,
    required this.rows,
    required this.onEdit,
  });
  final String title;
  final int count;
  final Color color;
  final List<_CategoryPresentation> rows;
  final ValueChanged<_CategoryPresentation> onEdit;

  @override
  State<_CategorySection> createState() => _CategorySectionState();
}

class _CategorySectionState extends State<_CategorySection> {
  bool collapsed = false;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: CompassCard(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              expanded: !collapsed,
              child: InkWell(
                key: Key('category-section-${widget.title}'),
                borderRadius: BorderRadius.circular(10),
                onTap: () => setState(() => collapsed = !collapsed),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Text(
                        widget.title,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(
                              color: widget.color,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const Spacer(),
                      CompassStatusBadge(
                        label: '${widget.count} 个',
                        color: widget.color,
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        collapsed
                            ? Icons.keyboard_arrow_down_rounded
                            : Icons.keyboard_arrow_up_rounded,
                        color: palette.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (!collapsed && widget.rows.isNotEmpty) ...[
              const SizedBox(height: 4),
              compassHairline,
              for (var i = 0; i < widget.rows.length; i++) ...[
                _CategoryRow(
                  row: widget.rows[i],
                  onTap: () => widget.onEdit(widget.rows[i]),
                ),
                if (i + 1 < widget.rows.length) compassHairline,
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.row, required this.onTap});
  final _CategoryPresentation row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final indent = row.depth > 0 ? compassSpace24 * row.depth : 0.0;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(compassControlRadius),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          indent,
          compassSpace12,
          2,
          compassSpace12,
        ),
        child: Row(
          children: [
            if (row.depth > 0) ...[
              Icon(
                Icons.subdirectory_arrow_right_rounded,
                size: 16,
                color: palette.textMuted,
              ),
              const SizedBox(width: compassSpace8),
            ],
            CompassIconBadge(
              icon: row.icon,
              color: row.color,
              size: row.depth > 0 ? 34 : 38,
            ),
            const SizedBox(width: compassSpace12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row.name,
                    style: row.depth > 0
                        ? Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                            )
                        : Theme.of(context).textTheme.titleMedium,
                  ),
                  if (row.subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      row.subtitle,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded,
                size: 20, color: palette.textMuted),
          ],
        ),
      ),
    );
  }
}

List<_CategoryPresentation> _buildHierarchicalRows(
  List<Category> items,
  FinanceRepository repository, {
  required Color fallbackColor,
}) {
  final ids = {for (final item in items) item.id};
  final childrenByParent = <String, List<Category>>{};
  final roots = <Category>[];
  for (final item in items) {
    final parentId = item.parentId;
    if (parentId != null && ids.contains(parentId) && parentId != item.id) {
      childrenByParent.putIfAbsent(parentId, () => []).add(item);
    } else {
      roots.add(item);
    }
  }
  final result = <_CategoryPresentation>[];
  final visited = <String>{};
  void visit(Category item, int depth) {
    if (!visited.add(item.id)) return;
    result.add(
      _CategoryPresentation.fromCategory(
        item,
        repository,
        fallbackColor: fallbackColor,
        depth: depth,
      ),
    );
    final children = childrenByParent[item.id];
    if (children != null) {
      for (final child in children) {
        visit(child, depth + 1);
      }
    }
  }

  for (final root in roots) {
    visit(root, 0);
  }
  for (final item in items) {
    if (!visited.contains(item.id)) {
      visit(item, 0);
    }
  }
  return result;
}

class _CategoryPresentation {
  const _CategoryPresentation({
    required this.name,
    required this.subtitle,
    required this.icon,
    required this.color,
    this.depth = 0,
    this.source,
  });
  final String name;
  final String subtitle;
  final IconData icon;
  final Color color;
  final int depth;
  final Category? source;

  factory _CategoryPresentation.fromCategory(
    Category category,
    FinanceRepository repository, {
    required Color fallbackColor,
    int depth = 0,
  }) {
    final count = repository.transactions
        .where((item) => item.categoryId == category.id)
        .length;
    return _CategoryPresentation(
      name: category.name,
      subtitle: '$count 笔交易',
      icon: categoryIcon(category),
      color: category.colorValue != null
          ? Color(category.colorValue!)
          : fallbackColor,
      depth: depth,
      source: category,
    );
  }
}
