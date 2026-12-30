import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/data/finance_repository.dart';
import '../../core/models/account.dart';
import '../../core/models/budget.dart';
import '../../core/models/category.dart';
import '../../core/models/transaction.dart';
import '../../core/theme/finance_theme.dart';
import '../../core/utils/currency_formatter.dart' show MoneyDecimalText;
import '../../core/utils/id_generator.dart';
import '../../core/utils/month_key.dart';
import '../shared/card_posting_date_field.dart';
import '../shared/category_icons.dart';
import '../shared/compass_ui.dart';
import '../shared/finance_amount_field.dart';
import 'transaction_form_dialog.dart';

class TransactionComposerPage extends StatefulWidget {
  const TransactionComposerPage({
    super.key,
    required this.repository,
    this.draft,
    this.editExisting = false,
    this.title,
    this.allowRecurringGeneration = true,
    this.isPresetDefinition = false,
    this.onSaveAndContinue,
  });

  final FinanceRepository repository;
  final FinanceTransaction? draft;
  final bool editExisting;
  final String? title;
  final bool allowRecurringGeneration;
  final bool isPresetDefinition;
  final Future<bool> Function(TransactionFormResult result)? onSaveAndContinue;

  @override
  State<TransactionComposerPage> createState() =>
      _TransactionComposerPageState();
}

class _TransactionComposerPageState extends State<TransactionComposerPage> {
  late TransactionType type;
  late TransactionStatus status;
  late DateTime date;
  DateTime? cardPostingDate;
  late String? accountId;
  late String? toAccountId;
  int? loanInstallmentNumber;
  LoanInstallmentFields? _unallocatedSplit;
  bool _editingUnallocatedAmounts = false;
  late String? categoryId;
  late final TextEditingController amountController;
  late final TextEditingController toAmountController;
  late final TextEditingController loanPaymentController;
  late final TextEditingController merchantController;
  late final TextEditingController noteController;
  bool _isAutoSettingAmount = false;
  bool _isAutoSettingToAmount = false;
  bool _amountEditedByUser = false;
  bool _toAmountEditedByUser = false;
  bool _reverseTransferAnchor = false;
  bool _showValidation = false;
  bool _savingAnother = false;
  bool _pickingTemplate = false;
  int _savedContinueCount = 0;
  final _scrollController = ScrollController();
  final _primaryErrorKey = GlobalKey();
  final _transferErrorKey = GlobalKey();
  int recurrenceMonths = 1;

  FinanceRepository get repository =>
      currentEntryLedger(context, widget.repository);
  List<Account> _entryAccounts({bool target = false}) {
    final original = widget.editExisting ? widget.draft : null;
    return repository.entryAccounts(
        originalAccountId:
            target ? original?.toAccountId : original?.accountId);
  }

  String get _sourceCurrency =>
      _account(accountId)?.currency ?? repository.baseCurrency;

  @override
  void initState() {
    super.initState();
    final draft = widget.draft;
    type = draft?.type ?? TransactionType.expense;
    status = draft?.status ?? TransactionStatus.actual;
    date = draft?.transactionDate ?? DateTime.now();
    cardPostingDate = widget.editExisting ? draft?.cardPostingDate : null;
    accountId = draft == null
        ? _entryAccounts().firstOrNull?.id
        : _entryAccounts()
            .where((a) => a.id == draft.accountId)
            .firstOrNull
            ?.id;
    toAccountId = type == TransactionType.transfer
        ? _entryAccounts(target: true)
            .where((a) => a.id == draft?.toAccountId)
            .firstOrNull
            ?.id
        : null;
    loanInstallmentNumber = draft?.loanInstallmentNumber;
    _unallocatedSplit =
        hasUnallocatedLoanSplit(draft, repository) ? draft : null;
    categoryId = _draftCategory(type, draft?.categoryId,
        keepOriginal: widget.editExisting, newEntry: draft == null);
    final amount = draft?.amount ?? 0;
    amountController = TextEditingController(
      text: draft == null ? '' : amount.toMoneyDecimal(),
    );
    _amountEditedByUser = draft != null;
    toAmountController = TextEditingController(
      text: draft?.toAmount?.toMoneyDecimal() ?? '',
    );
    _toAmountEditedByUser = draft?.toAmount != null;
    loanPaymentController = TextEditingController(
      text: draft?.loanPaymentAmount?.toMoneyDecimal() ?? '',
    );
    merchantController = TextEditingController(
      text: draft?.merchant ?? '',
    );
    noteController = TextEditingController(text: draft?.description ?? '');
    amountController.addListener(_onAmountChanged);
    toAmountController.addListener(_onToAmountChanged);
    _updateTransferEstimate(
      force: draft?.toAmount == null ||
          (_isSameCurrencyTransfer && !_isStructuredLoanPayment),
    );
    FocusManager.instance.addEarlyKeyEventHandler(_handleSaveShortcut);
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_handleSaveShortcut);
    _scrollController.dispose();
    amountController.dispose();
    toAmountController.dispose();
    loanPaymentController.dispose();
    merchantController.dispose();
    noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      watchEntryLedger(context, widget.repository, _buildForm);

  Widget _buildForm(BuildContext context) {
    final account = _account(accountId);
    final toAccount = _account(toAccountId);
    final category = _category(categoryId);
    final palette = financePaletteOf(context);
    final textTheme = Theme.of(context).textTheme;
    final issue = _showValidation ? _validationIssue() : null;
    final sidePadding = math.max(
      14.0,
      (MediaQuery.sizeOf(context).width - compassSubpageMaxWidth) / 2,
    );
    final amountAccentColor = switch (type) {
      TransactionType.expense => palette.expense,
      TransactionType.income => palette.income,
      TransactionType.transfer || TransactionType.adjustment => palette.seed,
    };
    final accountRoleLabel = switch (type) {
      TransactionType.transfer => '转出账户',
      TransactionType.income => '收款账户',
      TransactionType.adjustment => '调整账户',
      TransactionType.expense => '付款账户',
    };
    final allTypeCategories = _categoriesForType(type);
    final quickCategories = _quickCategoriesForType(type);
    final hasMoreCategories = allTypeCategories.length > quickCategories.length;
    final quickDateOpts = _quickDateOptions();
    final isQuickDate = quickDateOpts.any(
      (entry) => DateUtils.isSameDay(date, entry.date),
    );
    final quickTemplates = !widget.editExisting &&
            !widget.isPresetDefinition &&
            !_pickingTemplate
        ? _availableTemplates().take(6).toList()
        : const <TransactionTemplate>[];

    return CompassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        bottomNavigationBar: CompassStickyFooter(
          key: const Key('composer-sticky-footer'),
          padding: EdgeInsets.fromLTRB(
            sidePadding,
            compassSpace12,
            sidePadding,
            compassSpace12,
          ),
          child: Row(
            children: [
              if (widget.editExisting) ...[
                OutlinedButton.icon(
                  onPressed: _savingAnother ? null : _confirmDelete,
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: const Text('删除交易'),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: palette.glassHighlightColor != null
                        ? palette.expense.withValues(alpha: .08)
                        : null,
                    foregroundColor: palette.expense,
                    side: BorderSide(
                      color: palette.expense.withValues(alpha: .50),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(compassControlRadius),
                    ),
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: compassSpace16,
                    ),
                  ),
                ),
                const SizedBox(width: compassSpace12),
              ] else if (!widget.isPresetDefinition &&
                  widget.onSaveAndContinue != null) ...[
                OutlinedButton.icon(
                  key: const Key('composer-save-and-continue'),
                  onPressed: _savingAnother ? null : _submitAndContinue,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(
                    _savingAnother
                        ? '保存中…'
                        : (_savedContinueCount > 0
                            ? '再记一笔 ($_savedContinueCount)'
                            : '保存并再记一笔'),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: palette.glassHighlightColor != null
                        ? Colors.white.withValues(
                            alpha: Theme.of(context).brightness ==
                                    Brightness.dark
                                ? .08
                                : .64,
                          )
                        : palette.surfaceAlt.withValues(alpha: .72),
                    foregroundColor: palette.textPrimary,
                    side: BorderSide(
                      color: palette.glassHighlightColor != null
                          ? Colors.white.withValues(
                              alpha: Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? .18
                                  : .76,
                            )
                          : palette.border,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(compassControlRadius),
                    ),
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: compassSpace16,
                    ),
                  ),
                ),
                const SizedBox(width: compassSpace12),
              ],
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: CompassPrimaryButton(
                    label: widget.editExisting ? '保存修改' : '保存交易',
                    onPressed: _savingAnother ? null : _submit,
                  ),
                ),
              ),
            ],
          ),
        ),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // Sleek compact top bar
              Padding(
                padding: EdgeInsets.fromLTRB(sidePadding, 8, sidePadding, 6),
                child: Row(
                  children: [
                    _CircleIconButton(
                      icon: Icons.close_rounded,
                      tooltip: '关闭',
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              widget.title ??
                                  (widget.editExisting ? '编辑交易' : '新增交易'),
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (_savedContinueCount > 0) ...[
                            const SizedBox(width: 8),
                            CompassStatusBadge(
                              key: const Key('composer-saved-count-badge'),
                              label: '已连记 $_savedContinueCount 笔',
                              color: palette.income,
                            ),
                          ],
                        ],
                      ),
                    ),
                    _HeaderPillButton(
                      icon: Icons.bolt_rounded,
                      label: '套用模板',
                      onTap: _applyTemplate,
                    ),
                    const SizedBox(width: 4),
                    TextButton(
                      onPressed: _savingAnother ? null : _submit,
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                      ),
                      child: const Text('保存'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollController,
                  padding: EdgeInsets.fromLTRB(sidePadding, 2, sidePadding, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _TypeTabs(
                        selected: type,
                        onChanged: _isStructuredLoanPayment ||
                                _unallocatedSplit != null
                            ? null
                            : (value) {
                                if (value == type) return;
                                setState(() {
                                  type = value;
                                  categoryId = _draftCategory(value, null,
                                      newEntry: true);
                                  if (value != TransactionType.transfer) {
                                    toAccountId = null;
                                    _setToAmountText('');
                                    loanPaymentController.clear();
                                  }
                                  _amountEditedByUser =
                                      amountController.text.trim().isNotEmpty;
                                  _toAmountEditedByUser = false;
                                  _reverseTransferAnchor = false;
                                });
                                _updateTransferEstimate(force: true);
                              },
                      ),
                      const SizedBox(height: compassSpace12),

                      // Proposal C: Always-2-Column Compact Live Impact Banner
                      if (!widget.isPresetDefinition && account != null) ...[
                        ListenableBuilder(
                          listenable: Listenable.merge([
                            amountController,
                            toAmountController,
                          ]),
                          builder: (context, _) => _ComposerLiveImpactBanner(
                            repository: repository,
                            type: type,
                            status: status,
                            date: date,
                            account: account,
                            toAccount: toAccount,
                            categoryId: categoryId,
                            enteredAmount: double.tryParse(
                                  amountController.text.trim(),
                                ) ??
                                0.0,
                            enteredToAmount: double.tryParse(
                              toAmountController.text.trim(),
                            ),
                            originalDraft:
                                widget.editExisting ? widget.draft : null,
                          ),
                        ),
                        const SizedBox(height: compassSpace12),
                      ],

                      // Proposal A Card 1: Clean Borderless Hero Amount Card
                      CompassCard(
                        key: const Key('composer-amount-card'),
                        padding: const EdgeInsets.all(compassSpace16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                _CompactStatusToggle(
                                  isPlanned:
                                      status == TransactionStatus.planned,
                                  onChanged: (planned) => _changeStatus(
                                    planned
                                        ? TransactionStatus.planned
                                        : TransactionStatus.actual,
                                  ),
                                ),
                                if (status == TransactionStatus.planned) ...[
                                  const SizedBox(width: compassSpace8),
                                  Flexible(
                                    child: Text(
                                      '不计入账户余额',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.bodySmall?.copyWith(
                                        fontSize: 11.5,
                                        color: palette.warning,
                                      ),
                                    ),
                                  ),
                                ],
                                const Spacer(),
                                OutlinedButton.icon(
                                  onPressed: _unallocatedSplit == null
                                      ? _pickAccount
                                      : null,
                                  iconAlignment: IconAlignment.end,
                                  icon: const Icon(
                                    Icons.expand_more_rounded,
                                    size: 16,
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    backgroundColor:
                                        palette.surfaceAlt.withValues(alpha: .6),
                                    side: BorderSide(color: palette.border),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    textStyle: textTheme.labelMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  label: Text(_sourceCurrency),
                                ),
                              ],
                            ),
                            const SizedBox(height: compassSpace12),
                            FinanceAmountField(
                              controller: amountController,
                              readOnly: _unallocatedSplit != null &&
                                  !_editingUnallocatedAmounts,
                              onChanged: _refreshValidation,
                              title: type == TransactionType.transfer
                                  ? '转出金额'
                                  : '金额',
                              showTitle: true,
                              titleStyle: textTheme.bodySmall?.copyWith(
                                fontSize: 12,
                                color: palette.textMuted,
                              ),
                              titlePadding: const EdgeInsets.only(bottom: 4),
                              style: TextStyle(
                                color: amountAccentColor,
                                fontSize: 36,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.6,
                                height: 1.1,
                                fontFeatures: compassTabularFigures,
                              ),
                              decoration: InputDecoration(
                                filled: false,
                                fillColor: Colors.transparent,
                                hintText: '0.00',
                                hintStyle: TextStyle(
                                  color: palette.textMuted.withValues(alpha: .38),
                                  fontSize: 36,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: compassTabularFigures,
                                ),
                                prefixText: '$_sourceCurrency ',
                                prefixStyle: TextStyle(
                                  color: palette.textMuted,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: compassTabularFigures,
                                ),
                                isDense: true,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                disabledBorder: InputBorder.none,
                                contentPadding:
                                    const EdgeInsets.symmetric(vertical: 2),
                              ),
                            ),
                            if (issue != null && !issue.transferIn)
                              _ComposerError(
                                key: _primaryErrorKey,
                                message: issue.message,
                              ),
                            if (type == TransactionType.transfer) ...[
                              const SizedBox(height: 10),
                              compassHairline,
                              const SizedBox(height: 10),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Expanded(
                                    child: FinanceAmountField(
                                      controller: toAmountController,
                                      onChanged: _refreshValidation,
                                      title: _isStructuredLoanPayment
                                          ? '偿还本金'
                                          : '转入金额',
                                      showTitle: true,
                                      titleStyle: textTheme.bodySmall?.copyWith(
                                        fontSize: 11.5,
                                        color: palette.textMuted,
                                      ),
                                      titlePadding:
                                          const EdgeInsets.only(bottom: 2),
                                      enabled: toAccountId != null,
                                      readOnly: _unallocatedSplit != null
                                          ? !_editingUnallocatedAmounts
                                          : _isSameCurrencyTransfer &&
                                              !_isStructuredLoanPayment,
                                      style: TextStyle(
                                        color: palette.seed,
                                        fontSize: 32,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.5,
                                        fontFeatures: compassTabularFigures,
                                      ),
                                      decoration: InputDecoration(
                                        filled: false,
                                        fillColor: Colors.transparent,
                                        prefixText:
                                            '${toAccount?.currency ?? '---'} ',
                                        prefixStyle: TextStyle(
                                          color: palette.textMuted,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          fontFeatures: compassTabularFigures,
                                        ),
                                        hintText: toAccountId == null
                                            ? '先选择账户'
                                            : '0.00',
                                        hintStyle: TextStyle(
                                          color: palette.textMuted
                                              .withValues(alpha: .38),
                                          fontSize: 32,
                                          fontWeight: FontWeight.w600,
                                          fontFeatures: compassTabularFigures,
                                        ),
                                        isDense: true,
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        disabledBorder: InputBorder.none,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          vertical: 2,
                                        ),
                                      ),
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: _isStructuredLoanPayment ||
                                            _unallocatedSplit != null
                                        ? null
                                        : _pickToAccount,
                                    iconAlignment: IconAlignment.end,
                                    icon: const Icon(
                                      Icons.expand_more_rounded,
                                      size: 16,
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      backgroundColor: palette.surfaceAlt
                                          .withValues(alpha: .6),
                                      side: BorderSide(color: palette.border),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                    ),
                                    label: Text(toAccount?.currency ?? '选择'),
                                  ),
                                ],
                              ),
                              if (_unallocatedSplit != null)
                                Row(children: [
                                  const Expanded(
                                      child: Text('未关联贷款期号，保留原始付款与到账金额。')),
                                  if (!_editingUnallocatedAmounts)
                                    TextButton(
                                      onPressed: () => setState(
                                        () => _editingUnallocatedAmounts = true,
                                      ),
                                      child: const Text('核对并修改金额'),
                                    ),
                                ]),
                              if (_isStructuredLoanPayment &&
                                  !_isSameCurrencyTransfer)
                                FinanceAmountField(
                                  key: const Key(
                                      'composer-loan-payment-in-contract-currency'),
                                  controller: loanPaymentController,
                                  title: '贷款原币还款总额',
                                  showTitle: true,
                                  onChanged: _refreshValidation,
                                  decoration: InputDecoration(
                                    prefixText: '${toAccount?.currency ?? ''} ',
                                  ),
                                ),
                              if (issue != null && issue.transferIn)
                                _ComposerError(
                                  key: _transferErrorKey,
                                  message: issue.message,
                                ),
                              Row(
                                children: [
                                  Expanded(
                                    child: Align(
                                      alignment:
                                          AlignmentDirectional.centerStart,
                                      child: CompassHelpHeading(
                                        title: Text(
                                          _isStructuredLoanPayment
                                              ? '本息 → 本金'
                                              : '转入金额规则',
                                          style: textTheme.bodySmall,
                                        ),
                                        label: '转入金额',
                                        message: _transferConversionHint(),
                                      ),
                                    ),
                                  ),
                                  if (toAccountId != null &&
                                      !_isSameCurrencyTransfer &&
                                      !_missingTransferRate &&
                                      !_isStructuredLoanPayment &&
                                      _unallocatedSplit == null)
                                    TextButton(
                                      onPressed: _recalculateTransferEstimate,
                                      child: const Text('重新换算'),
                                    ),
                                ],
                              ),
                              if (_missingTransferRate &&
                                  _unallocatedSplit == null)
                                Text(_isStructuredLoanPayment
                                    ? '缺少汇率，请输入付款账户的实际扣款'
                                    : '缺少汇率，请输入实际到账金额'),
                            ],
                            if (quickTemplates.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              compassHairline,
                              const SizedBox(height: 8),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    for (final template in quickTemplates)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(right: 6),
                                        child: _SleekPill(
                                          key: Key(
                                            'composer-quick-template-${template.id}',
                                          ),
                                          icon: Icons.bolt_rounded,
                                          label:
                                              '${template.name} · ${template.amount.toMoneyDecimal()}',
                                          onTap: () =>
                                              _applySelectedTemplate(template),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: compassSpace12),

                      // Proposal A Card 2: Account Tiles + 4x2 Category Grid + Inline Details
                      CompassCard(
                        key: const Key('composer-details-card'),
                        padding: const EdgeInsets.all(compassSpace16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Account Selector Tile(s)
                            if (type == TransactionType.transfer)
                              Row(
                                children: [
                                  Expanded(
                                    child: _AccountSelectorTile(
                                      icon: Icons
                                          .account_balance_wallet_outlined,
                                      label: accountRoleLabel,
                                      value: account?.name ?? '请选择账户',
                                      onTap: _unallocatedSplit == null
                                          ? _pickAccount
                                          : null,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6),
                                    child: Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 16,
                                      color: palette.textMuted,
                                    ),
                                  ),
                                  Expanded(
                                    child: _AccountSelectorTile(
                                      icon: Icons.call_received_rounded,
                                      label: '转入账户',
                                      value: _isStructuredLoanPayment
                                          ? '${toAccount?.name ?? ''} · 第 $loanInstallmentNumber 期'
                                          : toAccount?.name ?? '请选择账户',
                                      onTap: _isStructuredLoanPayment ||
                                              _unallocatedSplit != null
                                          ? null
                                          : _pickToAccount,
                                    ),
                                  ),
                                ],
                              )
                            else
                              _AccountSelectorTile(
                                icon: Icons.account_balance_wallet_outlined,
                                label: accountRoleLabel,
                                value: account?.name ?? '请选择账户',
                                trailingText: account == null
                                    ? null
                                    : compassMoney(
                                        account.currentBalance.abs(),
                                        currency: account.currency,
                                        decimals: 0,
                                      ),
                                horizontal: true,
                                onTap: _unallocatedSplit == null
                                    ? _pickAccount
                                    : null,
                              ),

                            // Smart 4x2 Icon Category Grid
                            if (type != TransactionType.transfer ||
                                categoryId != null) ...[
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  InkWell(
                                    onTap: _pickCategory,
                                    borderRadius: BorderRadius.circular(6),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 2),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            '类别',
                                            style: textTheme.bodySmall
                                                ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          if (category != null) ...[
                                            const SizedBox(width: 6),
                                            Text(
                                              '· ${_categoryLabel(category)}',
                                              style: textTheme.bodySmall
                                                  ?.copyWith(
                                                color: palette.textPrimary,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  if (allTypeCategories.isNotEmpty)
                                    InkWell(
                                      onTap: _pickCategory,
                                      borderRadius: BorderRadius.circular(8),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                          vertical: 2,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              '全部 ${allTypeCategories.length} 项',
                                              style: textTheme.bodySmall
                                                  ?.copyWith(fontSize: 11.5),
                                            ),
                                            Icon(
                                              Icons.chevron_right_rounded,
                                              size: 16,
                                              color: palette.textMuted,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              if (quickCategories.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                _CategoryIconGrid(
                                  categories: quickCategories,
                                  selectedId: categoryId,
                                  showMoreTile: hasMoreCategories,
                                  labelFor: _categoryLabel,
                                  onSelect: (item) =>
                                      setState(() => categoryId = item.id),
                                  onMore: _pickCategory,
                                ),
                              ],
                            ],

                            // Single-Row Inline Date Bar
                            const SizedBox(height: 12),
                            compassHairline,
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                InkWell(
                                  onTap: _pickDate,
                                  borderRadius: BorderRadius.circular(6),
                                  child: Padding(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 4),
                                    child: Text(
                                      '交易日期',
                                      style: textTheme.bodySmall?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    reverse: false,
                                    child: Row(
                                      children: [
                                        for (final entry in quickDateOpts)
                                          Padding(
                                            padding:
                                                const EdgeInsets.only(right: 6),
                                            child: _SleekPill(
                                              key: Key(
                                                'composer-quick-date-${entry.key}',
                                              ),
                                              label: entry.label,
                                              selected: DateUtils.isSameDay(
                                                date,
                                                entry.date,
                                              ),
                                              onTap: () => _setDate(DateTime(
                                                entry.date.year,
                                                entry.date.month,
                                                entry.date.day,
                                                date.hour,
                                                date.minute,
                                              )),
                                            ),
                                          ),
                                        _SleekPill(
                                          icon: Icons.calendar_today_rounded,
                                          label: '${date.month}/${date.day}',
                                          selected: !isQuickDate,
                                          onTap: _pickDate,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            // Credit Card Posting Date (only for credit cards)
                            if (!widget.isPresetDefinition &&
                                account != null &&
                                account.accountType ==
                                    AccountType.creditCard) ...[
                              const SizedBox(height: 8),
                              compassHairline,
                              CardPostingDateField(
                                source: account,
                                transactionDate: date,
                                value: cardPostingDate,
                                onChanged: (value) =>
                                    setState(() => cardPostingDate = value),
                              ),
                            ],

                            // Side-by-Side Compact Merchant & Note Pills
                            const SizedBox(height: 10),
                            compassHairline,
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: _CompactInlineField(
                                    icon: Icons.storefront_outlined,
                                    controller: merchantController,
                                    hintText: '添加商户',
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _CompactInlineField(
                                    icon: Icons.edit_outlined,
                                    controller: noteController,
                                    hintText: '添加备注（选填）',
                                  ),
                                ),
                              ],
                            ),

                            // Compact Recurrence Pill Row
                            if (!widget.editExisting &&
                                widget.allowRecurringGeneration) ...[
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Icon(
                                    Icons.repeat_rounded,
                                    size: 15,
                                    color: palette.textMuted,
                                  ),
                                  const SizedBox(width: 6),
                                  InkWell(
                                    onTap: _pickRecurrenceMonths,
                                    borderRadius: BorderRadius.circular(6),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 3),
                                      child: Text(
                                        '生成周期',
                                        style: textTheme.bodySmall?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  _SleekPill(
                                    label: recurrenceMonths == 1
                                        ? '仅当前 1 个月'
                                        : '当前起 $recurrenceMonths 个月',
                                    trailingIcon: Icons.expand_more_rounded,
                                    selected: recurrenceMonths > 1,
                                    onTap: _pickRecurrenceMonths,
                                  ),
                                ],
                              ),
                            ] else if (widget.draft?.recurringRuleId !=
                                null) ...[
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Icon(
                                    Icons.repeat_rounded,
                                    size: 15,
                                    color: palette.textMuted,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '周期规则',
                                    style: textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    '请在规则中心修改',
                                    style: textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ],
                            if (_isStructuredLoanPayment &&
                                !widget.editExisting &&
                                widget.allowRecurringGeneration &&
                                recurrenceMonths > 1)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  '这 $recurrenceMonths 笔还款均计入第 $loanInstallmentNumber 期。跨期月供可在贷款详情按合同生成。',
                                  style: textTheme.bodySmall,
                                ),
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
    );
  }

  List<Category> _categoriesForType(TransactionType value) =>
      entryCategoryOptions(context, repository, value,
          originalCategoryId: widget.editExisting && widget.draft?.type == value
              ? widget.draft?.categoryId
              : null);

  List<Category> _quickCategoriesForType(TransactionType value) {
    final options = _categoriesForType(value);
    if (options.length <= 1) return options;
    final now = DateTime.now();
    final recent30 = now.subtract(const Duration(days: 30));
    final recent90 = now.subtract(const Duration(days: 90));
    final recentScores = <String, int>{};
    final allTimeScores = <String, int>{};
    for (final tx in repository.transactions) {
      final cid = tx.categoryId;
      if (tx.type != value || cid == null) continue;
      allTimeScores[cid] = (allTimeScores[cid] ?? 0) + 1;
      if (!tx.transactionDate.isBefore(recent30)) {
        recentScores[cid] = (recentScores[cid] ?? 0) + 2;
      } else if (!tx.transactionDate.isBefore(recent90)) {
        recentScores[cid] = (recentScores[cid] ?? 0) + 1;
      }
    }
    final limit = options.length > 8 ? 7 : options.length;
    final scores = recentScores.isNotEmpty ? recentScores : allTimeScores;
    if (scores.isEmpty) return options.take(limit).toList();
    final indexById = {
      for (var i = 0; i < options.length; i++) options[i].id: i,
    };
    final ranked = [...options]..sort((a, b) {
        final byScore = (scores[b.id] ?? 0).compareTo(scores[a.id] ?? 0);
        return byScore != 0
            ? byScore
            : indexById[a.id]!.compareTo(indexById[b.id]!);
      });
    final top = ranked.take(limit).toList();
    if (categoryId != null && !top.any((item) => item.id == categoryId)) {
      final selected =
          options.where((item) => item.id == categoryId).firstOrNull;
      if (selected != null) {
        if (top.length >= limit) top.removeLast();
        top.add(selected);
      }
    }
    return top;
  }

  String? _draftCategory(TransactionType value, String? id,
      {bool keepOriginal = false, bool newEntry = false}) {
    final options = entryCategoryOptions(context, repository, value,
        originalCategoryId: keepOriginal ? id : null);
    if (id != null && options.any((item) => item.id == id)) return id;
    if (value == TransactionType.transfer || (!newEntry && id == null)) {
      return null;
    }
    return options.firstOrNull?.id;
  }

  Account? _account(String? id) {
    for (final item in repository.accounts) {
      if (item.id == id) return item;
    }
    return null;
  }

  Category? _category(String? id) {
    for (final item in _categoriesForType(type)) {
      if (item.id == id) return item;
    }
    return null;
  }

  bool get _isSameCurrencyTransfer {
    final sourceCurrency = _account(accountId)?.currency;
    final targetCurrency = _account(toAccountId)?.currency;
    if (sourceCurrency == null || targetCurrency == null) return false;
    return sourceCurrency.trim().toUpperCase() ==
        targetCurrency.trim().toUpperCase();
  }

  bool get _isStructuredLoanPayment => loanInstallmentNumber != null;

  String _categoryLabel(Category value) =>
      value.isArchived ? '${value.name}（已归档）' : value.name;

  bool get _missingTransferRate {
    final target = _account(toAccountId);
    return target != null &&
        !_isSameCurrencyTransfer &&
        repository.tryConvertAmount(
                amount: 1,
                fromCurrency: _sourceCurrency,
                toCurrency: target.currency) ==
            null;
  }

  double? get _loanPayment => double.tryParse(
      (_isSameCurrencyTransfer ? amountController : loanPaymentController)
          .text
          .trim());

  void _setAmountText(String value) {
    _isAutoSettingAmount = true;
    amountController.text = value;
    _isAutoSettingAmount = false;
  }

  void _setToAmountText(String value) {
    _isAutoSettingToAmount = true;
    toAmountController.text = value;
    _isAutoSettingToAmount = false;
  }

  void _onAmountChanged() {
    if (_isAutoSettingAmount) return;
    final hasText = amountController.text.trim().isNotEmpty;
    _amountEditedByUser = hasText;
    if (!hasText) {
      if (type == TransactionType.transfer &&
          !_isStructuredLoanPayment &&
          _unallocatedSplit == null) {
        if (!_toAmountEditedByUser || _isSameCurrencyTransfer) {
          _setToAmountText('');
        } else {
          _reverseTransferAnchor = true;
        }
        if (mounted) setState(() {});
      }
      return;
    }
    if (!_toAmountEditedByUser || _isSameCurrencyTransfer) {
      _reverseTransferAnchor = false;
    }
    _updateTransferEstimate();
  }

  void _onToAmountChanged() {
    if (_isAutoSettingToAmount) return;
    final hasText = toAmountController.text.trim().isNotEmpty;
    _toAmountEditedByUser = hasText;
    if (type != TransactionType.transfer ||
        toAccountId == null ||
        _isStructuredLoanPayment ||
        _unallocatedSplit != null ||
        _isSameCurrencyTransfer) {
      return;
    }
    if (!hasText) {
      if (!_amountEditedByUser) {
        _setAmountText('');
        _reverseTransferAnchor = false;
        if (mounted) setState(() {});
      }
      return;
    }
    if (!_amountEditedByUser) {
      _reverseTransferAnchor = true;
      _updateSourceAmountFromTarget();
    }
  }

  void _updateTransferEstimate({bool force = false}) {
    if (type != TransactionType.transfer || toAccountId == null) return;
    if (_isStructuredLoanPayment || _unallocatedSplit != null) return;
    if (!force && _toAmountEditedByUser && !_isSameCurrencyTransfer) return;
    final amount = double.tryParse(amountController.text.trim());
    if (amount == null || !amount.isFinite) return;
    final sourceCurrency = _sourceCurrency;
    final targetCurrency = _account(toAccountId)?.currency ?? sourceCurrency;
    final converted = _isSameCurrencyTransfer
        ? amount
        : repository.tryConvertAmount(
            amount: amount,
            fromCurrency: sourceCurrency,
            toCurrency: targetCurrency,
          );
    _setToAmountText(converted?.toMoneyDecimal() ?? '');
    if (mounted) setState(() {});
  }

  void _updateSourceAmountFromTarget({bool force = false}) {
    if (type != TransactionType.transfer || toAccountId == null) return;
    if (_isStructuredLoanPayment || _unallocatedSplit != null) return;
    if (!force && _amountEditedByUser && !_isSameCurrencyTransfer) return;
    final targetAmount = double.tryParse(toAmountController.text.trim());
    if (targetAmount == null || !targetAmount.isFinite) return;
    final sourceCurrency = _sourceCurrency;
    final targetCurrency = _account(toAccountId)?.currency ?? sourceCurrency;
    final converted = _isSameCurrencyTransfer
        ? targetAmount
        : repository.tryConvertAmount(
            amount: targetAmount,
            fromCurrency: targetCurrency,
            toCurrency: sourceCurrency,
          );
    _setAmountText(converted?.toMoneyDecimal() ?? '');
    if (_isSameCurrencyTransfer) {
      _amountEditedByUser = true;
      _toAmountEditedByUser = false;
      _reverseTransferAnchor = false;
    }
    if (mounted) setState(() {});
  }

  void _recalculateTransferEstimate() {
    final hasSource = double.tryParse(amountController.text.trim()) != null;
    final hasTarget = double.tryParse(toAmountController.text.trim()) != null;
    if (!hasSource && hasTarget) {
      _amountEditedByUser = false;
      _reverseTransferAnchor = true;
      _updateSourceAmountFromTarget(force: true);
      return;
    }
    if (hasSource && !hasTarget) {
      _toAmountEditedByUser = false;
      _reverseTransferAnchor = false;
      _updateTransferEstimate(force: true);
      return;
    }
    if (_reverseTransferAnchor && hasTarget) {
      _amountEditedByUser = false;
      _updateSourceAmountFromTarget(force: true);
    } else {
      _toAmountEditedByUser = false;
      _reverseTransferAnchor = false;
      _updateTransferEstimate(force: true);
    }
  }

  String _transferConversionHint() {
    if (_unallocatedSplit != null) return '这笔转账保留两端原币金额，尚未分配到合同期次。';
    if (_isStructuredLoanPayment) {
      return '贷款月供 · 转出为本息合计，转入仅偿还本金';
    }
    final sourceCurrency = _sourceCurrency;
    final targetCurrency = _account(toAccountId)?.currency;
    if (targetCurrency == null) {
      return '选择转入账户后会自动计算到账金额';
    }
    if (_isSameCurrencyTransfer) {
      return '同币种转账 · 转入金额自动与转出金额相同';
    }
    final rate = repository.tryConvertAmount(
      amount: 1,
      fromCurrency: sourceCurrency,
      toCurrency: targetCurrency,
    );
    if (rate == null) return '缺少汇率，请输入实际到账金额';
    return '参考汇率 1 $sourceCurrency = ${rate.toStringAsFixed(4)} '
        '$targetCurrency · 输入转出或转入任一金额均可自动换算，也可手动修改两端实际金额';
  }

  List<({String key, String label, DateTime date})> _quickDateOptions() {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    return [
      if (status == TransactionStatus.planned)
        (
          key: 'tomorrow',
          label: '明天',
          date: today.add(const Duration(days: 1))
        ),
      (key: 'today', label: '今天', date: today),
      (
        key: 'yesterday',
        label: '昨天',
        date: today.subtract(const Duration(days: 1)),
      ),
      (
        key: 'two-days-ago',
        label: '前天',
        date: today.subtract(const Duration(days: 2)),
      ),
    ];
  }

  String _accountBalanceLabel(Account account) {
    final cutoff = repository.currentMonthCutoffDate();
    final balance = repository.accountBalanceAt(account.id, cutoff);
    final isDebtAccount = account.accountType == AccountType.creditCard ||
        account.accountType == AccountType.loan;
    final debt = isDebtAccount && balance < 0;
    final monthEnd = '${debt ? '本月末欠款' : '本月末余额'} '
        '${compassMoney(debt ? -balance : balance, currency: account.currency)}';
    if (account.accountType != AccountType.creditCard ||
        (account.currentBalance - balance).abs() < .005) {
      return monthEnd;
    }
    final committed = account.currentBalance;
    return '$monthEnd\n${committed < 0 ? '含未来承诺欠款' : '含未来承诺余额'} '
        '${compassMoney(committed.abs(), currency: account.currency)}';
  }

  List<Account> _sourceChoices() => _entryAccounts()
      .where((a) => !_isStructuredLoanPayment || a.id != toAccountId)
      .toList();

  List<Account> _targetChoices() =>
      _entryAccounts(target: true).where((a) => a.id != accountId).toList();

  Future<void> _pickAccount() async {
    final value = await _pickFromSheet<Account>(
      title: '选择账户',
      items: _sourceChoices,
      selected: _account(accountId),
      label: (item) => '${item.name} · ${item.currency}',
      subtitle: _accountBalanceLabel,
    );
    if (mounted && value != null) {
      final oldCurrency = _sourceCurrency;
      final loanPayment = _isStructuredLoanPayment ? _loanPayment : null;
      final keepTargetDriven = !_isStructuredLoanPayment &&
          _unallocatedSplit == null &&
          _toAmountEditedByUser &&
          !_amountEditedByUser &&
          toAccountId != null &&
          toAccountId != value.id;
      setState(() {
        accountId = value.id;
        if (value.accountType != AccountType.creditCard) cardPostingDate = null;
        if (toAccountId == value.id) toAccountId = null;
        final loanCurrency = _account(toAccountId)?.currency;
        if (loanPayment != null &&
            loanCurrency != null &&
            oldCurrency != value.currency) {
          loanPaymentController.text = loanPayment.toMoneyDecimal();
          _setAmountText(
            repository
                    .tryConvertAmount(
                      amount: loanPayment,
                      fromCurrency: loanCurrency,
                      toCurrency: value.currency,
                    )
                    ?.toMoneyDecimal() ??
                '',
          );
        }
        if (!keepTargetDriven) {
          _toAmountEditedByUser = false;
          _reverseTransferAnchor = false;
        }
      });
      if (keepTargetDriven) {
        _updateSourceAmountFromTarget(force: true);
      } else {
        _updateTransferEstimate(force: true);
      }
    }
  }

  Future<void> _pickToAccount() async {
    final value = await _pickFromSheet<Account>(
      title: '选择转入账户',
      items: _targetChoices,
      selected: _account(toAccountId),
      label: (item) => '${item.name} · ${item.currency}',
      subtitle: _accountBalanceLabel,
    );
    if (mounted && value != null) {
      final keepTargetDriven = !_isStructuredLoanPayment &&
          _unallocatedSplit == null &&
          _toAmountEditedByUser &&
          !_amountEditedByUser;
      setState(() {
        toAccountId = value.id;
        if (!keepTargetDriven) {
          _toAmountEditedByUser = false;
          _reverseTransferAnchor = false;
        }
      });
      if (keepTargetDriven) {
        _updateSourceAmountFromTarget(force: true);
      } else {
        _updateTransferEstimate(force: true);
      }
    }
  }

  Future<void> _pickCategory() async {
    final value = await _pickFromSheet<Category>(
      title: '选择类别',
      items: () => _categoriesForType(type),
      selected: _category(categoryId),
      label: _categoryLabel,
    );
    if (value != null) setState(() => categoryId = value.id);
  }

  List<TransactionTemplate> _availableTemplates() {
    final lockedInstallment = widget.editExisting && _isStructuredLoanPayment;
    final matchLoan = widget.editExisting && _unallocatedSplit != null;
    return repository.transactionTemplates.where((template) {
      if (!lockedInstallment && !matchLoan) return true;
      return template.toAccountId == toAccountId &&
          template.loanInstallmentNumber != null &&
          (!lockedInstallment ||
              template.loanInstallmentNumber == loanInstallmentNumber);
    }).toList();
  }

  void _applySelectedTemplate(TransactionTemplate selected) {
    setState(() {
      type = selected.type;
      status = selected.status;
      cardPostingDate = null;
      accountId = _entryAccounts()
          .where((a) => a.id == selected.accountId)
          .firstOrNull
          ?.id;
      toAccountId = selected.type == TransactionType.transfer
          ? _entryAccounts(target: true)
              .where((a) => a.id == selected.toAccountId)
              .firstOrNull
              ?.id
          : null;
      loanInstallmentNumber = selected.loanInstallmentNumber;
      _unallocatedSplit =
          hasUnallocatedLoanSplit(selected, repository) ? selected : null;
      _editingUnallocatedAmounts = false;
      loanPaymentController.text =
          selected.loanPaymentAmount?.toMoneyDecimal() ?? '';
      categoryId = _draftCategory(type, selected.categoryId);
      _setAmountText(selected.amount.toMoneyDecimal());
      _amountEditedByUser = true;
      merchantController.text = selected.merchant ?? '';
      noteController.text = selected.description ?? '';
      _toAmountEditedByUser = selected.toAmount != null;
      _reverseTransferAnchor = false;
      _setToAmountText(selected.toAmount?.toMoneyDecimal() ?? '');
    });
    _updateTransferEstimate(
      force: selected.toAmount == null || _isSameCurrencyTransfer,
    );
  }

  Future<void> _applyTemplate() async {
    final lockedInstallment = widget.editExisting && _isStructuredLoanPayment;
    final matchLoan = widget.editExisting && _unallocatedSplit != null;
    if (_availableTemplates().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(lockedInstallment || matchLoan
                ? '没有与这笔还款匹配的贷款分期模板。'
                : '还没有快速模板，请先在规则中心建立。')),
      );
      return;
    }
    setState(() => _pickingTemplate = true);
    TransactionTemplate? selected;
    try {
      selected = await _pickFromSheet<TransactionTemplate>(
        title: '套用模板',
        items: _availableTemplates,
        label: (item) =>
            '${item.name} · ${item.currency} ${item.amount.toMoneyDecimal()}',
      );
    } finally {
      if (mounted) setState(() => _pickingTemplate = false);
    }
    if (selected == null || !mounted) return;
    _applySelectedTemplate(selected);
  }

  Future<T?> _pickFromSheet<T>({
    required String title,
    required List<T> Function() items,
    required String Function(T item) label,
    String Function(T item)? subtitle,
    T? selected,
  }) =>
      showModalBottomSheet<T>(
        context: context,
        showDragHandle: true,
        builder: (context) =>
            watchEntryLedger(context, widget.repository, (context) {
          final palette = financePaletteOf(context);
          return SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              children: [
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 10),
                ...items().map((item) {
                  final isSelected = selected != null && selected == item;
                  return ListTile(
                    title: Text(label(item)),
                    subtitle: subtitle == null
                        ? null
                        : Text(
                            subtitle(item),
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(fontFeatures: compassTabularFigures),
                          ),
                    trailing: Icon(
                      isSelected
                          ? Icons.check_circle_rounded
                          : Icons.chevron_right_rounded,
                      color: isSelected ? palette.seed : palette.textMuted,
                    ),
                    onTap: () => Navigator.pop(context, item),
                  );
                }),
              ],
            ),
          );
        }),
      );

  Future<void> _changeStatus(TransactionStatus next) async {
    final chosen = await dateForLoanStatusChange(
      context,
      original: widget.editExisting && !widget.isPresetDefinition
          ? widget.draft
          : null,
      type: type,
      toAccountId: toAccountId,
      before: status,
      after: next,
      date: date,
    );
    if (!mounted || chosen == null) return;
    setState(() {
      status = next;
      date = chosen;
    });
  }

  Future<void> _pickDate() async {
    final value = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (value != null && mounted) _setDate(value);
  }

  void _setDate(DateTime value) {
    setState(() {
      date = value;
      if (cardPostingDate?.isBefore(DateUtils.dateOnly(value)) == true) {
        cardPostingDate = null;
      }
    });
  }

  Future<void> _pickRecurrenceMonths() async {
    final value = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CompassHelpHeading(
                title: Text(
                  '选择生成周期',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                label: '生成周期',
                message: '所有月份都会保持当前选择的「已发生」或「预计」状态。',
              ),
              Text(
                status == TransactionStatus.planned ? '生成状态 预计' : '生成状态 已发生',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: List.generate(12, (index) {
                  final months = index + 1;
                  return ChoiceChip(
                    label: Text('$months 个月'),
                    selected: recurrenceMonths == months,
                    onSelected: (_) => Navigator.pop(sheetContext, months),
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
    if (value != null && mounted) {
      setState(() => recurrenceMonths = value);
    }
  }

  KeyEventResult _handleSaveShortcut(KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (event is! KeyDownEvent ||
        (event.logicalKey != LogicalKeyboardKey.enter &&
            event.logicalKey != LogicalKeyboardKey.numpadEnter) ||
        (!keyboard.isControlPressed && !keyboard.isMetaPressed) ||
        keyboard.isAltPressed ||
        !mounted ||
        _savingAnother ||
        !TickerMode.valuesOf(context).enabled ||
        ModalRoute.of(context)?.isCurrent != true ||
        _isComposing(merchantController) ||
        _isComposing(noteController)) {
      return KeyEventResult.ignored;
    }
    final navigator = Navigator.of(context);
    final rootNavigator = Navigator.of(context, rootNavigator: true);
    if (rootNavigator != navigator && rootNavigator.canPop()) {
      return KeyEventResult.ignored;
    }
    if (keyboard.isShiftPressed) {
      if (!widget.editExisting &&
          !widget.isPresetDefinition &&
          widget.onSaveAndContinue != null) {
        unawaited(_submitAndContinue());
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    _submit();
    return KeyEventResult.handled;
  }

  bool _isComposing(TextEditingController controller) {
    final value = controller.value;
    return value.isComposingRangeValid && !value.composing.isCollapsed;
  }

  void _refreshValidation(String _) {
    if (_showValidation) setState(() {});
  }

  ({bool transferIn, String message})? _validationIssue() {
    final transfer = type == TransactionType.transfer;
    final amount = double.tryParse(amountController.text.trim());
    if (amount == null || !amount.isFinite) {
      return (
        transferIn: false,
        message: transfer ? '请输入有效的转出金额' : '请输入有效的金额',
      );
    }
    if (!_entryAccounts().any((a) => a.id == accountId)) {
      return (
        transferIn: false,
        message: accountId != null
            ? '所选账户已停用或移除，请重新选择启用的账户'
            : (transfer ? '请选择转出账户' : '请选择账户'),
      );
    }
    if (!transfer) return null;
    if (!_entryAccounts(target: true).any((a) => a.id == toAccountId)) {
      return (
        transferIn: true,
        message: _isStructuredLoanPayment
            ? '贷款账户已停用或移除，请启用后再记账'
            : (toAccountId != null ? '转入账户已停用或移除，请重新选择启用的账户' : '请选择转入账户')
      );
    }
    if (_isStructuredLoanPayment) {
      if (accountId == toAccountId ||
          _account(toAccountId)!.accountType != AccountType.loan) {
        return (transferIn: true, message: '贷款月供需要转入对应的贷款账户');
      }
      final principal = double.tryParse(toAmountController.text.trim());
      if (!validLoanInstallmentAmounts(amount, principal,
          loanPaymentAmount: _loanPayment,
          sameCurrency: _isSameCurrencyTransfer)) {
        return (
          transferIn: true,
          message: '还款金额须非零，本金可为零。还款与冲正各项须同号，本金不能超过贷款原币还款总额'
        );
      }
    }
    if (!_isSameCurrencyTransfer ||
        _isStructuredLoanPayment ||
        _unallocatedSplit != null) {
      final transferAmount = double.tryParse(toAmountController.text.trim());
      if (transferAmount == null || !transferAmount.isFinite) {
        return (transferIn: true, message: '请输入有效的转入金额');
      }
      if (_unallocatedSplit != null &&
          _editingUnallocatedAmounts &&
          (amount == 0 ||
              transferAmount == 0 ||
              amount.isNegative != transferAmount.isNegative ||
              (_isSameCurrencyTransfer &&
                  transferAmount.abs() > amount.abs()))) {
        return (transferIn: true, message: '请核对未分期转账的两端金额及符号');
      }
    }
    return null;
  }

  void _revealValidationError() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final issue = _validationIssue();
      if (issue == null) return;
      final key = issue.transferIn ? _transferErrorKey : _primaryErrorKey;
      if (key.currentContext case final errorContext?) {
        unawaited(Scrollable.ensureVisible(
          errorContext,
          alignment: .25,
          duration: const Duration(milliseconds: 180),
        ));
      } else if (_scrollController.hasClients) {
        unawaited(_scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        ));
      }
    });
  }

  TransactionFormResult? _buildValidatedResult() {
    if (ModalRoute.of(context)?.isCurrent != true) return null;
    if (categoryId != null && _category(categoryId) == null) {
      setState(() => categoryId = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('所选类别已变更，请重新选择类别或确认为未分类。')),
      );
      return null;
    }
    if (_validationIssue() != null) {
      setState(() => _showValidation = true);
      _revealValidationError();
      return null;
    }
    final unchangedSplit =
        _editingUnallocatedAmounts ? null : _unallocatedSplit;
    final amount =
        unchangedSplit?.amount ?? double.parse(amountController.text.trim());
    final draft = widget.draft;
    final sourceCurrency = _sourceCurrency;
    final targetCurrency = type == TransactionType.transfer
        ? _account(toAccountId)?.currency
        : null;
    final keepLegacyLink = widget.editExisting &&
        draft?.type == type &&
        draft?.toAccountId == toAccountId &&
        !_isStructuredLoanPayment;
    final isSameCurrencyTransfer = type == TransactionType.transfer &&
        sourceCurrency.trim().toUpperCase() ==
            (targetCurrency ?? sourceCurrency).trim().toUpperCase();
    final transferInAmount = unchangedSplit?.toAmount ??
        (type == TransactionType.transfer &&
                (!isSameCurrencyTransfer ||
                    _isStructuredLoanPayment ||
                    _unallocatedSplit != null)
            ? double.parse(toAmountController.text.trim())
            : null);
    final transaction = FinanceTransaction(
      id: widget.editExisting && draft != null ? draft.id : buildId('txn'),
      type: type,
      accountId: accountId!,
      toAccountId: toAccountId,
      categoryId: categoryId,
      amount: amount,
      currency: _unallocatedSplit?.currency ?? sourceCurrency,
      // Normal same-currency transfers have one canonical amount. Loan
      // payments are the deliberate exception: amount is the full cash
      // payment while toAmount is only the principal reduction.
      toAmount: transferInAmount,
      loanInstallmentNumber: loanInstallmentNumber,
      legacyLoanPartNumber: keepLegacyLink ? draft?.legacyLoanPartNumber : null,
      legacyLoanId: keepLegacyLink ? draft?.legacyLoanId : null,
      loanPaymentAmount: _isStructuredLoanPayment && !isSameCurrencyTransfer
          ? _loanPayment
          : null,
      toCurrency: _unallocatedSplit == null
          ? targetCurrency
          : _unallocatedSplit!.toCurrency,
      recordDate:
          widget.editExisting && draft != null ? draft.recordDate : date,
      transactionDate: date,
      cardPostingDate:
          _account(accountId)?.accountType == AccountType.creditCard
              ? cardPostingDate
              : null,
      status: status,
      recurringRuleId: widget.editExisting ? draft?.recurringRuleId : null,
      merchant: _emptyToNull(merchantController.text),
      description: _emptyToNull(noteController.text),
    );
    final transactions = widget.editExisting || !widget.allowRecurringGeneration
        ? [transaction]
        : buildRecurringTransactions(
            baseTransaction: transaction,
            months: recurrenceMonths,
          );
    return TransactionFormResult(transactions: transactions);
  }

  void _submit() {
    final result = _buildValidatedResult();
    if (result == null) return;
    Navigator.of(context).pop(result);
  }

  Future<void> _submitAndContinue() async {
    final callback = widget.onSaveAndContinue;
    if (callback == null || _savingAnother) return;
    final result = _buildValidatedResult();
    if (result == null) return;
    setState(() => _savingAnother = true);
    var saved = false;
    try {
      saved = await callback(result);
    } finally {
      if (mounted) {
        setState(() => _savingAnother = false);
      }
    }
    if (!saved || !mounted) return;
    setState(() {
      _savedContinueCount += result.transactions.length;
      _setAmountText('');
      _setToAmountText('');
      loanPaymentController.clear();
      merchantController.clear();
      noteController.clear();
      recurrenceMonths = 1;
      _showValidation = false;
      _amountEditedByUser = false;
      _toAmountEditedByUser = false;
      _reverseTransferAnchor = false;
      cardPostingDate = null;
      loanInstallmentNumber = null;
      _unallocatedSplit = null;
      _editingUnallocatedAmounts = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.transactions.length > 1
              ? '已保存 ${result.transactions.length} 笔周期交易，可继续记下一笔'
              : '已保存第 $_savedContinueCount 笔，可继续记下一笔',
        ),
      ),
    );
    if (_scrollController.hasClients) {
      unawaited(_scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      ));
    }
  }

  Future<void> _confirmDelete() async {
    final transactionId = widget.draft?.id;
    if (!widget.editExisting || transactionId == null) return;
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('删除交易？'),
            content: const Text('删除后会同步恢复相关账户余额，且无法撤销。'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                style: FilledButton.styleFrom(
                  backgroundColor: financePaletteOf(dialogContext).expense,
                  foregroundColor: financeForegroundOn(
                      financePaletteOf(dialogContext).expense),
                ),
                child: const Text('确认删除'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !mounted) return;
    Navigator.of(context).pop(TransactionFormResult.deleted(transactionId));
  }
}

class _ComposerError extends StatelessWidget {
  const _ComposerError({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Semantics(
          liveRegion: true,
          child: Text(
            message,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      );
}

class _TypeTabs extends StatelessWidget {
  const _TypeTabs({required this.selected, required this.onChanged});

  final TransactionType selected;
  final ValueChanged<TransactionType>? onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final isLiquidGlass = palette.glassHighlightColor != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const values = [
      TransactionType.income,
      TransactionType.expense,
      TransactionType.transfer,
      TransactionType.adjustment,
    ];
    const labels = ['收入', '支出', '转账', '调整'];
    Color activeColorFor(TransactionType value) => switch (value) {
          TransactionType.income => palette.income,
          TransactionType.expense => palette.expense,
          TransactionType.transfer ||
          TransactionType.adjustment =>
            palette.primaryAction ?? palette.seed,
        };
    final trackRadius = BorderRadius.circular(compassControlRadius);
    final pillRadius = BorderRadius.circular(
      compassInnerRadius(compassControlRadius, 3),
    );
    final track = Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: isLiquidGlass
            ? (isDark
                ? Colors.white.withValues(alpha: .09)
                : Colors.white.withValues(alpha: .62))
            : palette.surfaceAlt.withValues(alpha: .78),
        borderRadius: trackRadius,
        border: Border.all(
          color: isLiquidGlass
              ? Colors.white.withValues(alpha: isDark ? .16 : .72)
              : palette.border.withValues(alpha: .75),
        ),
      ),
      child: Row(
        children: List.generate(values.length, (index) {
          final active = values[index] == selected;
          final fillColor = activeColorFor(values[index]);
          final pillBody = AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? fillColor : Colors.transparent,
              borderRadius: pillRadius,
            ),
            child: Text(
              labels[index],
              style: TextStyle(
                fontSize: 13,
                color: active
                    ? financeForegroundOn(fillColor)
                    : (isLiquidGlass
                        ? palette.textPrimary.withValues(alpha: .76)
                        : palette.textMuted),
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          );
          return Expanded(
            child: InkWell(
              onTap: onChanged == null ? null : () => onChanged!(values[index]),
              borderRadius: pillRadius,
              child: pillBody,
            ),
          );
        }),
      ),
    );
    if (!isLiquidGlass) return track;
    return compassGlassOuterShadow(
      borderRadius: trackRadius,
      shadowColor: (palette.cardShadowColor ?? Colors.black12)
          .withValues(alpha: isDark ? .24 : .08),
      blurRadius: 8,
      offset: const Offset(0, 2),
      child: track,
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final isLiquidGlass = palette.glassHighlightColor != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(compassControlRadius);
    final button = Material(
      color: isLiquidGlass
          ? Colors.white.withValues(alpha: isDark ? .10 : .68)
          : palette.surfaceAlt.withValues(alpha: .85),
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: isLiquidGlass && !compassIsCpuSoftwareWeb
            ? BorderSide.none
            : BorderSide(color: palette.border.withValues(alpha: .8)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(icon, size: 19, color: palette.textPrimary),
        ),
      ),
    );
    return Tooltip(
      message: tooltip,
      child: isLiquidGlass
          ? compassGlassOuterShadow(
              borderRadius: radius,
              shadowColor: (palette.cardShadowColor ?? Colors.black12)
                  .withValues(alpha: isDark ? .26 : .09),
              blurRadius: 8,
              offset: const Offset(0, 2),
              child: compassGlassHighlight(
                color: palette.glassHighlightColor,
                borderRadius: radius,
                intensity: .65,
                child: button,
              ),
            )
          : button,
    );
  }
}

class _HeaderPillButton extends StatelessWidget {
  const _HeaderPillButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final isLiquidGlass = palette.glassHighlightColor != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(8);
    final button = Material(
      color: isLiquidGlass
          ? Colors.white.withValues(alpha: isDark ? .10 : .68)
          : palette.surfaceAlt.withValues(alpha: .85),
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: isLiquidGlass && !compassIsCpuSoftwareWeb
            ? BorderSide.none
            : BorderSide(color: palette.border.withValues(alpha: .85)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: palette.seed),
              const SizedBox(width: compassSpace4),
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w500,
                      fontSize: 12,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!isLiquidGlass) return button;
    return compassGlassOuterShadow(
      borderRadius: radius,
      shadowColor: (palette.cardShadowColor ?? Colors.black12)
          .withValues(alpha: isDark ? .26 : .09),
      blurRadius: 8,
      offset: const Offset(0, 2),
      child: compassGlassHighlight(
        color: palette.glassHighlightColor,
        borderRadius: radius,
        intensity: .65,
        child: button,
      ),
    );
  }
}

class _CompactStatusToggle extends StatelessWidget {
  const _CompactStatusToggle({
    required this.isPlanned,
    required this.onChanged,
  });

  final bool isPlanned;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final isLiquidGlass = palette.glassHighlightColor != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeBg = palette.primaryAction ?? palette.seed;
    final activeFg = financeForegroundOn(activeBg);
    const outerRadius = 8.0;
    final innerRadius = compassInnerRadius(outerRadius, 2);
    return Container(
      height: 30,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: isLiquidGlass
            ? Colors.white.withValues(alpha: isDark ? .09 : .52)
            : palette.surfaceAlt.withValues(alpha: .82),
        borderRadius: BorderRadius.circular(outerRadius),
        border: Border.all(
          color: isLiquidGlass
              ? Colors.white.withValues(alpha: isDark ? .16 : .72)
              : palette.border.withValues(alpha: .8),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildSegment(
            label: '已发生',
            active: !isPlanned,
            activeBg: activeBg,
            activeFg: activeFg,
            muted: palette.textMuted,
            radius: innerRadius,
            onTap: () => onChanged(false),
          ),
          _buildSegment(
            label: '预计',
            active: isPlanned,
            activeBg: palette.warning,
            activeFg: financeForegroundOn(palette.warning),
            muted: palette.textMuted,
            radius: innerRadius,
            onTap: () => onChanged(true),
          ),
        ],
      ),
    );
  }

  Widget _buildSegment({
    required String label,
    required bool active,
    required Color activeBg,
    required Color activeFg,
    required Color muted,
    required double radius,
    required VoidCallback onTap,
  }) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: active ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(radius),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              color: active ? activeFg : muted,
            ),
          ),
        ),
      );
}

class _SleekPill extends StatelessWidget {
  const _SleekPill({
    super.key,
    required this.label,
    this.icon,
    this.trailingIcon,
    this.selected = false,
    required this.onTap,
  });

  final String label;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final isLiquidGlass = palette.glassHighlightColor != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeBg = palette.primaryAction ?? palette.seed;
    final fg = selected ? financeForegroundOn(activeBg) : palette.textPrimary;
    return Material(
      color: selected
          ? activeBg
          : (isLiquidGlass
              ? Colors.white.withValues(alpha: isDark ? .09 : .50)
              : palette.surfaceAlt.withValues(alpha: .72)),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: selected
            ? BorderSide.none
            : BorderSide(
                color: palette.border.withValues(alpha: isDark ? .55 : .75),
                width: 0.75,
              ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 13, color: selected ? fg : palette.seed),
                const SizedBox(width: compassSpace4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: fg,
                  fontFeatures: compassTabularFigures,
                ),
              ),
              if (trailingIcon != null) ...[
                const SizedBox(width: 2),
                Icon(
                  trailingIcon,
                  size: 15,
                  color: selected ? fg : palette.textMuted,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountSelectorTile extends StatelessWidget {
  const _AccountSelectorTile({
    required this.icon,
    required this.label,
    required this.value,
    this.trailingText,
    this.horizontal = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? trailingText;
  final bool horizontal;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final isLiquidGlass = palette.glassHighlightColor != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: isLiquidGlass
          ? Colors.white.withValues(alpha: isDark ? .07 : .46)
          : palette.surfaceAlt.withValues(alpha: .62),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(compassControlRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: compassSpace12,
            vertical: 10,
          ),
          child: horizontal
              ? Row(
                  children: [
                    Icon(icon, size: 18, color: palette.textMuted),
                    const SizedBox(width: compassSpace8),
                    Text(
                      label,
                      style: textTheme.bodySmall?.copyWith(fontSize: 12),
                    ),
                    const SizedBox(width: compassSpace8),
                    Expanded(
                      child: Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    if (trailingText != null) ...[
                      const SizedBox(width: 6),
                      Text(
                        trailingText!,
                        style: textTheme.bodySmall?.copyWith(
                          fontSize: 11.5,
                          fontFeatures: compassTabularFigures,
                        ),
                      ),
                    ],
                    if (onTap != null) ...[
                      const SizedBox(width: 2),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 17,
                        color: palette.textMuted,
                      ),
                    ],
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Icon(icon, size: 14, color: palette.textMuted),
                        const SizedBox(width: compassSpace4),
                        Expanded(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(fontSize: 11),
                          ),
                        ),
                        if (onTap != null)
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 15,
                            color: palette.textMuted,
                          ),
                      ],
                    ),
                    const SizedBox(height: compassSpace4),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _CategoryIconGrid extends StatelessWidget {
  const _CategoryIconGrid({
    required this.categories,
    required this.selectedId,
    required this.showMoreTile,
    required this.labelFor,
    required this.onSelect,
    required this.onMore,
  });

  final List<Category> categories;
  final String? selectedId;
  final bool showMoreTile;
  final String Function(Category) labelFor;
  final ValueChanged<Category> onSelect;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final isLiquidGlass = palette.glassHighlightColor != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeBg = palette.primaryAction ?? palette.seed;
    final activeFg = financeForegroundOn(activeBg);
    final tileRadius = compassInnerRadius(compassCardRadius, 6);
    final totalTiles = categories.length + (showMoreTile ? 1 : 0);
    final rows = (totalTiles / 4).ceil();

    Widget buildCategoryTile(Category item) {
      final selected = item.id == selectedId;
      return Material(
        key: Key('composer-quick-category-${item.id}'),
        color: selected
            ? activeBg
            : (isLiquidGlass
                ? Colors.white.withValues(alpha: isDark ? .07 : .46)
                : palette.surfaceAlt.withValues(alpha: .58)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tileRadius),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onSelect(item),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  categoryIcon(item),
                  size: 19,
                  color: selected ? activeFg : palette.textPrimary,
                ),
                const SizedBox(height: compassSpace4),
                Text(
                  labelFor(item),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? activeFg : palette.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    Widget buildMoreTile() => Material(
          color: isLiquidGlass
              ? Colors.white.withValues(alpha: isDark ? .04 : .32)
              : palette.surfaceAlt.withValues(alpha: .40),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(tileRadius),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onMore,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.more_horiz_rounded,
                    size: 19,
                    color: palette.textMuted,
                  ),
                  const SizedBox(height: compassSpace4),
                  Text(
                    '更多',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: palette.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var r = 0; r < rows; r++) ...[
          if (r > 0) const SizedBox(height: compassSpace8),
          Row(
            children: [
              for (var c = 0; c < 4; c++) ...[
                if (c > 0) const SizedBox(width: compassSpace8),
                Expanded(
                  child: () {
                    final idx = r * 4 + c;
                    if (idx < categories.length) {
                      return buildCategoryTile(categories[idx]);
                    }
                    if (showMoreTile && idx == categories.length) {
                      return buildMoreTile();
                    }
                    return const SizedBox.shrink();
                  }(),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _CompactInlineField extends StatelessWidget {
  const _CompactInlineField({
    required this.icon,
    required this.controller,
    required this.hintText,
  });

  final IconData icon;
  final TextEditingController controller;
  final String hintText;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final isLiquidGlass = palette.glassHighlightColor != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: compassSpace12),
      decoration: BoxDecoration(
        color: isLiquidGlass
            ? Colors.white.withValues(alpha: isDark ? .07 : .46)
            : palette.surfaceAlt.withValues(alpha: .62),
        borderRadius: BorderRadius.circular(compassControlRadius),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: palette.textMuted),
          const SizedBox(width: compassSpace8),
          Expanded(
            child: TextField(
              controller: controller,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.textPrimary,
                    fontSize: 12.5,
                  ),
              decoration: InputDecoration(
                filled: false,
                fillColor: Colors.transparent,
                hintText: hintText,
                hintStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: palette.textMuted,
                      fontSize: 12.5,
                    ),
                isDense: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String? _emptyToNull(String value) =>
    value.trim().isEmpty ? null : value.trim();

extension _FirstOrNull<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}

/// Proposal C live balance & budget impact banner: computes projected balance
/// and budget utilization purely in memory without touching storage.
class _ComposerLiveImpactBanner extends StatelessWidget {
  const _ComposerLiveImpactBanner({
    required this.repository,
    required this.type,
    required this.status,
    required this.date,
    required this.account,
    required this.toAccount,
    required this.categoryId,
    required this.enteredAmount,
    required this.enteredToAmount,
    required this.originalDraft,
  });

  final FinanceRepository repository;
  final TransactionType type;
  final TransactionStatus status;
  final DateTime date;
  final Account account;
  final Account? toAccount;
  final String? categoryId;
  final double enteredAmount;
  final double? enteredToAmount;
  final FinanceTransaction? originalDraft;

  @override
  Widget build(BuildContext context) {
    final palette = financePaletteOf(context);
    final isPlanned = status == TransactionStatus.planned;
    final cleanAmount = enteredAmount.isFinite ? enteredAmount : 0.0;

    final leftTile = _buildAccountTile(
      context,
      key: const Key('composer-impact-balance-tile'),
      targetAccount: account,
      delta: switch (type) {
        TransactionType.expense || TransactionType.transfer => -cleanAmount,
        TransactionType.income || TransactionType.adjustment => cleanAmount,
      },
      isPlanned: isPlanned,
      palette: palette,
    );

    final rightTile = _buildContextTile(
      context,
      cleanAmount: cleanAmount,
      isPlanned: isPlanned,
      palette: palette,
    );

    return CompassCard(
      key: const Key('composer-live-impact-banner'),
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: leftTile),
            VerticalDivider(
              width: 1,
              thickness: 1,
              color: palette.border.withValues(alpha: .72),
            ),
            Expanded(child: rightTile),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountTile(
    BuildContext context, {
    required Key key,
    required Account targetAccount,
    required double delta,
    required bool isPlanned,
    required FinanceThemePalette palette,
  }) {
    final isDebtAccount = targetAccount.accountType == AccountType.creditCard ||
        targetAccount.accountType == AccountType.loan;
    final originalDelta = originalDraft != null
        ? repository.valuationBook.deltaFor(targetAccount.id, originalDraft!)
        : 0.0;
    final baseBalance = targetAccount.currentBalance - originalDelta;
    final projectedBalance = isPlanned ? baseBalance : baseBalance + delta;

    final showAsDebt =
        isDebtAccount && (baseBalance < 0 || projectedBalance < 0);
    final fromValue = showAsDebt
        ? (-baseBalance).clamp(0.0, double.infinity).toDouble()
        : baseBalance;
    final toValue = showAsDebt
        ? (-projectedBalance).clamp(0.0, double.infinity).toDouble()
        : projectedBalance;

    final title = '${targetAccount.name} · ${showAsDebt ? '欠款' : '余额'}';
    final fromText = compassMoney(
      fromValue,
      currency: targetAccount.currency,
      decimals: 0,
    );
    final toText = compassMoney(
      toValue,
      currency: targetAccount.currency,
      decimals: 0,
    );

    final Color accentColor;
    if (isPlanned || delta.abs() < 0.005) {
      accentColor = palette.textPrimary;
    } else if (delta > 0) {
      accentColor = palette.income;
    } else {
      accentColor = palette.expense;
    }

    return _ImpactTile(
      key: key,
      palette: palette,
      header: Row(
        children: [
          Icon(
            Icons.account_balance_wallet_outlined,
            size: 13,
            color: palette.seed,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                  ),
            ),
          ),
        ],
      ),
      body: isPlanned
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    fromText,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: compassTabularFigures,
                        ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '预计 · 不改余额',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 10.5,
                        color: palette.warning,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        fromText,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontSize: 11.5,
                              fontFeatures: compassTabularFigures,
                            ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Icon(
                          Icons.arrow_forward_rounded,
                          size: 12,
                          color: palette.textMuted,
                        ),
                      ),
                      Text(
                        toText,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontSize: 13.5,
                              color: accentColor,
                              fontWeight: FontWeight.w700,
                              fontFeatures: compassTabularFigures,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildContextTile(
    BuildContext context, {
    required double cleanAmount,
    required bool isPlanned,
    required FinanceThemePalette palette,
  }) {
    if (type == TransactionType.expense && categoryId != null) {
      final budgetWidget = _tryBuildBudgetTile(
        context,
        cleanAmount: cleanAmount,
        isPlanned: isPlanned,
        palette: palette,
      );
      if (budgetWidget != null) return budgetWidget;
    }

    if (type == TransactionType.transfer) {
      final target = toAccount;
      if (target != null) {
        final sameCurrency = target.currency.trim().toUpperCase() ==
            account.currency.trim().toUpperCase();
        final creditAmount = enteredToAmount != null && enteredToAmount!.isFinite
            ? enteredToAmount!
            : (sameCurrency ? cleanAmount : 0.0);
        return _buildAccountTile(
          context,
          key: const Key('composer-impact-target-tile'),
          targetAccount: target,
          delta: creditAmount,
          isPlanned: isPlanned,
          palette: palette,
        );
      }
      return _ImpactTile(
        key: const Key('composer-impact-context-tile'),
        palette: palette,
        header: Row(
          children: [
            Icon(Icons.call_received_rounded, size: 14, color: palette.seed),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                '转入账户预览',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
        body: Text(
          '选择转入账户后实时预览入账',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }

    if (type == TransactionType.adjustment) {
      return _ImpactTile(
        key: const Key('composer-impact-context-tile'),
        palette: palette,
        header: Row(
          children: [
            Icon(Icons.tune_rounded, size: 14, color: palette.seed),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                '余额调整说明',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
        body: Text(
          isPlanned ? '预计调整暂不改变账户余额' : '直接调整余额，不计入日常预算',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }

    // Monthly cash flow fallback for income or unbudgeted expense
    final monthKey = monthKeyFromDate(date);
    final flow = repository.actualCashFlowSummaryForMonth(monthKey);
    final isIncome = type == TransactionType.income;
    final convertedEntered = repository.tryConvertAmount(
      amount: cleanAmount,
      fromCurrency: account.currency,
      toCurrency: repository.baseCurrency,
    );
    var baseFlow = isIncome ? flow.inflow : flow.outflow;
    if (originalDraft != null &&
        originalDraft!.affectsBalance &&
        originalDraft!.type == type &&
        monthKeyFromDate(originalDraft!.transactionDate) == monthKey) {
      final origInBase = repository.tryConvertAmount(
        amount: originalDraft!.amount,
        fromCurrency: originalDraft!.currency,
        toCurrency: repository.baseCurrency,
      );
      if (origInBase != null) {
        baseFlow = math.max(0.0, baseFlow - origInBase);
      }
    }
    final projectedFlow = isPlanned || convertedEntered == null
        ? baseFlow
        : baseFlow + convertedEntered;

    return _ImpactTile(
      key: const Key('composer-impact-context-tile'),
      palette: palette,
      header: Row(
        children: [
          Icon(
            isIncome
                ? Icons.trending_up_rounded
                : Icons.pie_chart_outline_rounded,
            size: 14,
            color: isIncome ? palette.income : palette.seed,
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              isIncome ? '${date.month}月实际收入' : '${date.month}月累计支出（无预算）',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
      body: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        runSpacing: 2,
        children: [
          Text(
            compassMoney(
              baseFlow,
              currency: repository.baseCurrency,
              decimals: 0,
            ),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontFeatures: compassTabularFigures,
                ),
          ),
          Icon(Icons.arrow_forward_rounded, size: 13, color: palette.textMuted),
          Text(
            compassMoney(
              projectedFlow,
              currency: repository.baseCurrency,
              decimals: 0,
            ),
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: isPlanned
                      ? palette.textPrimary
                      : (isIncome ? palette.income : palette.expense),
                  fontWeight: FontWeight.w700,
                  fontFeatures: compassTabularFigures,
                ),
          ),
        ],
      ),
    );
  }

  Widget? _tryBuildBudgetTile(
    BuildContext context, {
    required double cleanAmount,
    required bool isPlanned,
    required FinanceThemePalette palette,
  }) {
    final monthKey = monthKeyFromDate(date);
    final activeBudgets = repository.activeBudgetsForMonth(monthKey);
    if (activeBudgets.isEmpty) return null;
    final activeIds = {for (final item in activeBudgets) item.categoryId};
    final ownerId =
        repository.categoryHierarchy.nearestAncestorIn(categoryId, activeIds);
    if (ownerId == null) return null;
    Budget? budget;
    for (final item in activeBudgets) {
      if (item.categoryId == ownerId) {
        budget = item;
        break;
      }
    }
    if (budget == null) return null;

    final effectiveLimit = repository.effectiveBudgetForMonth(budget, monthKey);
    final limitValued = repository.budgetLimitIsValued(ownerId, monthKey);
    final usage = repository.budgetUsageFor(ownerId, monthKey);
    final convertedEntered = repository.tryConvertAmount(
      amount: cleanAmount,
      fromCurrency: account.currency,
      toCurrency: repository.baseCurrency,
    );
    if (!limitValued ||
        effectiveLimit <= 0 ||
        !usage.actualValued ||
        !usage.plannedValued ||
        convertedEntered == null) {
      return null;
    }

    var baseActual = usage.actual;
    var basePlanned = usage.planned;
    if (originalDraft != null &&
        originalDraft!.type == TransactionType.expense &&
        monthKeyFromDate(originalDraft!.transactionDate) == monthKey) {
      final origOwner = repository.categoryHierarchy
          .nearestAncestorIn(originalDraft!.categoryId, activeIds);
      if (origOwner == ownerId) {
        final origInBase = repository.tryConvertAmount(
          amount: originalDraft!.amount,
          fromCurrency: originalDraft!.currency,
          toCurrency: repository.baseCurrency,
        );
        if (origInBase != null) {
          if (originalDraft!.status == TransactionStatus.planned) {
            basePlanned = math.max(0.0, basePlanned - origInBase);
          } else {
            baseActual = math.max(0.0, baseActual - origInBase);
          }
        }
      }
    }

    final nextActual = isPlanned ? baseActual : baseActual + convertedEntered;
    final nextPlanned =
        isPlanned ? basePlanned + convertedEntered : basePlanned;
    final totalUsed = nextActual + nextPlanned;
    final actualRatio = nextActual / effectiveLimit;
    final plannedRatio = nextPlanned / effectiveLimit;
    final totalRatio = totalUsed / effectiveLimit;
    final remaining = effectiveLimit - totalUsed;

    final String badgeLabel;
    final IconData badgeIcon;
    final Color badgeColor;
    if (totalRatio > 1.0) {
      badgeLabel = '预计超支';
      badgeIcon = Icons.error_outline_rounded;
      badgeColor = palette.expense;
    } else if (totalRatio >= budget.alertThreshold) {
      badgeLabel = '接近预警';
      badgeIcon = Icons.warning_amber_rounded;
      badgeColor = palette.warning;
    } else {
      badgeLabel = '预算健康';
      badgeIcon = Icons.check_circle_outline_rounded;
      badgeColor = palette.income;
    }

    final ownerName = repository.categoryName(ownerId);
    final remainingText = remaining >= 0
        ? '余 ${compassMoney(remaining, currency: repository.baseCurrency, decimals: 0)}'
        : '超 ${compassMoney(-remaining, currency: repository.baseCurrency, decimals: 0)}';

    return _ImpactTile(
      key: const Key('composer-impact-context-tile'),
      palette: palette,
      header: Row(
        children: [
          Expanded(
            child: Text(
              '$ownerName预算',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                  ),
            ),
          ),
          const SizedBox(width: 4),
          Container(
            key: const Key('composer-impact-budget-badge'),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(compassTagRadius),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(badgeIcon, size: 11, color: badgeColor),
                const SizedBox(width: 2),
                Text(
                  badgeLabel,
                  style: TextStyle(
                    color: badgeColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          CompassDualProgressBar(
            actualRatio: actualRatio,
            plannedRatio: plannedRatio,
            alertThreshold: budget.alertThreshold,
            actualColor: badgeColor,
            height: 5,
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(
                '${(totalRatio * 100).round()}%',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      color: badgeColor,
                      fontWeight: FontWeight.w700,
                      fontFeatures: compassTabularFigures,
                    ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  remainingText,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        fontFeatures: compassTabularFigures,
                      ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ImpactTile extends StatelessWidget {
  const _ImpactTile({
    super.key,
    required this.palette,
    required this.header,
    required this.body,
  });

  final FinanceThemePalette palette;
  final Widget header;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: compassSpace12,
        vertical: compassSpace12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        mainAxisSize: MainAxisSize.min,
        children: [
          header,
          const SizedBox(height: compassSpace8),
          body,
        ],
      ),
    );
  }
}
