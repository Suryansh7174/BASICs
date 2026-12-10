import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../domain/models/routing_outcome.dart';
import '../../../core/theme.dart';
import '../view_models/basics_view_model.dart';
import 'template_composer_sheet.dart';

/// Primary Ask surface: handles standalone questions, incoming selected/shared
/// text from Android, transparent source attribution, and user-chosen handoffs.
class AskScreen extends StatefulWidget {
  const AskScreen({
    super.key,
    required this.viewModel,
    required this.onGoToSavedFacts,
    this.onGoToModels,
    this.useBottomSafeInset = false,
  });

  final BasicsViewModel viewModel;
  final VoidCallback onGoToSavedFacts;
  final VoidCallback? onGoToModels;
  final bool useBottomSafeInset;

  @override
  State<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends State<AskScreen> {
  final TextEditingController _queryCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  int _lastHistoryLen = 0;
  int _lastTailTextLen = 0;

  static const List<({String label, String query})> _quickExamples = [
    (label: 'My saved name', query: 'What name did I save?'),
    (label: '15 km to m', query: 'convert 15 km to m'),
    (label: 'Ohm’s law', query: "What is Ohm's law?"),
    (label: 'Leave application', query: 'leave application'),
    (label: '10 min timer', query: 'set a timer for 10 minutes'),
    (label: 'Why sky is blue?', query: 'Explain simply why the sky is blue'),
    (label: 'Today’s news', query: "What is today's news headlines?"),
    (label: 'Cricket scores', query: 'What are live cricket scores today?'),
    (label: 'Bitcoin price', query: 'What is the current Bitcoin price?'),
    (label: 'Weather in Delhi', query: 'What is the weather in Delhi today?'),
  ];

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_onViewModelChanged);
    final history = widget.viewModel.history;
    _lastHistoryLen = history.length;
    _lastTailTextLen = history.isEmpty ? 0 : history.last.answerText.length;
    if (history.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollCtrl.hasClients) {
          _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant AskScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) {
      oldWidget.viewModel.removeListener(_onViewModelChanged);
      widget.viewModel.addListener(_onViewModelChanged);
    }
  }

  void _onViewModelChanged() {
    final history = widget.viewModel.history;
    final newLen = history.length;
    final tailLen = history.isEmpty ? 0 : history.last.answerText.length;
    if (newLen != _lastHistoryLen || tailLen > _lastTailTextLen) {
      _lastHistoryLen = newLen;
      _lastTailTextLen = tailLen;
      _scrollToBottom();
    } else {
      _lastHistoryLen = newLen;
      _lastTailTextLen = tailLen;
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollCtrl.hasClients) return;
      _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scrollCtrl.hasClients) return;
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
        );
      });
    });
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onViewModelChanged);
    _queryCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit([String? preset]) async {
    final text = (preset ?? _queryCtrl.text).trim();
    if (preset == null) {
      _queryCtrl.clear();
    }
    await widget.viewModel.submitQuery(text);
    _scrollToBottom();
  }

  void _openTemplates([String? initialId]) {
    widget.viewModel.markWorkingDraft();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => TemplateComposerSheet(
        viewModel: widget.viewModel,
        initialTemplateId: initialId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final p = context.palette;

    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        final incoming = vm.pendingExternalText;

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                if (incoming != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: p.softAccentBg,
                      border: Border(bottom: BorderSide(color: p.border)),
                    ),
                    child: Row(
                      children: [
                        ExcludeSemantics(
                          child: Icon(
                            incoming.source == 'process_text'
                                ? Icons.text_fields_outlined
                                : (incoming.source == 'accessibility_suggestion'
                                    ? Icons.lightbulb_outline
                                    : Icons.share_outlined),
                            size: 18,
                            color: p.inkPrimary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            incoming.source == 'process_text'
                                ? 'Opened from selected text'
                                : (incoming.source == 'accessibility_suggestion'
                                    ? 'Opened from BASICs suggestion (original draft unchanged)'
                                    : 'Opened from Android Share'),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: p.inkPrimary,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Dismiss notice',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onPressed: vm.clearPendingExternalText,
                          icon: Icon(Icons.close, size: 18, color: p.inkPrimary),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: vm.history.isEmpty
                      ? Align(
                          alignment: Alignment.topCenter,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Ask on this device',
                                  style: Theme.of(context).textTheme.displaySmall,
                                ),
                                const SizedBox(height: 8),
                                ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 620),
                                  child: Text(
                                    'Pre-installed offline AI answers everyday questions, math, units, saved facts, alarms/timers, and guided human writing directly on your phone. Live Web fetches verified public feeds without remote AI APIs.',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(color: p.inkSecondary),
                                  ),
                                ),
                                const SizedBox(height: 18),
                                const Divider(),
                                const SizedBox(height: 16),
                                Text(
                                  'Try a query',
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: _quickExamples.map((e) {
                                    return OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size(48, 48),
                                        backgroundColor: p.panel,
                                        foregroundColor: p.inkPrimary,
                                        side: BorderSide(color: p.border),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                      ),
                                      onPressed: () => _submit(e.query),
                                      child: Text(e.label),
                                    );
                                  }).toList(),
                                ),
                              ],
                            ),
                          ),
                        )
                      : Column(
                          children: [
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: p.canvas,
                                border: Border(
                                  bottom: BorderSide(color: p.border),
                                ),
                              ),
                              child: Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  Semantics(
                                    toggled: vm.liveWebEnabled,
                                    button: true,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(8),
                                      onTap: vm.toggleLiveWeb,
                                      child: Container(
                                        constraints: const BoxConstraints(
                                          minWidth: 48,
                                          minHeight: 48,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: vm.liveWebEnabled
                                              ? p.softAccentBg
                                              : p.panel,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          border: Border.all(
                                            color: vm.liveWebEnabled
                                                ? p.accent
                                                : p.border,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            ExcludeSemantics(
                                              child: Icon(
                                                vm.liveWebEnabled
                                                    ? Icons.public
                                                    : Icons.public_off_outlined,
                                                size: 16,
                                                color: p.inkPrimary,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              vm.liveWebEnabled
                                                  ? 'Live Web: On'
                                                  : 'Live Web: Off',
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                                color: p.inkPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  TextButton.icon(
                                    style: TextButton.styleFrom(
                                      minimumSize: const Size(48, 48),
                                      foregroundColor: p.inkPrimary,
                                    ),
                                    onPressed: vm.clearHistoryView,
                                    icon: const ExcludeSemantics(
                                      child: Icon(
                                        Icons.add_comment_outlined,
                                        size: 18,
                                      ),
                                    ),
                                    label: const Text('New chat'),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: ListView.separated(
                                controller: _scrollCtrl,
                                cacheExtent: 1200,
                                padding:
                                    const EdgeInsets.fromLTRB(16, 16, 16, 12),
                                itemCount: vm.history.length,
                                separatorBuilder: (_, __) => const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 14),
                                  child: Divider(),
                                ),
                                itemBuilder: (context, index) {
                                  final item = vm.history[index];
                                  return _AnswerItem(
                                    key: ValueKey(item.id),
                                    response: item,
                                    hasReadyModel: vm.modelCatalog.hasReadyModel,
                                    onSaveMissingFact: widget.onGoToSavedFacts,
                                    onOpenModels: widget.onGoToModels,
                                    onOpenTemplate: () =>
                                        _openTemplates(item.suggestedTemplateId),
                                    onTryOnChipset: () => vm.submitQuery(
                                      item.query,
                                      forceChipsetModel: true,
                                    ),
                                    onSearchWeb: () => vm.submitQuery(
                                      item.query,
                                      forceLiveWeb: true,
                                    ),
                                    onExecuteAction: item.deviceAction == null
                                        ? null
                                        : () async {
                                            final out = await vm
                                                .executeDeviceAction(
                                              item.deviceAction!,
                                            );
                                            if (context.mounted) {
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                SnackBar(
                                                  content: Text(out.message),
                                                ),
                                              );
                                            }
                                          },
                                    onReplaceSelected: item.canReturnToProcessText &&
                                            item.processTextReplacement != null
                                        ? () => vm.returnProcessTextReplacement(
                                              item.processTextReplacement!,
                                            )
                                        : null,
                                    onCopyQuestion: () async {
                                      await Clipboard.setData(
                                        ClipboardData(text: item.query),
                                      );
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text('Question copied.'),
                                          ),
                                        );
                                      }
                                    },
                                    onShareToOtherApp: () =>
                                        vm.shareToExternalApp(item.query),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                ),
                SafeArea(
                  top: false,
                  bottom: widget.useBottomSafeInset,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                    decoration: BoxDecoration(
                      color: p.panel,
                      border: Border(top: BorderSide(color: p.border)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        IconButton(
                          tooltip: 'Open writing templates',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onPressed: () => _openTemplates(),
                          icon: Icon(
                            Icons.article_outlined,
                            color: p.inkPrimary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: _queryCtrl,
                            keyboardType: TextInputType.text,
                            minLines: 1,
                            maxLines: 3,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _submit(),
                            decoration: const InputDecoration(
                              hintText: 'Ask anything offline or live',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 48,
                          child: vm.isGeneratingOnChipset
                              ? OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(64, 48),
                                    foregroundColor: p.dangerInk,
                                    side: BorderSide(color: p.dangerInk),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: vm.cancelActiveGeneration,
                                  child: const Text('Stop'),
                                )
                              : FilledButton(
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(48, 48),
                                    backgroundColor: p.accent,
                                    foregroundColor: p.onAccent,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: () => _submit(),
                                  child: const Text('Ask'),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AnswerItem extends StatelessWidget {
  const _AnswerItem({
    super.key,
    required this.response,
    required this.hasReadyModel,
    required this.onSaveMissingFact,
    required this.onOpenModels,
    required this.onOpenTemplate,
    required this.onTryOnChipset,
    required this.onSearchWeb,
    this.onExecuteAction,
    required this.onCopyQuestion,
    required this.onShareToOtherApp,
    this.onReplaceSelected,
  });

  final RouterResponse response;
  final bool hasReadyModel;
  final VoidCallback onSaveMissingFact;
  final VoidCallback? onOpenModels;
  final VoidCallback onOpenTemplate;
  final VoidCallback onTryOnChipset;
  final VoidCallback onSearchWeb;
  final VoidCallback? onExecuteAction;
  final VoidCallback onCopyQuestion;
  final VoidCallback onShareToOtherApp;
  final VoidCallback? onReplaceSelected;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isFallback = response.outcome == AnswerOutcome.notAnswerableOffline ||
        response.outcome == AnswerOutcome.personalVaultMissing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (response.query.isNotEmpty)
          Align(
            alignment: Alignment.centerRight,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: p.accent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  response.query,
                  style: TextStyle(
                    color: p.onAccent,
                    fontWeight: FontWeight.w500,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: p.panel,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: p.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: isFallback ? p.warnBg : p.softAccentBg,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            response.outcome.badgeLabel,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: isFallback ? p.warnInk : p.inkPrimary,
                            ),
                          ),
                        ),
                        if (response.modelName != null)
                          Text(
                            response.modelName!,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: p.inkSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (!response.isStreaming &&
                      response.answerText.trim().isNotEmpty)
                    IconButton(
                      tooltip: 'Copy answer',
                      constraints:
                          const BoxConstraints(minWidth: 48, minHeight: 48),
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: response.answerText),
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Answer copied.')),
                          );
                        }
                      },
                      icon: Icon(
                        Icons.copy_outlined,
                        size: 18,
                        color: p.inkSecondary,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (response.isStreaming && response.answerText.isEmpty)
                Text(
                  'Evaluating on device processor…',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: p.inkSecondary,
                      ),
                )
              else
                SelectableText(
                  response.isStreaming
                      ? '${response.answerText}▍'
                      : response.answerText,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              if (response.workingOrNotes != null) ...[
                const SizedBox(height: 8),
                Text(
                  response.workingOrNotes!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ],
              if (response.matchedSource != null) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(),
                ),
                Text(
                  'Source: ${response.matchedSource!.title}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: p.inkPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${response.matchedSource!.publisher} | Updated ${response.matchedSource!.updatedDate}\n${response.matchedSource!.sourceUrlOrId}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              if (response.webSources.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(),
                ),
                Text(
                  'Live Web Sources (${response.webSources.length})',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: p.inkPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                for (final ws in response.webSources.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: SelectableText(
                      () {
                        final host = ws.url.isEmpty
                            ? ''
                            : (ws.url.length <= 56
                                ? ws.url
                                : (Uri.tryParse(ws.url)?.host ?? ''));
                        return host.isNotEmpty
                            ? '• ${ws.publisher}: ${ws.title} ($host)'
                            : '• ${ws.publisher}: ${ws.title}';
                      }(),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (onExecuteAction != null && response.deviceAction != null)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        backgroundColor: p.accent,
                        foregroundColor: p.onAccent,
                      ),
                      onPressed: onExecuteAction,
                      icon: ExcludeSemantics(
                        child: Icon(
                          switch (response.deviceAction!.type) {
                            DeviceActionType.setTimer => Icons.timer_outlined,
                            DeviceActionType.setAlarm => Icons.alarm_outlined,
                            DeviceActionType.createCalendarEvent =>
                              Icons.event_outlined,
                            DeviceActionType.savePersonalFact =>
                              Icons.bookmark_add_outlined,
                          },
                          size: 18,
                        ),
                      ),
                      label: Text(response.deviceAction!.buttonLabel),
                    ),
                  if (onReplaceSelected != null)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        backgroundColor: p.accent,
                        foregroundColor: p.onAccent,
                      ),
                      onPressed: onReplaceSelected,
                      icon: const ExcludeSemantics(
                        child: Icon(Icons.check_outlined, size: 18),
                      ),
                      label: const Text('Return result to app'),
                    ),
                  if (response.outcome == AnswerOutcome.offlineKnowledgeMatch &&
                      hasReadyModel &&
                      response.query.isNotEmpty)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        foregroundColor: p.inkPrimary,
                        side: BorderSide(color: p.border),
                      ),
                      onPressed: onTryOnChipset,
                      icon: const ExcludeSemantics(
                        child: Icon(Icons.memory_outlined, size: 18),
                      ),
                      label: const Text('Explain with chipset model'),
                    ),
                  if (response.outcome == AnswerOutcome.notAnswerableOffline &&
                      response.query.isNotEmpty)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        foregroundColor: p.inkPrimary,
                        side: BorderSide(color: p.border),
                      ),
                      onPressed: onSearchWeb,
                      icon: const ExcludeSemantics(
                        child: Icon(Icons.public_outlined, size: 18),
                      ),
                      label: const Text('Search live web'),
                    ),
                  if (response.outcome == AnswerOutcome.notAnswerableOffline &&
                      response.canOfferChipsetFallback &&
                      response.query.isNotEmpty)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        backgroundColor: p.accent,
                        foregroundColor: p.onAccent,
                      ),
                      onPressed: onTryOnChipset,
                      icon: const ExcludeSemantics(
                        child: Icon(Icons.memory_outlined, size: 18),
                      ),
                      label: const Text('Try on chipset anyway'),
                    ),
                  if (response.outcome == AnswerOutcome.notAnswerableOffline &&
                      !hasReadyModel &&
                      onOpenModels != null)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        foregroundColor: p.inkPrimary,
                        side: BorderSide(color: p.border),
                      ),
                      onPressed: onOpenModels,
                      icon: const ExcludeSemantics(
                        child: Icon(Icons.memory_outlined, size: 18),
                      ),
                      label: const Text('Choose offline model'),
                    ),
                  if (response.outcome == AnswerOutcome.personalVaultMissing)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        foregroundColor: p.inkPrimary,
                        side: BorderSide(color: p.border),
                      ),
                      onPressed: onSaveMissingFact,
                      icon: const ExcludeSemantics(
                        child: Icon(Icons.add, size: 18),
                      ),
                      label: const Text('Save in Saved facts'),
                    ),
                  if (response.outcome ==
                          AnswerOutcome.writingTemplateSuggested ||
                      response.outcome == AnswerOutcome.notAnswerableOffline)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        foregroundColor: p.inkPrimary,
                        side: BorderSide(color: p.border),
                      ),
                      onPressed: onOpenTemplate,
                      icon: const ExcludeSemantics(
                        child: Icon(Icons.article_outlined, size: 18),
                      ),
                      label: const Text('Open Templates'),
                    ),
                  if (response.outcome == AnswerOutcome.notAnswerableOffline &&
                      response.query.isNotEmpty) ...[
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        foregroundColor: p.inkPrimary,
                        side: BorderSide(color: p.border),
                      ),
                      onPressed: onCopyQuestion,
                      icon: const ExcludeSemantics(
                        child: Icon(Icons.copy_outlined, size: 18),
                      ),
                      label: const Text('Copy question'),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        foregroundColor: p.inkPrimary,
                        side: BorderSide(color: p.border),
                      ),
                      onPressed: onShareToOtherApp,
                      icon: const ExcludeSemantics(
                        child: Icon(Icons.open_in_new_outlined, size: 18),
                      ),
                      label: const Text('Open in another app'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
