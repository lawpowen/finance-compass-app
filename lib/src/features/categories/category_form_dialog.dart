import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/models/category.dart';
import '../../core/models/category_hierarchy.dart';
import '../../core/theme/finance_theme.dart';
import '../../core/utils/id_generator.dart';
import '../shared/category_icons.dart';
import '../shared/compass_ui.dart';

class CategoryFormResult {
  const CategoryFormResult({required this.category, required this.isEdit});
  final Category category;
  final bool isEdit;
}

class CategoryFormDialog extends StatefulWidget {
  const CategoryFormDialog({
    super.key,
    required this.categories,
    this.initialCategory,
    this.typeLocked = false,
  });

  final List<Category> categories;
  final Category? initialCategory;
  final bool typeLocked;

  @override
  State<CategoryFormDialog> createState() => _CategoryFormDialogState();
}

class _CategoryFormDialogState extends State<CategoryFormDialog> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController nameController;
  late final String categoryId;
  String? parentId;
  late CategoryType categoryType;
  late String iconKey;
  late int colorValue;
  late bool isArchived;

  bool get isEdit => widget.initialCategory != null;

  static const colors = [
    0xFF0F766E,
    0xFF2563EB,
    0xFF16A34A,
    0xFFDC2626,
    0xFFEA580C,
    0xFFD97706,
    0xFF7C3AED,
    0xFFDB2777,
    0xFF0891B2,
    0xFF475569,
  ];

  @override
  void initState() {
    super.initState();
    final initial = widget.initialCategory;
    nameController = TextEditingController(text: initial?.name ?? '');
    nameController.addListener(_onNameChanged);
    categoryId = initial?.id ?? buildId('cat');
    parentId = initial?.parentId;
    categoryType = initial?.type ?? CategoryType.expense;
    iconKey = initial != null
        ? (initial.iconKey ?? suggestedCategoryIconKey(initial))
        : 'restaurant';
    colorValue = initial?.colorValue ?? colors.first;
    isArchived = initial?.isArchived ?? false;
  }

  void _onNameChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    nameController.removeListener(_onNameChanged);
    nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final textTheme = Theme.of(context).textTheme;
    final color = Color(colorValue);
    final hierarchy = CategoryHierarchy(widget.categories);
    final excluded = hierarchy.descendantsOf(categoryId);
    final typeLocked = widget.typeLocked ||
        widget.categories.any((category) => category.parentId == categoryId);
    final parentOptions = <Category?>[
      null,
      for (final category in hierarchy.ordered)
        if (category.type == categoryType &&
            (!category.isArchived ||
                category.id == widget.initialCategory?.parentId) &&
            !excluded.contains(category.id))
          category,
    ];
    final selectedParent =
        parentOptions.indexWhere((category) => category?.id == parentId);
    final invalidParent = selectedParent < 0;
    final sidePadding = math.max(
      16.0,
      (MediaQuery.sizeOf(context).width - compassSubpageMaxWidth) / 2,
    );

    final iconEntries = {
      ...categoryIconChoices,
      if (!categoryIconChoices.containsKey(iconKey))
        iconKey: Icons.category_outlined,
    }.entries.toList();

    return Dialog.fullscreen(
      backgroundColor: Colors.transparent,
      child: CompassBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          bottomNavigationBar: CompassStickyFooter(
            padding: EdgeInsets.fromLTRB(sidePadding, 10, sidePadding, 12),
            child: SizedBox(
              height: 48,
              child: CompassPrimaryButton(
                label: '保存更改',
                onPressed: invalidParent ? null : _submit,
              ),
            ),
          ),
          body: SafeArea(
            bottom: false,
            child: Form(
              key: formKey,
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(sidePadding, 8, sidePadding, 6),
                    child: Row(
                      children: [
                        Material(
                          color: palette.surfaceAlt.withValues(alpha: .85),
                          shape: CircleBorder(
                            side: BorderSide(
                              color: palette.border.withValues(alpha: .8),
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => Navigator.pop(context),
                            child: SizedBox(
                              width: 34,
                              height: 34,
                              child: Icon(
                                Icons.close_rounded,
                                size: 19,
                                color: palette.textPrimary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            isEdit ? '编辑类别' : '新增类别',
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: invalidParent ? null : _submit,
                          child: const Text('保存'),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding:
                          EdgeInsets.fromLTRB(sidePadding, 6, sidePadding, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Preview Card
                          CompassCard(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: .16),
                                    borderRadius: BorderRadius.circular(15),
                                    border: Border.all(
                                      color: color.withValues(alpha: .35),
                                    ),
                                  ),
                                  child: Icon(
                                    categoryIconChoices[iconKey] ??
                                        Icons.category_outlined,
                                    color: color,
                                    size: 26,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        nameController.text.trim().isEmpty
                                            ? '新类别'
                                            : nameController.text.trim(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.titleMedium?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          CompassStatusBadge(
                                            label: _typeLabel(categoryType),
                                            color: color,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            categoryIconLabel(iconKey),
                                            style: textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Basic Details Card
                          CompassCard(
                            padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _CategoryEditorRow(
                                  icon: Icons.edit_outlined,
                                  title: '类别名称',
                                  child: _CategoryTextField(
                                    controller: nameController,
                                    validator: (value) =>
                                        value == null || value.trim().isEmpty
                                            ? '必填'
                                            : null,
                                  ),
                                ),
                                _CategoryEditorRow(
                                  icon: Icons.swap_vert_rounded,
                                  title: '类别类型',
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<CategoryType>(
                                      value: categoryType,
                                      alignment: Alignment.centerRight,
                                      items: CategoryType.values
                                          .map(
                                            (type) => DropdownMenuItem(
                                              value: type,
                                              child: Text(_typeLabel(type)),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: typeLocked
                                          ? null
                                          : (value) {
                                              if (value == null ||
                                                  value == categoryType) {
                                                return;
                                              }
                                              setState(() {
                                                categoryType = value;
                                                if (hierarchy
                                                        .byId[parentId]?.type !=
                                                    value) {
                                                  parentId = null;
                                                }
                                              });
                                            },
                                    ),
                                  ),
                                ),
                                if (typeLocked)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                        top: 4, bottom: 6),
                                    child: Text(
                                      '类别已有关联记录或子类别，类型已锁定。',
                                      style: textTheme.bodySmall,
                                    ),
                                  ),
                                _CategoryEditorRow(
                                  icon: Icons.folder_outlined,
                                  title: '父类别',
                                  showBorder: isEdit,
                                  child: Semantics(
                                    label: '选择父类别',
                                    child: DropdownButtonHideUnderline(
                                      child: DropdownButton<int>(
                                        key: const Key(
                                            'category-parent-picker'),
                                        value: invalidParent
                                            ? null
                                            : selectedParent,
                                        hint: const Text('请选择'),
                                        alignment:
                                            AlignmentDirectional.centerEnd,
                                        isExpanded: true,
                                        menuMaxHeight: 360,
                                        items: [
                                          for (final (index, category)
                                              in parentOptions.indexed)
                                            DropdownMenuItem(
                                              value: index,
                                              child: Text(
                                                category == null
                                                    ? '无父类别'
                                                    : '${category.name}${category.isArchived ? '（已归档）' : ''}',
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                        ],
                                        onChanged: (index) {
                                          if (index != null) {
                                            setState(() => parentId =
                                                parentOptions[index]?.id);
                                          }
                                        },
                                      ),
                                    ),
                                  ),
                                ),
                                if (invalidParent)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                        top: 6, bottom: 6),
                                    child: Text(
                                      '原父类别无效，请选择现有类别或设为无父类别。',
                                      style: textTheme.bodySmall?.copyWith(
                                        color:
                                            Theme.of(context).colorScheme.error,
                                      ),
                                    ),
                                  ),
                                if (isEdit)
                                  SwitchListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: const Text('归档类别'),
                                    subtitle:
                                        const Text('保留历史记录，但不再用于新增交易'),
                                    value: isArchived,
                                    onChanged: (value) =>
                                        setState(() => isArchived = value),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Visual Icon & Color Picker Card
                          CompassCard(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      '颜色',
                                      style: textTheme.bodySmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      '${colors.length} 种配色',
                                      style: textTheme.bodySmall?.copyWith(
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  children: colors.map((value) {
                                    final selected = value == colorValue;
                                    final swatch = Color(value);
                                    return InkWell(
                                      onTap: () =>
                                          setState(() => colorValue = value),
                                      borderRadius: BorderRadius.circular(999),
                                      child: AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 140),
                                        width: 32,
                                        height: 32,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: swatch,
                                          border: Border.all(
                                            color: selected
                                                ? palette.textPrimary
                                                : Colors.transparent,
                                            width: 2.2,
                                          ),
                                        ),
                                        child: selected
                                            ? Icon(
                                                Icons.check_rounded,
                                                size: 16,
                                                color: financeForegroundOn(
                                                    swatch),
                                              )
                                            : null,
                                      ),
                                    );
                                  }).toList(),
                                ),
                                const SizedBox(height: 14),
                                compassHairline,
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Text(
                                      '图标',
                                      style: textTheme.bodySmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      '已选：${categoryIconLabel(iconKey)} · 共 ${iconEntries.length} 款',
                                      style: textTheme.bodySmall?.copyWith(
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: iconEntries.map((entry) {
                                    final selected = entry.key == iconKey;
                                    return Tooltip(
                                      message: categoryIconLabel(entry.key),
                                      child: Material(
                                        key: Key(
                                            'category-icon-option-${entry.key}'),
                                        color: selected
                                            ? color.withValues(alpha: .16)
                                            : palette.surfaceAlt
                                                .withValues(alpha: .6),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          side: BorderSide(
                                            color: selected
                                                ? color
                                                : palette.border
                                                    .withValues(alpha: .8),
                                            width: selected ? 1.5 : 1,
                                          ),
                                        ),
                                        clipBehavior: Clip.antiAlias,
                                        child: InkWell(
                                          onTap: () => setState(
                                              () => iconKey = entry.key),
                                          child: SizedBox(
                                            width: 62,
                                            height: 54,
                                            child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Icon(
                                                  entry.value,
                                                  size: 20,
                                                  color: selected
                                                      ? color
                                                      : palette.textPrimary,
                                                ),
                                                const SizedBox(height: 3),
                                                Text(
                                                  categoryIconLabel(entry.key),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: selected
                                                        ? FontWeight.w700
                                                        : FontWeight.w500,
                                                    color: selected
                                                        ? color
                                                        : palette.textMuted,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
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

  void _submit() {
    if (!formKey.currentState!.validate()) return;
    final initial = widget.initialCategory;
    Navigator.pop(
      context,
      CategoryFormResult(
        isEdit: isEdit,
        category: Category(
          id: categoryId,
          name: nameController.text.trim(),
          type: categoryType,
          parentId: parentId,
          iconKey: iconKey,
          colorValue: colorValue,
          sortOrder: initial?.sortOrder ?? 0,
          isArchived: isArchived,
        ),
      ),
    );
  }

  String _typeLabel(CategoryType type) => switch (type) {
        CategoryType.income => '收入',
        CategoryType.expense => '支出',
        CategoryType.investment => '投资',
        CategoryType.transfer => '转账',
      };
}

class _CategoryEditorRow extends StatelessWidget {
  const _CategoryEditorRow({
    required this.icon,
    required this.title,
    required this.child,
    this.showBorder = true,
  });
  final IconData icon;
  final String title;
  final Widget child;
  final bool showBorder;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 50),
        decoration: showBorder
            ? BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: financePaletteOf(context).border),
                ),
              )
            : null,
        child: Row(
          children: [
            SizedBox(
              width: 30,
              child: Icon(icon, size: 18, color: financePaletteOf(context).seed),
            ),
            const SizedBox(width: 6),
            Expanded(child: Text(title)),
            SizedBox(width: 175, child: child),
          ],
        ),
      );
}

class _CategoryTextField extends StatelessWidget {
  const _CategoryTextField({
    required this.controller,
    this.validator,
  });
  final TextEditingController controller;
  final FormFieldValidator<String>? validator;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        validator: validator,
        textAlign: TextAlign.right,
        decoration: const InputDecoration(
          filled: false,
          fillColor: Colors.transparent,
          hintText: '输入名称',
          isDense: true,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(vertical: 8),
        ),
      );
}
