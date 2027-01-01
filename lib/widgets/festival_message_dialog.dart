import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_preferences.dart';
import '../models/feed_models.dart';
import '../services/native_messaging_service.dart';
import '../services/share_service.dart';
import '../state/app_state.dart';
import 'animated_ui.dart';

Future<void> showFestivalMessageDialog(
  BuildContext context, {
  required FestivalChannel channel,
  String webhookUrlOverride = '',
  Future<void> Function(Duration delay)? delayFn,
}) {
  final appState = context.read<AppState>();
  final allowed = channel == FestivalChannel.sms
      ? appState.isSmsFestivalEnabled
      : appState.isWhatsAppFestivalEnabled;
  if (!allowed) {
    final isMr = appState.language == AppLanguage.marathi;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            isMr
                ? 'सण मेसेज सुपर अ‍ॅडमिनने या डेअरीसाठी बंद केला आहे.'
                : 'Festival Msg is disabled by Super Admin for this dairy.',
          ),
        ),
      );
    return Future<void>.value();
  }
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.5),
    transitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (_, _, _) => _FestivalMessageDialog(
      channel: channel,
      webhookUrlOverride: webhookUrlOverride,
      delayFn: delayFn,
    ),
    transitionBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _FestivalMessageDialog extends StatefulWidget {
  const _FestivalMessageDialog({
    required this.channel,
    required this.webhookUrlOverride,
    this.delayFn,
  });

  final FestivalChannel channel;
  final String webhookUrlOverride;
  final Future<void> Function(Duration delay)? delayFn;

  @override
  State<_FestivalMessageDialog> createState() => _FestivalMessageDialogState();
}

enum _DialogPhase { compose, autoSending, manualQueue, summary }

class _FestivalMessageDialogState extends State<_FestivalMessageDialog>
    with WidgetsBindingObserver {
  late final TextEditingController _msgController;
  final ScrollController _presetScrollController = ScrollController();
  late int _delaySeconds;
  _DialogPhase _phase = _DialogPhase.compose;
  String? _errorText;
  bool _cancelRequested = false;
  bool _nativePermissionReady = false;
  bool _localScriptReady = false;
  FestivalSendProgress? _progress;

  // Manual queue state
  List<({FarmerAccount member, String normalizedPhone})> _manualTargets =
      const [];
  List<FestivalRecipientResult> _manualResults = [];
  int _manualIndex = 0;

  bool get _isSms => widget.channel == FestivalChannel.sms;

  String get _customWebhookUrl {
    final override = widget.webhookUrlOverride.trim();
    if (override.isNotEmpty) return override;
    final state = context.read<AppState>();
    return (_isSms ? state.smsWebhookUrl : state.whatsappWebhookUrl).trim();
  }

  String get _effectiveWebhookUrl {
    final custom = _customWebhookUrl;
    if (custom.isNotEmpty) return custom;
    return _isSms
        ? ShareService.defaultSmsScriptUrl
        : ShareService.defaultWhatsAppScriptUrl;
  }

  @override
  void initState() {
    super.initState();
    final appState = context.read<AppState>();
    final saved = _isSms
        ? appState.smsFestivalMessage
        : appState.whatsappFestivalMessage;
    _msgController = TextEditingController(
      text: saved.trim().isNotEmpty
          ? saved
          : ShareService.defaultMarathiFestivalTemplate,
    );
    _delaySeconds = _isSms
        ? appState.smsFestivalDelaySeconds
        : appState.whatsappFestivalDelaySeconds;
    WidgetsBinding.instance.addObserver(this);
    _checkLocalScript();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkLocalScript();
    }
  }

  Future<void> _checkLocalScript() async {
    final nativeReady = _isSms
        ? await NativeMessagingService.isSmsPermissionGranted()
        : await NativeMessagingService.isWhatsAppAutoSendEnabled();
    final ready = nativeReady ||
        await ShareService.isLocalScriptAutoSendReady(widget.channel);
    if (!mounted) return;
    setState(() {
      _nativePermissionReady = nativeReady;
      _localScriptReady = ready;
    });
  }

  Future<void> _requestNativePermission() async {
    if (_isSms) {
      final granted = await NativeMessagingService.requestSmsPermission();
      if (!mounted) return;
      setState(() {
        _nativePermissionReady = granted;
        if (granted) _localScriptReady = true;
      });
    } else {
      await NativeMessagingService.openAccessibilitySettings();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cancelRequested = true;
    _presetScrollController.dispose();
    _msgController.dispose();
    super.dispose();
  }

  void _insertToken(String token) {
    final text = _msgController.text;
    final sel = _msgController.selection;
    final start = sel.isValid && sel.start >= 0 ? sel.start : text.length;
    final end = sel.isValid && sel.end >= 0 ? sel.end : text.length;
    final updated = text.replaceRange(start, end, token);
    _msgController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + token.length),
    );
    setState(() => _errorText = null);
  }

  void _saveTemplateOnly() {
    final appState = context.read<AppState>();
    final strings = appState.strings;
    final msg = _msgController.text.trim();
    if (msg.isEmpty) {
      setState(() => _errorText = strings.festivalEmptyMessageError);
      return;
    }
    appState.saveFestivalMessage(isSms: _isSms, message: msg);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(strings.festivalTemplateSavedToast)),
      );
  }

  Future<void> _startAutoBroadcast() async {
    final appState = context.read<AppState>();
    final strings = appState.strings;
    final msg = _msgController.text.trim();
    if (msg.isEmpty) {
      setState(() => _errorText = strings.festivalEmptyMessageError);
      return;
    }
    final prepared = ShareService.prepareFestivalRecipients(appState.tenantFarmers);
    if (prepared.valid.isEmpty) {
      setState(() => _errorText = strings.festivalNoMembersError);
      return;
    }

    appState.saveFestivalMessage(isSms: _isSms, message: msg);
    setState(() {
      _errorText = null;
      _cancelRequested = false;
      _phase = _DialogPhase.autoSending;
      _progress = FestivalSendProgress(
        total: prepared.valid.length,
        processed: 0,
        sent: 0,
        failed: 0,
        skipped: prepared.skipped.length,
        results: prepared.skipped,
      );
    });

    final result = await ShareService.sendFestivalBroadcast(
      channel: widget.channel,
      webhookUrl: _effectiveWebhookUrl,
      template: msg,
      members: appState.tenantFarmers,
      tenant: appState.activeTenant,
      fallbackDairyName: strings.appTitle,
      baseDelay: Duration(seconds: _delaySeconds),
      isCancelled: () => _cancelRequested || !mounted,
      delayFn: widget.delayFn ?? ShareService.debugFestivalDelayFn,
      addJitter: widget.delayFn == null &&
          ShareService.debugFestivalDelayFn == null,
      onProgress: (progress) {
        if (!mounted) return;
        setState(() => _progress = progress);
      },
    );

    if (!mounted) return;
    setState(() {
      _progress = result;
      _phase = _DialogPhase.summary;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            result.cancelled
                ? strings.festivalCancelledToast
                : strings.festivalCompleteToast,
          ),
        ),
      );
  }

  void _startManualQueue() {
    final appState = context.read<AppState>();
    final strings = appState.strings;
    final msg = _msgController.text.trim();
    if (msg.isEmpty) {
      setState(() => _errorText = strings.festivalEmptyMessageError);
      return;
    }
    final prepared = ShareService.prepareFestivalRecipients(appState.tenantFarmers);
    if (prepared.valid.isEmpty) {
      setState(() => _errorText = strings.festivalNoMembersError);
      return;
    }
    appState.saveFestivalMessage(isSms: _isSms, message: msg);
    setState(() {
      _errorText = null;
      _manualTargets = prepared.valid;
      _manualResults = List<FestivalRecipientResult>.from(prepared.skipped);
      _manualIndex = 0;
      _phase = _DialogPhase.manualQueue;
    });
  }

  void _finishManualQueue({bool cancelled = false}) {
    final sentCount = _manualResults
        .where((r) => r.status == FestivalRecipientStatus.sent)
        .length;
    final failedCount = _manualResults
        .where((r) => r.status == FestivalRecipientStatus.failed)
        .length;
    final skippedCount = _manualResults
        .where((r) => r.status == FestivalRecipientStatus.skipped)
        .length;
    setState(() {
      _progress = FestivalSendProgress(
        total: _manualTargets.length,
        processed: sentCount + failedCount,
        sent: sentCount,
        failed: failedCount,
        skipped: skippedCount,
        done: true,
        cancelled: cancelled,
        results: List<FestivalRecipientResult>.unmodifiable(_manualResults),
      );
      _phase = _DialogPhase.summary;
    });
  }

  Future<void> _sendCurrentManualMember() async {
    if (_manualIndex >= _manualTargets.length) {
      _finishManualQueue();
      return;
    }
    final appState = context.read<AppState>();
    final strings = appState.strings;
    final target = _manualTargets[_manualIndex];
    final rendered = ShareService.renderFestivalMessage(
      template: _msgController.text.trim(),
      member: target.member,
      tenant: appState.activeTenant,
      fallbackDairyName: strings.appTitle,
    );

    final launched = _isSms
        ? await ShareService.openSms(
            message: rendered,
            phoneNumber: target.normalizedPhone,
          )
        : await ShareService.shareOnWhatsApp(
            message: rendered,
            phoneNumber: target.normalizedPhone,
          );

    if (!mounted) return;
    _manualResults.add(
      FestivalRecipientResult(
        member: target.member,
        normalizedPhone: target.normalizedPhone,
        status: launched
            ? FestivalRecipientStatus.sent
            : FestivalRecipientStatus.failed,
        reason: launched ? null : 'launch_failed',
      ),
    );

    if (_manualIndex + 1 >= _manualTargets.length) {
      _finishManualQueue();
    } else {
      setState(() => _manualIndex += 1);
    }
  }

  void _skipCurrentManualMember() {
    if (_manualIndex >= _manualTargets.length) {
      _finishManualQueue();
      return;
    }
    final target = _manualTargets[_manualIndex];
    _manualResults.add(
      FestivalRecipientResult(
        member: target.member,
        normalizedPhone: target.normalizedPhone,
        status: FestivalRecipientStatus.skipped,
        reason: 'manual_skip',
      ),
    );
    if (_manualIndex + 1 >= _manualTargets.length) {
      _finishManualQueue();
    } else {
      setState(() => _manualIndex += 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final prepared = ShareService.prepareFestivalRecipients(appState.tenantFarmers);
    final customWebhook = _customWebhookUrl;
    final hasSecureWebhook = (customWebhook.isNotEmpty &&
            ShareService.isSecureWebhookUrl(customWebhook)) ||
        _localScriptReady;
    const isInsecureUrl = false;
    final maxDialogHeight =
        (MediaQuery.of(context).size.height * 0.88).clamp(380.0, 740.0);

    final accentColor = _isSms ? scheme.primary : scheme.secondary;
    final accentContainer =
        _isSms ? scheme.primaryContainer : scheme.secondaryContainer;

    final sampleMember = prepared.valid.isNotEmpty
        ? prepared.valid.first.member
        : FarmerAccount(
            id: 'sample',
            tenantId: appState.activeTenant?.id ?? '',
            name: 'Ramesh Kale',
            marathiName: 'रमेश काळे',
            cattleGroupCode: 'M-01',
            phone: '9800000000',
          );
    final previewText = ShareService.renderFestivalMessage(
      template: _msgController.text,
      member: sampleMember,
      tenant: appState.activeTenant,
      fallbackDairyName: strings.appTitle,
    );

    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 440,
              maxHeight: maxDialogHeight,
            ),
            child: Material(
              color: scheme.surface,
              elevation: 14,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: BorderSide(color: scheme.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
                    decoration: BoxDecoration(
                      color: accentContainer.withValues(alpha: 0.55),
                      border: Border(
                        bottom: BorderSide(color: scheme.outlineVariant),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: accentColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            _isSms
                                ? Icons.sms_rounded
                                : Icons.celebration_rounded,
                            size: 20,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isSms
                                    ? strings.smsFestivalMsgDialogTitle
                                    : strings.festivalMsgDialogTitle,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${strings.festivalRecipientsSummaryLabel}: ${prepared.valid.length} • ${strings.festivalSkippedLabel}: ${prepared.skipped.length}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          key: const Key('festival_close_btn'),
                          onPressed: _phase == _DialogPhase.autoSending
                              ? null
                              : () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ),

                  // Body
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: switch (_phase) {
                        _DialogPhase.compose => _buildComposeBody(
                            context,
                            appState: appState,
                            accentColor: accentColor,
                            hasSecureWebhook: hasSecureWebhook,
                            isInsecureUrl: isInsecureUrl,
                            previewText: previewText,
                          ),
                        _DialogPhase.autoSending => _buildProgressBody(
                            context,
                            progress: _progress!,
                            accentColor: accentColor,
                          ),
                        _DialogPhase.manualQueue => _buildManualQueueBody(
                            context,
                            appState: appState,
                            accentColor: accentColor,
                          ),
                        _DialogPhase.summary => _buildProgressBody(
                            context,
                            progress: _progress!,
                            accentColor: accentColor,
                          ),
                      },
                    ),
                  ),

                  // Footer
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLow,
                      border: Border(
                        top: BorderSide(color: scheme.outlineVariant),
                      ),
                    ),
                    child: _buildFooter(
                      context,
                      appState: appState,
                      validCount: prepared.valid.length,
                      hasSecureWebhook: hasSecureWebhook,
                      accentColor: accentColor,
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

  Widget _buildComposeBody(
    BuildContext context, {
    required AppState appState,
    required Color accentColor,
    required bool hasSecureWebhook,
    required bool isInsecureUrl,
    required String previewText,
  }) {
    final strings = appState.strings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Security / Ban-Safe / Free SMS banner
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: (hasSecureWebhook && !_isSms
                    ? scheme.secondaryContainer
                    : scheme.tertiaryContainer)
                .withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: (hasSecureWebhook && !_isSms
                      ? scheme.secondary
                      : scheme.tertiary)
                  .withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                hasSecureWebhook && !_isSms
                    ? Icons.verified_user_rounded
                    : Icons.shield_outlined,
                size: 16,
                color: hasSecureWebhook && !_isSms
                    ? scheme.secondary
                    : scheme.tertiary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _isSms
                      ? strings.festivalSmsNoteBanner
                      : (hasSecureWebhook
                          ? strings.festivalBanSafeBanner
                          : strings.festivalNoWebhookBanner),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurface,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (isInsecureUrl) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: scheme.errorContainer.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(Icons.warning_amber_rounded,
                    size: 16, color: scheme.error),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    strings.insecureWebhookWarning,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onErrorContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (NativeMessagingService.isAndroidSupported &&
            !_nativePermissionReady) ...[
          const SizedBox(height: 8),
          Container(
            key: const Key('festival_permission_card'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: scheme.primaryContainer.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: scheme.primary.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Icon(
                  _isSms ? Icons.sms_rounded : Icons.accessibility_new_rounded,
                  size: 18,
                  color: scheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    appState.language == AppLanguage.marathi
                        ? (_isSms
                            ? 'फ्री बॅकग्राउंड SMS साठी परवानगी द्या'
                            : 'ऑटो-सेंडसाठी DairyBook Auto-Send सुरू करा')
                        : (_isSms
                            ? 'Allow SMS permission for free background sending'
                            : 'Enable DairyBook Auto-Send in Accessibility'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                FilledButton.tonal(
                  key: const Key('festival_request_permission_btn'),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    minimumSize: const Size(0, 30),
                  ),
                  onPressed: _requestNativePermission,
                  child: Text(
                    appState.language == AppLanguage.marathi
                        ? 'परवानगी द्या'
                        : (_isSms ? 'Allow' : 'Enable'),
                    style: const TextStyle(fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),

        // Quick Festival Presets (Marathi) — left-to-right scrollable bar
        Row(
          children: [
            Expanded(
              child: Text(
                strings.festivalPresetsLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              appState.language == AppLanguage.marathi
                  ? 'स्वाइप करा →'
                  : 'Swipe →',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Scrollbar(
          controller: _presetScrollController,
          thumbVisibility: true,
          thickness: 3.5,
          radius: const Radius.circular(8),
          child: SingleChildScrollView(
            key: const Key('festival_presets_horizontal_scroll'),
            controller: _presetScrollController,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                for (var i = 0;
                    i < ShareService.marathiFestivalPresets.length;
                    i++) ...[
                  Builder(
                    builder: (_) {
                      final preset = ShareService.marathiFestivalPresets[i];
                      final label = appState.language == AppLanguage.marathi
                          ? preset.labelMr
                          : preset.labelEn;
                      final isSelected =
                          _msgController.text.trim() == preset.template;
                      return ActionChip(
                        key: Key('festival_preset_${preset.id}'),
                        visualDensity: VisualDensity.compact,
                        backgroundColor: isSelected
                            ? accentColor.withValues(alpha: 0.16)
                            : scheme.surfaceContainerLow,
                        side: BorderSide(
                          color:
                              isSelected ? accentColor : scheme.outlineVariant,
                        ),
                        label: Text(
                          label,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: isSelected ? accentColor : scheme.onSurface,
                          ),
                        ),
                        onPressed: () {
                          setState(() {
                            _msgController.text = preset.template;
                            _errorText = null;
                          });
                        },
                      );
                    },
                  ),
                  if (i + 1 < ShareService.marathiFestivalPresets.length)
                    const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Separate Marathi Festival Message Editor
        TextField(
          key: const Key('festival_message_input'),
          controller: _msgController,
          maxLines: 5,
          minLines: 4,
          decoration: InputDecoration(
            labelText: strings.festivalMsgFieldLabel,
            helperText: strings.festivalMsgHint,
            helperMaxLines: 2,
            border: const OutlineInputBorder(),
            alignLabelWithHint: true,
            errorText: _errorText,
          ),
          onChanged: (_) => setState(() => _errorText = null),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ActionChip(
                    key: const Key('festival_insert_name'),
                    visualDensity: VisualDensity.compact,
                    label: const Text('+ {name}'),
                    onPressed: () => _insertToken('{name}'),
                  ),
                  ActionChip(
                    key: const Key('festival_insert_dairy'),
                    visualDensity: VisualDensity.compact,
                    label: const Text('+ {dairy}'),
                    onPressed: () => _insertToken('{dairy}'),
                  ),
                ],
              ),
            ),
            Text(
              '${_msgController.text.length}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Safe delay gap selector (for auto webhook sending)
        if (hasSecureWebhook) ...[
          Text(
            strings.festivalDelayLabel,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: () {
              final opts = <int>{
                ...(_isSms ? const [2, 4, 6, 8] : const [4, 6, 8, 12]),
                _isSms
                    ? appState.smsFestivalDelaySeconds
                    : appState.whatsappFestivalDelaySeconds,
              }.toList()
                ..sort();
              return opts.map((sec) {
                return ChoiceChip(
                  key: Key('festival_delay_${sec}s'),
                  visualDensity: VisualDensity.compact,
                  label: Text('${sec}s'),
                  selected: _delaySeconds == sec,
                  onSelected: (_) => setState(() => _delaySeconds = sec),
                );
              }).toList();
            }(),
          ),
          const SizedBox(height: 10),
        ],

        // Live preview card
        Text(
          strings.festivalPreviewLabel,
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          key: const Key('festival_live_preview'),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Text(
            previewText,
            style: theme.textTheme.bodySmall?.copyWith(height: 1.35),
          ),
        ),
      ],
    );
  }

  Widget _buildManualQueueBody(
    BuildContext context, {
    required AppState appState,
    required Color accentColor,
  }) {
    final strings = appState.strings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final target = _manualTargets[_manualIndex];
    final rendered = ShareService.renderFestivalMessage(
      template: _msgController.text.trim(),
      member: target.member,
      tenant: appState.activeTenant,
      fallbackDairyName: strings.appTitle,
    );
    final memberName = target.member.marathiName.trim().isNotEmpty
        ? target.member.marathiName.trim()
        : target.member.name.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          strings.festivalManualQueueInfo,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        AnimatedProgressBar(
          progress: (_manualIndex + 1) / _manualTargets.length,
          fillColor: accentColor,
          trackColor: scheme.surfaceContainerHighest,
          height: 8,
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                '${_manualIndex + 1} / ${_manualTargets.length} • $memberName',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              target.normalizedPhone,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Text(
            rendered,
            style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
          ),
        ),
      ],
    );
  }

  Widget _buildProgressBody(
    BuildContext context, {
    required FestivalSendProgress progress,
    required Color accentColor,
  }) {
    final strings = context.read<AppState>().strings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedProgressBar(
          progress: progress.fraction,
          fillColor: progress.failed > 0 && progress.done
              ? scheme.tertiary
              : accentColor,
          trackColor: scheme.surfaceContainerHighest,
          height: 10,
        ),
        const SizedBox(height: 8),
        Text(
          progress.done
              ? '${progress.processed} / ${progress.total} ${progress.cancelled ? '(${strings.festivalStopBtn})' : '✓'}'
              : '${progress.processed} / ${progress.total} • ${progress.currentMemberName ?? ''} (${progress.currentPhone ?? ''})',
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        if (progress.waitingNext && !progress.done) ...[
          const SizedBox(height: 6),
          Text(
            context.read<AppState>().language == AppLanguage.marathi
                ? 'बॅन टाळण्यासाठी पुढील सभासदापूर्वी ${progress.waitSeconds} सेकंद प्रतीक्षा...'
                : 'Waiting ${progress.waitSeconds}s before next member (ban-safe delay)...',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            _StatBadge(
              label: strings.festivalSentLabel,
              value: '${progress.sent}',
              color: scheme.secondary,
              bg: scheme.secondaryContainer,
            ),
            const SizedBox(width: 8),
            _StatBadge(
              label: strings.festivalFailedLabel,
              value: '${progress.failed}',
              color: scheme.error,
              bg: scheme.errorContainer,
            ),
            const SizedBox(width: 8),
            _StatBadge(
              label: strings.festivalSkippedLabel,
              value: '${progress.skipped}',
              color: scheme.tertiary,
              bg: scheme.tertiaryContainer,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          constraints: const BoxConstraints(maxHeight: 200),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: progress.results.isEmpty
              ? const SizedBox(height: 48)
              : ListView.separated(
                  shrinkWrap: true,
                  itemCount: progress.results.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, idx) {
                    final r = progress.results[idx];
                    final name = r.member.marathiName.trim().isNotEmpty
                        ? r.member.marathiName.trim()
                        : r.member.name.trim();
                    final (icon, color) = switch (r.status) {
                      FestivalRecipientStatus.sent => (
                          Icons.check_circle_rounded,
                          scheme.secondary,
                        ),
                      FestivalRecipientStatus.failed => (
                          Icons.error_outline_rounded,
                          scheme.error,
                        ),
                      FestivalRecipientStatus.skipped => (
                          Icons.skip_next_rounded,
                          scheme.tertiary,
                        ),
                    };
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      child: Row(
                        children: [
                          Icon(icon, size: 16, color: color),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '$name (${r.member.cattleGroupCode})',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            r.normalizedPhone.isNotEmpty
                                ? r.normalizedPhone
                                : '-',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildFooter(
    BuildContext context, {
    required AppState appState,
    required int validCount,
    required bool hasSecureWebhook,
    required Color accentColor,
  }) {
    final strings = appState.strings;
    return switch (_phase) {
      _DialogPhase.compose => Row(
          children: [
            TextButton(
              key: const Key('festival_save_template_btn'),
              onPressed: _saveTemplateOnly,
              child: Text(strings.festivalSaveTemplateBtn),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                key: hasSecureWebhook
                    ? const Key('festival_send_all_btn')
                    : const Key('festival_start_manual_queue_btn'),
                style: FilledButton.styleFrom(
                  backgroundColor: accentColor,
                  minimumSize: const Size.fromHeight(44),
                ),
                onPressed: hasSecureWebhook
                    ? _startAutoBroadcast
                    : _startManualQueue,
                icon: Icon(
                  hasSecureWebhook
                      ? Icons.send_rounded
                      : Icons.open_in_new_rounded,
                  size: 17,
                ),
                label: Text(
                  hasSecureWebhook
                      ? '${strings.festivalSendAllBtn} ($validCount)'
                      : '${strings.festivalStartQueueBtn} ($validCount)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      _DialogPhase.autoSending => Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('festival_stop_btn'),
                onPressed: () => setState(() => _cancelRequested = true),
                icon: const Icon(Icons.stop_circle_outlined, size: 18),
                label: Text(strings.festivalStopBtn),
              ),
            ),
          ],
        ),
      _DialogPhase.manualQueue => Row(
          children: [
            TextButton(
              key: const Key('festival_stop_btn'),
              onPressed: () => _finishManualQueue(cancelled: true),
              child: Text(strings.festivalStopBtn),
            ),
            TextButton(
              key: const Key('festival_skip_btn'),
              onPressed: _skipCurrentManualMember,
              child: Text(strings.festivalSkipBtn),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: FilledButton.icon(
                key: const Key('festival_manual_send_next_btn'),
                style: FilledButton.styleFrom(
                  backgroundColor: accentColor,
                  minimumSize: const Size.fromHeight(42),
                ),
                onPressed: _sendCurrentManualMember,
                icon: Icon(
                  _isSms ? Icons.sms_rounded : Icons.send_rounded,
                  size: 16,
                ),
                label: Text(
                  _isSms
                      ? strings.festivalOpenNextSmsBtn
                      : strings.festivalOpenNextWhatsAppBtn,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      _DialogPhase.summary => Row(
          children: [
            Expanded(
              child: FilledButton(
                key: const Key('festival_done_btn'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(44),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(strings.doneBtn),
              ),
            ),
          ],
        ),
    };
  }
}

class _StatBadge extends StatelessWidget {
  const _StatBadge({
    required this.label,
    required this.value,
    required this.color,
    required this.bg,
  });

  final String label;
  final String value;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: bg.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
