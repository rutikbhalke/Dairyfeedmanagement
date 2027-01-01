import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/feed_models.dart';
import '../models/muster_models.dart';
import '../models/tenant_models.dart';
import '../services/native_messaging_service.dart';
import '../services/share_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'animated_ui.dart';
import 'common_widgets.dart';

Future<void> showIssueFeedDialog(
  BuildContext context, {
  String? preselectedFeedId,
  String? preselectedFarmerId,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _IssueFeedDialog(
      preselectedFeedId: preselectedFeedId,
      preselectedFarmerId: preselectedFarmerId,
    ),
  );
}

class _IssueFeedDialog extends StatefulWidget {
  const _IssueFeedDialog({
    this.preselectedFeedId,
    this.preselectedFarmerId,
  });

  final String? preselectedFeedId;
  final String? preselectedFarmerId;

  @override
  State<_IssueFeedDialog> createState() => _IssueFeedDialogState();
}

class _IssueFeedDialogState extends State<_IssueFeedDialog> {
  String? _farmerId;
  String? _feedId;
  final _qtyController = TextEditingController(text: '1');
  bool _deferToNextMuster = false;
  bool _submitted = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _farmerId = widget.preselectedFarmerId;
    _feedId = widget.preselectedFeedId;
  }

  @override
  void dispose() {
    _qtyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final farmers = appState.tenantFarmers;
    final feeds = appState.tenantFeeds;
    final selectedFeed = feeds.where((f) => f.id == _feedId).firstOrNull;
    final qty = double.tryParse(_qtyController.text.trim()) ?? 0;
    final fifoPreview = selectedFeed?.previewFifoIssue(qty);
    final estimated = fifoPreview?.totalCost ?? 0;

    return AlertDialog(
      title: Text(strings.issueFeedAction),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SearchableDropdownField<String>(
              key: const Key('issue_farmer_dropdown'),
              value: _farmerId,
              labelText: strings.selectFarmer,
              prefixIcon: const Icon(Icons.person_search_rounded),
              searchHintText: strings.searchMemberOrIdHint,
              noResultsText: strings.noSearchResultsText,
              errorText: _submitted && _farmerId == null
                  ? strings.invalidInputError
                  : null,
              items: farmers.map((f) {
                final label = appState.language == AppLanguage.marathi
                    ? f.marathiName
                    : f.name;
                return SearchableDropdownItem(
                  value: f.id,
                  label: '$label (${f.cattleGroupCode})',
                  subtitle: f.phone,
                  searchText:
                      '${f.cattleGroupCode} ${f.name} ${f.marathiName} ${f.phone}',
                );
              }).toList(),
              onChanged: (val) => setState(() {
                _farmerId = val;
                _error = null;
              }),
            ),
            const SizedBox(height: 12),
            SearchableDropdownField<String>(
              key: const Key('issue_feed_dropdown'),
              value: _feedId,
              labelText: strings.selectFeedItem,
              prefixIcon: const Icon(Icons.inventory_2_outlined),
              searchHintText: strings.searchDropdownHint,
              noResultsText: strings.noSearchResultsText,
              errorText: _submitted && _feedId == null
                  ? strings.invalidInputError
                  : null,
              items: feeds.map((feed) {
                final label = appState.language == AppLanguage.marathi
                    ? feed.nameMr
                    : feed.nameEn;
                return SearchableDropdownItem(
                  value: feed.id,
                  label:
                      '$label • ${AppFormatters.formatInr(feed.activeUnitPrice)}',
                  subtitle:
                      '${strings.qtyShortLabel}: ${AppFormatters.formatQty(feed.stockQty)} (${strings.feedUnitDisplay(feed.unit, feed.unitWeightKg)})',
                  searchText:
                      '${feed.nameEn} ${feed.nameMr} ${appState.feedCategoryLabelForItem(feed)}',
                );
              }).toList(),
              onChanged: (val) => setState(() {
                _feedId = val;
                _error = null;
              }),
            ),
            if (selectedFeed != null) ...[
              const SizedBox(height: 8),
              Text(
                '${strings.availableStockPrefix} ${strings.qtyShortLabel}: ${AppFormatters.formatQty(selectedFeed.stockQty)} (${strings.feedUnitDisplay(selectedFeed.unit, selectedFeed.unitWeightKg)}) • ${AppFormatters.formatInr(selectedFeed.activeUnitPrice)}/${strings.feedUnitDisplay(selectedFeed.unit, selectedFeed.unitWeightKg)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                    ),
              ),
              if (selectedFeed.effectiveStockLots.length > 1) ...[
                const SizedBox(height: 4),
                Text(
                  selectedFeed.effectiveStockLots
                      .map(
                        (l) =>
                            '${AppFormatters.formatQty(l.remainingQty)} @ ${AppFormatters.formatInr(l.unitPrice)}',
                      )
                      .join(' → '),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _qtyController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: strings.quantityLabel,
                border: const OutlineInputBorder(),
                errorText: _submitted && qty <= 0
                    ? strings.invalidInputError
                    : null,
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .primaryContainer
                    .withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          strings.estimatedTotal,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        AppFormatters.formatInr(estimated),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.primary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  if (selectedFeed != null &&
                      fifoPreview != null &&
                      fifoPreview.charges.length > 1) ...[
                    const SizedBox(height: 4),
                    Text(
                      fifoPreview.charges
                          .map(
                            (c) =>
                                '${strings.qtyShortLabel}: ${AppFormatters.formatQty(c.quantity)} (${strings.feedUnitDisplay(selectedFeed.unit, selectedFeed.unitWeightKg)}) × ${AppFormatters.formatInr(c.unitPrice)}',
                          )
                          .join(' + '),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onPrimaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 6),
            CheckboxListTile(
              key: const Key('issue_feed_defer_checkbox'),
              value: _deferToNextMuster,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                strings.deferToNextMusterLabel,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              onChanged: (val) =>
                  setState(() => _deferToNextMuster = val ?? false),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: () async {
            if (_farmerId == null || _feedId == null || qty <= 0) {
              setState(() {
                _submitted = true;
                _error = strings.invalidInputError;
              });
              return;
            }
            final farmer = appState.tenantFarmers
                .where((f) => f.id == _farmerId)
                .firstOrNull;
            final summary =
                '${farmer != null ? '${farmer.cattleGroupCode} • ${farmer.name}' : _farmerId}\n'
                '${selectedFeed?.nameEn ?? ''}: ${AppFormatters.formatQty(qty)} = ${AppFormatters.formatInr(estimated)}';
            final confirmed = await _confirmDualStepAction(
              context,
              appState: appState,
              actionLabel: strings.issueFeedAction,
              summaryText: summary,
              step1Key: const Key('issue_step1_continue'),
              step2CheckboxKey: const Key('issue_step2_checkbox'),
              step2ConfirmKey: const Key('issue_step2_confirm'),
            );
            if (!confirmed || !context.mounted) return;

            final res = appState.issueFeedWithReceipt(
              farmerId: _farmerId!,
              feedItemId: _feedId!,
              quantity: qty,
              deferToNextMuster: _deferToNextMuster,
            );
            if (res.error == null && res.entry != null) {
              final entry = res.entry!;
              final waMode = appState.whatsappSendMode;
              final smsMode = appState.smsSendMode;
              final tenant = appState.activeTenant;
              final language = appState.language;
              final updatedPending = appState
                  .activeSummaryForMember(entry.farmerId)
                  ?.netPendingBalance;
              final navigator = Navigator.of(context);
              final messenger = ScaffoldMessenger.of(context);
              final rootCtx = navigator.context;
              navigator.pop();

              if ((waMode == WhatsAppSendMode.off &&
                      smsMode == SmsSendMode.off) ||
                  farmer == null) {
                messenger.showSnackBar(
                  SnackBar(content: Text(strings.entrySavedSuccess)),
                );
                return;
              }

              final receiptText = ShareService.buildFeedSaleReceiptText(
                tenant: tenant,
                member: farmer,
                entry: entry,
                updatedPendingBalance: updatedPending,
                language: language,
                strings: strings,
              );
              final smsReceiptText = ShareService.buildFeedSaleReceiptText(
                tenant: tenant,
                member: farmer,
                entry: entry,
                updatedPendingBalance: updatedPending,
                language: language,
                strings: strings,
                plainText: true,
              );

              final dairyDisplayName = tenant == null
                  ? strings.appTitle
                  : (language == AppLanguage.marathi
                      ? tenant.marathiName
                      : tenant.name);
              final memberDisplayName = language == AppLanguage.marathi
                  ? farmer.marathiName
                  : farmer.name;

              var waDirectSent = false;
              var smsDirectSent = false;
              final waWebhook = appState.whatsappWebhookUrl.trim().isNotEmpty
                  ? appState.whatsappWebhookUrl.trim()
                  : ShareService.defaultWhatsAppScriptUrl;
              final smsWebhook = appState.smsWebhookUrl.trim().isNotEmpty
                  ? appState.smsWebhookUrl.trim()
                  : ShareService.defaultSmsScriptUrl;

              if (waMode == WhatsAppSendMode.direct) {
                messenger
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(content: Text(strings.entrySavedSuccess)),
                  );
                // On Android APK, use one-shot Accessibility auto-send:
                // opens WhatsApp -> auto presses Send -> auto returns to DairyBook.
                waDirectSent = await NativeMessagingService.sendWhatsAppAuto(
                  phoneNumber: ShareService.normalizeWhatsAppPhone(farmer.phone),
                  message: receiptText,
                );
                if (!waDirectSent &&
                    ShareService.isSecureWebhookUrl(waWebhook)) {
                  waDirectSent = await ShareService.sendReceiptViaWebhook(
                    webhookUrl: waWebhook,
                    phoneNumber: farmer.phone,
                    message: receiptText,
                    memberName: memberDisplayName,
                    memberId: farmer.cattleGroupCode,
                    dairyName: dairyDisplayName,
                    totalAmount: entry.totalCost,
                    pendingBalance: updatedPending,
                    issuedDate: entry.issuedDate,
                  );
                }
              }
              if (waDirectSent) {
                appState.markFeedIssueMessageSent(
                  issueId: entry.id,
                  whatsappSent: true,
                );
              }

              if (smsMode == SmsSendMode.direct) {
                messenger
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(content: Text(strings.entrySavedSuccess)),
                  );
                // On Android APK, send free silent background SMS via SIM card.
                smsDirectSent = await NativeMessagingService.sendSmsDirect(
                  phoneNumber: ShareService.normalizeWhatsAppPhone(farmer.phone),
                  message: smsReceiptText,
                );
                if (!smsDirectSent &&
                    ShareService.isSecureWebhookUrl(smsWebhook)) {
                  smsDirectSent = await ShareService.sendSmsReceiptViaWebhook(
                    webhookUrl: smsWebhook,
                    phoneNumber: farmer.phone,
                    message: smsReceiptText,
                    memberName: memberDisplayName,
                    memberId: farmer.cattleGroupCode,
                    dairyName: dairyDisplayName,
                    totalAmount: entry.totalCost,
                    pendingBalance: updatedPending,
                    issuedDate: entry.issuedDate,
                  );
                }
              }
              if (smsDirectSent) {
                appState.markFeedIssueMessageSent(
                  issueId: entry.id,
                  smsSent: true,
                );
              }

              final waNeedsLaunch =
                  waMode == WhatsAppSendMode.direct && !waDirectSent;
              final smsNeedsLaunch =
                  smsMode == SmsSendMode.direct && !smsDirectSent;
              final showWaPromptBtn =
                  waMode == WhatsAppSendMode.manual || waNeedsLaunch;
              final showSmsPromptBtn =
                  smsMode == SmsSendMode.manual || smsNeedsLaunch;
              final needsPromptDialog =
                  waMode == WhatsAppSendMode.manual ||
                      smsMode == SmsSendMode.manual ||
                      (waNeedsLaunch && smsNeedsLaunch);

              if (!needsPromptDialog) {
                if (waNeedsLaunch) {
                  final launched = await ShareService.shareOnWhatsApp(
                    message: receiptText,
                    phoneNumber: farmer.phone,
                  );
                  if (launched) {
                    appState.markFeedIssueMessageSent(
                      issueId: entry.id,
                      whatsappSent: true,
                    );
                  }
                  messenger
                    ..clearSnackBars()
                    ..showSnackBar(
                      SnackBar(
                        content: Text(
                          launched
                              ? strings.whatsappOpenedToast
                              : strings.whatsappUnavailableToast,
                        ),
                      ),
                    );
                } else if (smsNeedsLaunch) {
                  final launched = await ShareService.openSms(
                    message: smsReceiptText,
                    phoneNumber: farmer.phone,
                  );
                  if (launched) {
                    appState.markFeedIssueMessageSent(
                      issueId: entry.id,
                      smsSent: true,
                    );
                  }
                  messenger
                    ..clearSnackBars()
                    ..showSnackBar(
                      SnackBar(
                        content: Text(
                          launched
                              ? strings.smsOpenedToast
                              : strings.smsUnavailableToast,
                        ),
                      ),
                    );
                } else {
                  final msg = (waDirectSent && smsDirectSent)
                      ? strings.bothSentDirectlyToast
                      : (waDirectSent
                          ? strings.whatsappSentDirectlyToast
                          : strings.smsSentDirectlyToast);
                  messenger
                    ..clearSnackBars()
                    ..showSnackBar(SnackBar(content: Text(msg)));
                }
                return;
              }

              if (waDirectSent || smsDirectSent) {
                messenger
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      content: Text(
                        waDirectSent
                            ? strings.whatsappSentDirectlyToast
                            : strings.smsSentDirectlyToast,
                      ),
                    ),
                  );
              }

              // Manual Send mode (or dual fallback): show clean receipt prompt
              if (rootCtx.mounted) {
                await showDialog<void>(
                  context: rootCtx,
                  builder: (promptCtx) {
                    final scheme = Theme.of(promptCtx).colorScheme;
                    return AlertDialog(
                      title: Row(
                        children: [
                          Icon(
                            showWaPromptBtn
                                ? Icons.chat_rounded
                                : Icons.sms_rounded,
                            color: showWaPromptBtn
                                ? scheme.secondary
                                : scheme.primary,
                            size: 22,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              strings.whatsappReceiptTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      content: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              '${language == AppLanguage.marathi ? farmer.marathiName : farmer.name} (${farmer.cattleGroupCode}) • ${farmer.phone}',
                              style: Theme.of(promptCtx)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: scheme.outlineVariant,
                                ),
                              ),
                              child: Text(
                                showWaPromptBtn ? receiptText : smsReceiptText,
                                style: Theme.of(promptCtx).textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      ),
                      actionsOverflowButtonSpacing: 6,
                      actions: [
                        TextButton(
                          key: const Key('manual_whatsapp_done_btn'),
                          onPressed: () => Navigator.of(promptCtx).pop(),
                          child: Text(strings.doneBtn),
                        ),
                        if (showSmsPromptBtn)
                          OutlinedButton.icon(
                            key: const Key('manual_send_sms_btn'),
                            onPressed: () async {
                              if (!showWaPromptBtn) {
                                Navigator.of(promptCtx).pop();
                              }
                              final launched = await ShareService.openSms(
                                message: smsReceiptText,
                                phoneNumber: farmer.phone,
                              );
                              if (launched) {
                                appState.markFeedIssueMessageSent(
                                  issueId: entry.id,
                                  smsSent: true,
                                );
                              }
                              messenger
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      launched
                                          ? strings.smsOpenedToast
                                          : strings.smsUnavailableToast,
                                    ),
                                  ),
                                );
                            },
                            icon: const Icon(Icons.sms_rounded, size: 17),
                            label: Text(strings.sendSmsBtn),
                          ),
                        if (showWaPromptBtn)
                          FilledButton.icon(
                            key: const Key('manual_send_whatsapp_btn'),
                            onPressed: () async {
                              Navigator.of(promptCtx).pop();
                              final launched =
                                  await ShareService.shareOnWhatsApp(
                                message: receiptText,
                                phoneNumber: farmer.phone,
                              );
                              if (launched) {
                                appState.markFeedIssueMessageSent(
                                  issueId: entry.id,
                                  whatsappSent: true,
                                );
                              }
                              messenger
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      launched
                                          ? strings.whatsappOpenedToast
                                          : strings.whatsappUnavailableToast,
                                    ),
                                  ),
                                );
                            },
                            icon: const Icon(Icons.send_rounded, size: 17),
                            label: Text(strings.sendWhatsAppBtn),
                          ),
                      ],
                    );
                  },
                );
              }
            } else {
              setState(() => _error = res.error);
            }
          },
          child: Text(strings.saveEntry),
        ),
      ],
    );
  }
}

Future<void> showRecordPaymentDialog(
  BuildContext context, {
  String? preselectedFarmerId,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _RecordPaymentDialog(
      preselectedFarmerId: preselectedFarmerId,
    ),
  );
}

class _RecordPaymentDialog extends StatefulWidget {
  const _RecordPaymentDialog({this.preselectedFarmerId});

  final String? preselectedFarmerId;

  @override
  State<_RecordPaymentDialog> createState() => _RecordPaymentDialogState();
}

class _RecordPaymentDialogState extends State<_RecordPaymentDialog> {
  String? _farmerId;
  PaymentMode _mode = PaymentMode.upi;
  final _amountController = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    final appState = context.read<AppState>();
    final allowed = appState.allowedPaymentModes;
    if (!allowed.contains(_mode)) {
      _mode = allowed.first;
    }
    final summaries = appState.farmerMusterSummaries;
    final initial = widget.preselectedFarmerId != null
        ? summaries
            .where((s) => s.farmer.id == widget.preselectedFarmerId)
            .firstOrNull
        : summaries.where((s) => s.netPendingBalance > 0).firstOrNull ??
            summaries.firstOrNull;
    _farmerId = initial?.farmer.id;
    if (initial != null && initial.netPendingBalance > 0) {
      _amountController.text = initial.netPendingBalance.round().toString();
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final summaries = appState.farmerMusterSummaries;
    final selectedSummary =
        summaries.where((s) => s.farmer.id == _farmerId).firstOrNull;

    return AlertDialog(
      title: Text(strings.recordPaymentAction),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SearchableDropdownField<String>(
              value: _farmerId,
              labelText: strings.selectFarmer,
              prefixIcon: const Icon(Icons.person_search_rounded),
              searchHintText: strings.searchMemberOrIdHint,
              noResultsText: strings.noSearchResultsText,
              items: summaries.map((s) {
                final label = appState.language == AppLanguage.marathi
                    ? s.farmer.marathiName
                    : s.farmer.name;
                return SearchableDropdownItem(
                  value: s.farmer.id,
                  label:
                      '$label • ${AppFormatters.formatInr(s.netPendingBalance)}',
                  subtitle: '${s.farmer.cattleGroupCode} • ${s.farmer.phone}',
                  searchText:
                      '${s.farmer.cattleGroupCode} ${s.farmer.name} ${s.farmer.marathiName} ${s.farmer.phone}',
                );
              }).toList(),
              onChanged: (val) {
                final matched =
                    summaries.where((s) => s.farmer.id == val).firstOrNull;
                setState(() {
                  _farmerId = val;
                  if (matched != null && matched.netPendingBalance > 0) {
                    _amountController.text =
                        matched.netPendingBalance.round().toString();
                  }
                });
              },
            ),
            if (selectedSummary != null) ...[
              const SizedBox(height: 8),
              Text(
                '${strings.netPendingCarryForward}: ${AppFormatters.formatInr(selectedSummary.netPendingBalance)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: selectedSummary.netPendingBalance > 0
                          ? Theme.of(context).colorScheme.tertiary
                          : Theme.of(context).colorScheme.secondary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              key: const Key('payment_amount_field'),
              controller: _amountController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: strings.amountLabel,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            if (selectedSummary != null &&
                selectedSummary.netPendingBalance > 0) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ActionChip(
                    key: const Key('payment_quick_full_chip'),
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      '${strings.fullAmountChip} (${AppFormatters.formatInr(selectedSummary.netPendingBalance)})',
                    ),
                    onPressed: () {
                      setState(() {
                        _amountController.text = selectedSummary
                            .netPendingBalance
                            .round()
                            .toString();
                        _error = null;
                      });
                    },
                  ),
                  ActionChip(
                    key: const Key('payment_quick_half_chip'),
                    visualDensity: VisualDensity.compact,
                    label: Text(strings.halfAmountChip),
                    onPressed: () {
                      final half =
                          (selectedSummary.netPendingBalance / 2).round();
                      setState(() {
                        _amountController.text = '$half';
                        _error = null;
                      });
                    },
                  ),
                  ActionChip(
                    key: const Key('payment_quick_clear_chip'),
                    visualDensity: VisualDensity.compact,
                    label: Text(strings.clearChip),
                    onPressed: () {
                      setState(() {
                        _amountController.clear();
                        _error = null;
                      });
                    },
                  ),
                ],
              ),
              Builder(
                builder: (context) {
                  final payingNow =
                      double.tryParse(_amountController.text.trim()) ?? 0;
                  final remaining = (selectedSummary.netPendingBalance -
                          payingNow)
                      .clamp(0.0, double.infinity);
                  final isFull = payingNow > 0 && remaining <= 0.01;
                  final scheme = Theme.of(context).colorScheme;
                  final boxBg = isFull
                      ? scheme.secondaryContainer.withValues(alpha: 0.65)
                      : scheme.tertiaryContainer.withValues(alpha: 0.65);
                  final boxFg = isFull
                      ? scheme.onSecondaryContainer
                      : scheme.onTertiaryContainer;
                  final accent =
                      isFull ? scheme.secondary : scheme.tertiary;

                  return Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: AnimatedContainer(
                      key: const Key('payment_remaining_preview'),
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: boxBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  strings.payingNowLabel,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(color: boxFg),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                AppFormatters.formatInr(
                                  payingNow < 0 ? 0 : payingNow,
                                ),
                                style: Theme.of(context)
                                    .textTheme
                                    .labelLarge
                                    ?.copyWith(
                                      color: boxFg,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  isFull
                                      ? strings.accountSettledLabel
                                      : strings.remainingPendingLabel,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelMedium
                                      ?.copyWith(
                                        color: boxFg,
                                        fontWeight: FontWeight.w800,
                                      ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                AppFormatters.formatInr(remaining),
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(
                                      color: accent,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
            const SizedBox(height: 12),
            Text(
              strings.paymentModeLabel,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: appState.allowedPaymentModes.map((mode) {
                return ChoiceChip(
                  label: Text(strings.paymentModeLabelOf(mode)),
                  selected: _mode == mode,
                  onSelected: (_) => setState(() => _mode = mode),
                );
              }).toList(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: () {
            final amt = double.tryParse(_amountController.text.trim()) ?? 0;
            if (_farmerId == null || amt <= 0) {
              setState(() => _error = strings.invalidInputError);
              return;
            }
            final prevPending = selectedSummary?.netPendingBalance ?? 0;
            final ok = appState.recordPayment(
              farmerId: _farmerId!,
              amount: amt,
              mode: _mode,
            );
            if (ok) {
              final remainingAfter =
                  (prevPending - amt).clamp(0.0, double.infinity);
              final toast = prevPending > 0 && remainingAfter > 0.01
                  ? '${strings.paymentPartialSavedToast} ${AppFormatters.formatInr(remainingAfter)}'
                  : (prevPending > 0
                      ? strings.paymentFullSavedToast
                      : strings.entrySavedSuccess);
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(toast)),
              );
            } else {
              setState(() => _error = strings.invalidInputError);
            }
          },
          child: Text(strings.saveEntry),
        ),
      ],
    );
  }
}

Future<void> showRestockFeedDialog(BuildContext context, FeedItem feedItem) {
  return showDialog<void>(
    context: context,
    builder: (_) => _RestockFeedDialog(feedItem: feedItem),
  );
}

class _RestockFeedDialog extends StatefulWidget {
  const _RestockFeedDialog({required this.feedItem});

  final FeedItem feedItem;

  @override
  State<_RestockFeedDialog> createState() => _RestockFeedDialogState();
}

class _RestockFeedDialogState extends State<_RestockFeedDialog> {
  final _qtyController = TextEditingController();
  final _rateController = TextEditingController();
  final _noteController = TextEditingController();
  bool _submitted = false;
  String? _error;

  @override
  void dispose() {
    _qtyController.dispose();
    _rateController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final isMr = appState.language == AppLanguage.marathi;
    final feedName = isMr ? widget.feedItem.nameMr : widget.feedItem.nameEn;

    return AlertDialog(
      title: Text('${strings.restockAction}: $feedName'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${strings.remainingStock}: ${AppFormatters.formatQty(widget.feedItem.stockQty)}',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _qtyController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText:
                    '${strings.addStockQtyLabel} (${strings.feedUnitDisplay(widget.feedItem.unit, widget.feedItem.unitWeightKg)})',
                border: const OutlineInputBorder(),
                errorText: _submitted &&
                        (double.tryParse(_qtyController.text.trim()) ?? 0) <= 0
                    ? strings.invalidInputError
                    : null,
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _rateController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: strings.newRateOptionalLabel,
                hintText:
                    AppFormatters.formatInr(widget.feedItem.activeUnitPrice),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('restock_note_field'),
              controller: _noteController,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: isMr
                    ? 'नोंद / पुरवठादार (ऐच्छिक)'
                    : 'Note / Supplier (optional)',
                hintText: isMr ? 'उदा. बिल नं. किंवा कंपनी नाव' : 'e.g. Bill no. or supplier',
                border: const OutlineInputBorder(),
              ),
            ),
            if (widget.feedItem.stockQty > 0) ...[
              const SizedBox(height: 8),
              Text(
                strings.oldRateActiveNote,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: () async {
            final qty = double.tryParse(_qtyController.text.trim()) ?? 0;
            final rate = double.tryParse(_rateController.text.trim());
            final note = _noteController.text.trim();
            if (qty <= 0) {
              setState(() {
                _submitted = true;
                _error = strings.invalidInputError;
              });
              return;
            }
            final summary =
                '${widget.feedItem.nameEn}\n+${AppFormatters.formatQty(qty)} (${strings.feedUnitDisplay(widget.feedItem.unit, widget.feedItem.unitWeightKg)})'
                '${rate != null ? ' @ ${AppFormatters.formatInr(rate)}' : ''}'
                '${note.isNotEmpty ? '\n$note' : ''}';
            final confirmed = await _confirmDualStepAction(
              context,
              appState: appState,
              actionLabel: strings.restockAction,
              summaryText: summary,
              step1Key: const Key('restock_step1_continue'),
              step2CheckboxKey: const Key('restock_step2_checkbox'),
              step2ConfirmKey: const Key('restock_step2_confirm'),
            );
            if (!confirmed || !context.mounted) return;

            final ok = appState.restockFeed(
              feedItemId: widget.feedItem.id,
              quantityToAdd: qty,
              newUnitPrice: rate,
              note: note,
            );
            if (ok) {
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(strings.entrySavedSuccess)),
              );
            } else {
              setState(() => _error = strings.invalidInputError);
            }
          },
          child: Text(strings.saveEntry),
        ),
      ],
    );
  }
}

Future<void> showAddFeedTypeDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _AddFeedTypeDialog(),
  );
}

class _AddFeedTypeDialog extends StatefulWidget {
  const _AddFeedTypeDialog();

  @override
  State<_AddFeedTypeDialog> createState() => _AddFeedTypeDialogState();
}

class _AddFeedTypeDialogState extends State<_AddFeedTypeDialog> {
  String? _categoryId;
  final _nameController = TextEditingController();
  final _kgController = TextEditingController();
  final _stockController = TextEditingController();
  final _rateController = TextEditingController();
  final _thresholdController = TextEditingController(text: '10');
  bool _submitted = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _kgController.dispose();
    _stockController.dispose();
    _rateController.dispose();
    _thresholdController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final categories = appState.tenantFeedCategories;
    final effectiveCategoryId = (_categoryId != null &&
            categories.any((c) => c.id == _categoryId))
        ? _categoryId
        : null;
    final selectedCategory = categories
        .where((c) => c.id == effectiveCategoryId)
        .firstOrNull;
    final kgVal = double.tryParse(_kgController.text.trim()) ?? 0;
    final qtyVal = double.tryParse(_stockController.text.trim()) ?? 0;
    final rateVal = double.tryParse(_rateController.text.trim()) ?? 0;

    return AlertDialog(
      title: Text(strings.addFeedTypeAction),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameController,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: strings.feedNameLabel,
                border: const OutlineInputBorder(),
                errorText: _submitted && _nameController.text.trim().isEmpty
                    ? strings.invalidInputError
                    : null,
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 10),
            if (categories.isNotEmpty)
              SearchableDropdownField<String>(
                key: const Key('add_feed_category_dropdown'),
                value: effectiveCategoryId,
                labelText: strings.feedCategoryLabel,
                prefixIcon: const Icon(Icons.category_outlined),
                searchHintText: strings.searchDropdownHint,
                noResultsText: strings.noSearchResultsText,
                errorText: _submitted && effectiveCategoryId == null
                    ? strings.invalidInputError
                    : null,
                items: categories
                    .map(
                      (c) => SearchableDropdownItem(
                        value: c.id,
                        label: appState.categoryDisplayName(c),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _categoryId = value;
                      _error = null;
                    });
                  }
                },
              ),
            const SizedBox(height: 10),
            TextField(
              controller: _kgController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: strings.kgPerUnitLabel,
                border: const OutlineInputBorder(),
                errorText: _submitted && kgVal <= 0
                    ? strings.invalidInputError
                    : null,
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _stockController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: strings.stockQtyUnitsLabel,
                border: const OutlineInputBorder(),
                errorText: _submitted &&
                        (double.tryParse(_stockController.text.trim()) ?? -1) <
                            0
                    ? strings.invalidInputError
                    : null,
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _rateController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: strings.ratePerSingleGonLabel,
                border: const OutlineInputBorder(),
                errorText: _submitted && rateVal <= 0
                    ? strings.invalidInputError
                    : null,
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('add_feed_threshold_field'),
              controller: _thresholdController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: strings.lowStockThresholdLabel,
                prefixIcon: const Icon(Icons.notifications_active_outlined),
                border: const OutlineInputBorder(),
                helperText: strings.setAlertChipLabel,
                errorText: _submitted &&
                        _thresholdController.text.trim().isNotEmpty &&
                        ((double.tryParse(_thresholdController.text.trim()) ??
                                -1) <
                            0)
                    ? strings.invalidInputError
                    : null,
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            if (qtyVal > 0 && kgVal > 0 && rateVal > 0) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .primaryContainer
                      .withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${AppFormatters.formatQty(qtyVal)} × ${AppFormatters.formatQty(kgVal)} kg (${AppFormatters.formatQty(qtyVal * kgVal)} kg) • ${AppFormatters.formatInr(qtyVal * rateVal)}',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onPrimaryContainer,
                      ),
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: () {
            final kg = double.tryParse(_kgController.text.trim()) ?? 0;
            final rate = double.tryParse(_rateController.text.trim()) ?? 0;
            final stock = double.tryParse(_stockController.text.trim()) ?? -1;
            final thresholdText = _thresholdController.text.trim();
            final threshold = thresholdText.isEmpty
                ? 0.0
                : (double.tryParse(thresholdText) ?? -1);
            final feedName = _nameController.text.trim();
            if (feedName.isEmpty ||
                (categories.isNotEmpty && selectedCategory == null) ||
                kg <= 0 ||
                rate <= 0 ||
                stock < 0 ||
                threshold < 0) {
              setState(() {
                _submitted = true;
                _error = strings.invalidInputError;
              });
              return;
            }
            final ok = appState.addFeedItem(
              type: selectedCategory?.legacyType ?? FeedType.pellets,
              categoryId: selectedCategory?.id,
              categoryName: selectedCategory != null
                  ? appState.categoryDisplayName(selectedCategory)
                  : '',
              nameEn: feedName,
              nameMr: feedName,
              unit: FeedUnit.bag50Kg,
              unitWeightKg: kg,
              unitPrice: rate,
              initialStock: stock,
              lowStockThreshold: threshold,
            );
            if (ok) {
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(strings.entrySavedSuccess)),
              );
            } else {
              setState(() => _error = strings.invalidInputError);
            }
          },
          child: Text(strings.saveEntry),
        ),
      ],
    );
  }
}

Future<void> showAddFarmerDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _AddEditFarmerDialog(),
  );
}

Future<void> showEditFarmerDialog(
  BuildContext context,
  FarmerAccount farmer,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _AddEditFarmerDialog(farmer: farmer),
  );
}

String _stripMemberPrefix(String raw) {
  var cleaned = raw.trim();
  while (true) {
    final upper = cleaned.toUpperCase();
    if (upper.startsWith('MEM-')) {
      cleaned = cleaned.substring(4).trim();
    } else if (upper.startsWith('M-')) {
      cleaned = cleaned.substring(2).trim();
    } else {
      break;
    }
  }
  return cleaned;
}

String _formatMemberCode(String rawInput) {
  final cleaned = _stripMemberPrefix(rawInput);
  if (cleaned.isEmpty) return '';
  return 'M-$cleaned';
}

class _AddEditFarmerDialog extends StatefulWidget {
  const _AddEditFarmerDialog({this.farmer});

  final FarmerAccount? farmer;

  @override
  State<_AddEditFarmerDialog> createState() => _AddEditFarmerDialogState();
}

class _AddEditFarmerDialogState extends State<_AddEditFarmerDialog> {
  final _nameController = TextEditingController();
  final _codeController = TextEditingController();
  final _phoneController = TextEditingController();
  String? _error;

  bool get _isEditing => widget.farmer != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.farmer;
    if (existing != null) {
      final lang = context.read<AppState>().language;
      _nameController.text =
          (lang == AppLanguage.marathi &&
                  existing.marathiName.trim().isNotEmpty)
              ? existing.marathiName
              : existing.name;
      _phoneController.text = existing.phone;
      _codeController.text = _stripMemberPrefix(existing.cattleGroupCode);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final candidateCode = _formatMemberCode(_codeController.text);
    final duplicateMember = appState.findMemberByCode(
      candidateCode,
      excludeFarmerId: widget.farmer?.id,
    );
    final dupName = duplicateMember == null
        ? ''
        : (appState.language == AppLanguage.marathi
            ? duplicateMember.marathiName
            : duplicateMember.name);
    final duplicateErrorText = duplicateMember != null
        ? strings.duplicateMemberIdError(candidateCode, dupName)
        : null;

    return AlertDialog(
      title: Text(
        _isEditing ? strings.editMemberAction : strings.addMemberAction,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('member_id_input'),
              controller: _codeController,
              decoration: InputDecoration(
                labelText: strings.memberIdLabel,
                floatingLabelBehavior: FloatingLabelBehavior.always,
                prefixText: 'M-',
                prefixStyle: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                prefixIcon: const Icon(Icons.badge_outlined),
                errorText: duplicateErrorText,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: strings.memberNameLabel,
                prefixIcon: const Icon(Icons.person_outline_rounded),
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: strings.whatsappNoLabel,
                prefixIcon: const Icon(Icons.phone_outlined),
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: duplicateMember != null
              ? null
              : () {
                  final memberName = _nameController.text.trim();
                  if (memberName.isEmpty ||
                      candidateCode.isEmpty ||
                      _phoneController.text.trim().isEmpty) {
                    setState(() => _error = strings.invalidInputError);
                    return;
                  }
                  final existingMatch = appState.findMemberByCode(
                    candidateCode,
                    excludeFarmerId: widget.farmer?.id,
                  );
                  if (existingMatch != null) {
                    setState(() => _error = duplicateErrorText);
                    return;
                  }
                  final ok = _isEditing
                      ? appState.updateFarmer(
                          farmerId: widget.farmer!.id,
                          name: memberName,
                          marathiName: memberName,
                          cattleGroupCode: candidateCode,
                          phone: _phoneController.text,
                        )
                      : appState.addFarmer(
                          name: memberName,
                          marathiName: memberName,
                          cattleGroupCode: candidateCode,
                          phone: _phoneController.text,
                        );
                  if (ok) {
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          _isEditing
                              ? strings.memberUpdatedToast
                              : strings.entrySavedSuccess,
                        ),
                      ),
                    );
                  } else {
                    setState(() => _error = strings.invalidInputError);
                  }
                },
          child: Text(strings.saveEntry),
        ),
      ],
    );
  }
}

Future<void> showManageFeedCategoriesDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _ManageFeedCategoriesDialog(),
  );
}

class _ManageFeedCategoriesDialog extends StatefulWidget {
  const _ManageFeedCategoriesDialog();

  @override
  State<_ManageFeedCategoriesDialog> createState() =>
      _ManageFeedCategoriesDialogState();
}

class _ManageFeedCategoriesDialogState
    extends State<_ManageFeedCategoriesDialog> {
  final _addController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _addController.dispose();
    super.dispose();
  }

  Future<void> _renameCategory(
    BuildContext context,
    FeedCategory category,
  ) async {
    final appState = context.read<AppState>();
    final strings = appState.strings;
    final editCtrl = TextEditingController(
      text: appState.categoryDisplayName(category),
    );
    String? dialogError;
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Text(strings.editFeedCategoryTitle),
              content: TextField(
                key: const Key('edit_feed_type_input'),
                controller: editCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: strings.feedCategoryNameLabel,
                  errorText: dialogError,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) {
                  if (dialogError != null) {
                    setDialogState(() => dialogError = null);
                  }
                },
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(),
                  child: Text(strings.cancel),
                ),
                FilledButton(
                  key: const Key('save_edit_feed_type_btn'),
                  onPressed: () {
                    final newName = editCtrl.text.trim();
                    if (newName.isEmpty) {
                      setDialogState(
                        () => dialogError = strings.invalidInputError,
                      );
                      return;
                    }
                    final ok = appState.updateFeedCategory(category.id, newName);
                    if (!ok) {
                      setDialogState(
                        () => dialogError = strings.duplicateCategoryError,
                      );
                      return;
                    }
                    Navigator.of(dialogCtx).pop();
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(content: Text(strings.feedCategoryUpdatedToast)),
                      );
                  },
                  child: Text(strings.saveEntry),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _deleteCategory(
    BuildContext context,
    FeedCategory category,
  ) async {
    final appState = context.read<AppState>();
    final strings = appState.strings;
    final scheme = Theme.of(context).colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          title: Text(strings.deleteFeedCategoryTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                appState.categoryDisplayName(category),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(strings.deleteFeedCategoryMessage),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: Text(strings.cancel),
            ),
            FilledButton(
              key: const Key('confirm_delete_feed_type_btn'),
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
              ),
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: Text(strings.confirm),
            ),
          ],
        );
      },
    );
    if (confirmed == true && context.mounted) {
      appState.deleteFeedCategory(category.id);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(strings.feedCategoryDeletedToast)),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final scheme = Theme.of(context).colorScheme;
    final categories = appState.tenantFeedCategories;

    return AlertDialog(
      title: Text(strings.manageFeedTypesTitle),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('new_feed_type_input'),
                    controller: _addController,
                    decoration: InputDecoration(
                      labelText: strings.feedCategoryNameLabel,
                      border: const OutlineInputBorder(),
                      isDense: true,
                      errorText: _error,
                    ),
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  key: const Key('add_feed_type_btn'),
                  onPressed: () {
                    final name = _addController.text.trim();
                    if (name.isEmpty) {
                      setState(() => _error = strings.invalidInputError);
                      return;
                    }
                    final ok = appState.addFeedCategory(name);
                    if (!ok) {
                      setState(() => _error = strings.duplicateCategoryError);
                      return;
                    }
                    _addController.clear();
                    setState(() => _error = null);
                  },
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(strings.addBtn),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: categories.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final cat = categories[index];
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      appState.categoryDisplayName(cat),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          key: Key('edit_feed_type_${cat.id}'),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () => _renameCategory(context, cat),
                        ),
                        IconButton(
                          key: Key('delete_feed_type_${cat.id}'),
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: scheme.error,
                          ),
                          onPressed: () => _deleteCategory(context, cat),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.confirm),
        ),
      ],
    );
  }
}

Future<bool> _confirmDualStepAction(
  BuildContext context, {
  required AppState appState,
  required String actionLabel,
  required String summaryText,
  required Key step1Key,
  required Key step2CheckboxKey,
  required Key step2ConfirmKey,
}) async {
  final strings = appState.strings;
  var verified = false;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: Text(actionLabel),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(summaryText),
              const SizedBox(height: 10),
              CheckboxListTile(
                key: step2CheckboxKey,
                value: verified,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                onChanged: (val) =>
                    setDialogState(() => verified = val ?? false),
                title: Text(
                  strings.confirmActionCheckbox,
                  style: Theme.of(dialogCtx).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            key: step2ConfirmKey,
            onPressed:
                verified ? () => Navigator.of(dialogCtx).pop(true) : null,
            child: Text(strings.confirm),
          ),
        ],
      ),
    ),
  );
  return confirmed == true;
}

Future<void> showSetStockAlertDialog(BuildContext context, FeedItem feedItem) {
  return showDialog<void>(
    context: context,
    builder: (_) => _SetStockAlertDialog(feedItem: feedItem),
  );
}

class _SetStockAlertDialog extends StatefulWidget {
  const _SetStockAlertDialog({required this.feedItem});

  final FeedItem feedItem;

  @override
  State<_SetStockAlertDialog> createState() => _SetStockAlertDialogState();
}

class _SetStockAlertDialogState extends State<_SetStockAlertDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: AppFormatters.formatQty(widget.feedItem.lowStockThreshold),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final feed = widget.feedItem;
    final feedName =
        appState.language == AppLanguage.marathi ? feed.nameMr : feed.nameEn;
    final parsed = double.tryParse(_controller.text.trim());
    final previewThreshold = (parsed != null && parsed >= 0)
        ? parsed
        : feed.lowStockThreshold;
    final previewIsLow = feed.stockQty <= previewThreshold;
    final previewColors = AppTheme.stockStatusColors(
      scheme,
      isLowStock: previewIsLow,
    );

    return AlertDialog(
      title: Row(
        children: [
          Icon(
            Icons.notifications_active_rounded,
            color: previewColors.barFill,
            size: 22,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              strings.setStockAlertTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              feedName,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${strings.remainingStock}: ${AppFormatters.formatQty(feed.stockQty)} • ${strings.peakStockPrefix} ${AppFormatters.formatQty(feed.effectiveStockCapacity)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('single_stock_alert_field'),
              controller: _controller,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: strings.lowStockThresholdLabel,
                prefixIcon: const Icon(Icons.notifications_outlined),
                border: const OutlineInputBorder(),
                errorText: _error,
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: previewColors.badgeBackground.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedProgressBar(
                    progress: feed.stockFillRatio,
                    fillColor: previewColors.barFill,
                    trackColor: scheme.surface.withValues(alpha: 0.8),
                    height: 7,
                    duration: const Duration(milliseconds: 250),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    strings.stockAlertHelpText,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: previewColors.badgeForeground,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(
          key: const Key('single_stock_alert_save_btn'),
          onPressed: () {
            final raw = _controller.text.trim();
            final value = raw.isEmpty ? 0.0 : double.tryParse(raw);
            if (value == null || value < 0) {
              setState(() => _error = strings.invalidInputError);
              return;
            }
            final ok = appState.updateLowStockThreshold(
              feedItemId: feed.id,
              lowStockThreshold: value,
            );
            if (ok) {
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(content: Text(strings.stockAlertSavedToast)),
                );
            } else {
              setState(() => _error = strings.invalidInputError);
            }
          },
          child: Text(strings.saveEntry),
        ),
      ],
    );
  }
}

Future<void> showManageStockAlertsDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _ManageStockAlertsDialog(),
  );
}

class _ManageStockAlertsDialog extends StatefulWidget {
  const _ManageStockAlertsDialog();

  @override
  State<_ManageStockAlertsDialog> createState() =>
      _ManageStockAlertsDialogState();
}

class _ManageStockAlertsDialogState extends State<_ManageStockAlertsDialog> {
  final Map<String, TextEditingController> _controllers = {};
  bool _showAllFeeds = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final feeds = context.read<AppState>().tenantFeeds;
    for (final feed in feeds) {
      _controllers[feed.id] = TextEditingController(
        text: AppFormatters.formatQty(feed.lowStockThreshold),
      );
    }
    _showAllFeeds = !feeds.any((f) => f.isLowStock);
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isMr = appState.language == AppLanguage.marathi;
    final feeds = List<FeedItem>.from(appState.tenantFeeds)
      ..sort((a, b) {
        final aLow = a.isLowStock ? 0 : 1;
        final bLow = b.isLowStock ? 0 : 1;
        if (aLow != bLow) return aLow.compareTo(bLow);
        return a.stockFillRatio.compareTo(b.stockFillRatio);
      });
    final lowFeeds = feeds.where((f) => f.isLowStock).toList();
    final visibleFeeds = _showAllFeeds ? feeds : lowFeeds;
    final bagsWord = isMr ? 'बॅग' : 'Bags';
    final headerColors = AppTheme.stockStatusColors(
      scheme,
      isLowStock: lowFeeds.isNotEmpty,
    );

    return AlertDialog(
      key: const Key('manage_stock_alerts_dialog'),
      title: Row(
        children: [
          Icon(
            lowFeeds.isNotEmpty
                ? Icons.warning_amber_rounded
                : Icons.notifications_active_rounded,
            color: headerColors.barFill,
            size: 22,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              strings.manageStockAlertsTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: feeds.isEmpty
            ? Text(strings.noFeedsForAlertText)
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (lowFeeds.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(10),
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: scheme.secondaryContainer.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.check_circle_rounded,
                              size: 18,
                              color: scheme.secondary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                isMr
                                    ? 'सध्या सर्व पशुखाद्य साठा पुरेसा आहे!'
                                    : 'All feed stock levels are healthy!',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: scheme.onSecondaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    SegmentedButton<bool>(
                      key: const Key('stock_alerts_filter_switcher'),
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: false,
                          label: Text(
                            isMr
                                ? 'कमी साठा (${lowFeeds.length})'
                                : 'Low Stock (${lowFeeds.length})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        ButtonSegment(
                          value: true,
                          label: Text(
                            isMr
                                ? 'सर्व साठा (${feeds.length})'
                                : 'All Stock (${feeds.length})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      selected: {_showAllFeeds},
                      onSelectionChanged: (sel) =>
                          setState(() => _showAllFeeds = sel.first),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      strings.stockAlertHelpText,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (visibleFeeds.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          isMr
                              ? 'सध्या कोणताही कमी साठा नाही.'
                              : 'No low stock items right now.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    else
                      for (final feed in visibleFeeds) ...[
                        Builder(
                          builder: (context) {
                            final controller = _controllers.putIfAbsent(
                              feed.id,
                              () => TextEditingController(
                                text: AppFormatters.formatQty(
                                  feed.lowStockThreshold,
                                ),
                              ),
                            );
                            final name = isMr ? feed.nameMr : feed.nameEn;
                            final val = double.tryParse(controller.text.trim());
                            final isLow = feed.stockQty <=
                                ((val != null && val >= 0)
                                    ? val
                                    : feed.lowStockThreshold);
                            final colors = AppTheme.stockStatusColors(
                              scheme,
                              isLowStock: isLow,
                            );
                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: isLow
                                    ? scheme.errorContainer.withValues(alpha: 0.22)
                                    : scheme.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isLow
                                      ? colors.barFill.withValues(alpha: 0.5)
                                      : scheme.outlineVariant.withValues(alpha: 0.7),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodyMedium
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            Text(
                                              '${strings.remainingStock}: ${AppFormatters.formatQty(feed.stockQty)} $bagsWord',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.labelSmall
                                                  ?.copyWith(
                                                color: colors.text,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      SizedBox(
                                        width: 96,
                                        child: TextField(
                                          key: Key('manage_alert_field_${feed.id}'),
                                          controller: controller,
                                          keyboardType:
                                              const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                          decoration: InputDecoration(
                                            isDense: true,
                                            labelText: strings.alertAtPrefix,
                                            border: const OutlineInputBorder(),
                                          ),
                                          onChanged: (_) =>
                                              setState(() => _error = null),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  AnimatedProgressBar(
                                    progress: feed.stockFillRatio,
                                    fillColor: colors.barFill,
                                    trackColor: scheme.surfaceContainerHighest,
                                    height: 5,
                                  ),
                                  if (isLow) ...[
                                    const SizedBox(height: 6),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: OutlinedButton.icon(
                                        key: Key('low_alert_restock_btn_${feed.id}'),
                                        style: OutlinedButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                        ),
                                        onPressed: () {
                                          final rootCtx =
                                              Navigator.of(context).context;
                                          Navigator.of(context).pop();
                                          showRestockFeedDialog(rootCtx, feed);
                                        },
                                        icon: const Icon(
                                          Icons.add_box_rounded,
                                          size: 14,
                                        ),
                                        label: Text(strings.restockAction),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    if (_error != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _error!,
                        style: TextStyle(color: scheme.error),
                      ),
                    ],
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        if (feeds.isNotEmpty)
          FilledButton(
            key: const Key('manage_stock_alerts_save_btn'),
            onPressed: () {
              final updates = <String, double>{};
              for (final feed in feeds) {
                final raw = (_controllers[feed.id]?.text ?? '').trim();
                final parsed = raw.isEmpty ? 0.0 : double.tryParse(raw);
                if (parsed == null || parsed < 0) {
                  setState(() => _error = strings.invalidInputError);
                  return;
                }
                updates[feed.id] = parsed;
              }
              var allOk = true;
              for (final entry in updates.entries) {
                final ok = appState.updateLowStockThreshold(
                  feedItemId: entry.key,
                  lowStockThreshold: entry.value,
                );
                if (!ok) allOk = false;
              }
              if (allOk) {
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(content: Text(strings.stockAlertSavedToast)),
                  );
              } else {
                setState(() => _error = strings.invalidInputError);
              }
            },
            child: Text(strings.saveEntry),
          ),
      ],
    );
  }
}
