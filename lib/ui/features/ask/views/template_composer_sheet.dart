import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../domain/engine/writing_templates.dart';
import '../../../core/theme.dart';
import '../view_models/basics_view_model.dart';

/// Bounded local writing tool: structured fill-in templates with full user
/// preview and editing (explicitly NOT an open-ended language model).
class TemplateComposerSheet extends StatefulWidget {
  const TemplateComposerSheet({
    super.key,
    required this.viewModel,
    this.initialTemplateId,
  });

  final BasicsViewModel viewModel;
  final String? initialTemplateId;

  @override
  State<TemplateComposerSheet> createState() => _TemplateComposerSheetState();
}

class _TemplateComposerSheetState extends State<TemplateComposerSheet> {
  late WritingTemplate _selected;
  final TextEditingController _recipientCtrl = TextEditingController();
  final TextEditingController _senderCtrl = TextEditingController();
  final TextEditingController _reasonCtrl = TextEditingController();
  final TextEditingController _detailCtrl = TextEditingController();
  final TextEditingController _previewCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selected = LocalWritingTemplates.all.firstWhere(
      (t) => t.id == widget.initialTemplateId,
      orElse: () => LocalWritingTemplates.all.first,
    );
    final savedName = widget.viewModel.personalFacts
        .where((f) => f.label.toLowerCase() == 'name')
        .map((f) => f.value)
        .firstOrNull;
    if (savedName != null) {
      _senderCtrl.text = savedName;
    }
    _regenerateDraft();
  }

  @override
  void dispose() {
    _recipientCtrl.dispose();
    _senderCtrl.dispose();
    _reasonCtrl.dispose();
    _detailCtrl.dispose();
    _previewCtrl.dispose();
    super.dispose();
  }

  void _regenerateDraft() {
    _previewCtrl.text = _selected.render(
      recipient: _recipientCtrl.text,
      sender: _senderCtrl.text,
      reason: _reasonCtrl.text,
      detail: _detailCtrl.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final viewInsets = MediaQuery.viewInsetsOf(context);

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.88,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, scrollCtrl) {
          return Container(
            decoration: BoxDecoration(
              color: p.canvas,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(16)),
              border: Border(top: BorderSide(color: p.border)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Local Writing Templates',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close templates',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                          icon: Icon(Icons.close, color: p.inkPrimary),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                      children: [
                  Text(
                    'Structured fill-in templates run locally on your device. This is not a language model—review and edit every line before copying or sharing.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: LocalWritingTemplates.all.map((t) {
                        final active = t.id == _selected.id;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            checkmarkColor: p.onAccent,
                            label: Text(t.title),
                            selected: active,
                            selectedColor: p.accent,
                            backgroundColor: p.panel,
                            side: BorderSide(color: active ? p.accent : p.border),
                            labelStyle: TextStyle(
                              color: active ? p.onAccent : p.inkPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                            onSelected: (_) {
                              setState(() {
                                _selected = t;
                                _regenerateDraft();
                              });
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _selected.description,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: p.inkPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: p.softAccentBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Writing tip: ${_selected.coachingTip}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: p.inkPrimary,
                          ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _recipientCtrl,
                    onChanged: (_) => setState(_regenerateDraft),
                    decoration: InputDecoration(
                      labelText:
                          'Recipient (default: ${_selected.defaultRecipient})',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _reasonCtrl,
                    onChanged: (_) => setState(_regenerateDraft),
                    decoration: InputDecoration(
                      labelText:
                          'Topic / Reason (default: ${_selected.defaultReason})',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _detailCtrl,
                    onChanged: (_) => setState(_regenerateDraft),
                    decoration: InputDecoration(
                      labelText:
                          'Date or key detail (default: ${_selected.defaultDetail})',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _senderCtrl,
                    onChanged: (_) => setState(_regenerateDraft),
                    decoration: const InputDecoration(
                      labelText: 'Your Name',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Editable Draft Preview',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _previewCtrl,
                    maxLines: 8,
                    decoration: const InputDecoration(
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            foregroundColor: p.inkPrimary,
                            side: BorderSide(color: p.border),
                          ),
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: _previewCtrl.text),
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Draft copied.')),
                              );
                            }
                          },
                          icon: const ExcludeSemantics(
                            child: Icon(Icons.copy_outlined, size: 18),
                          ),
                          label: const Text('Copy Draft'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            backgroundColor: p.accent,
                            foregroundColor: p.onAccent,
                          ),
                          onPressed: () => widget.viewModel
                              .shareToExternalApp(_previewCtrl.text),
                          icon: const ExcludeSemantics(
                            child: Icon(Icons.share_outlined, size: 18),
                          ),
                          label: const Text('Share'),
                        ),
                      ),
                    ],
                  ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
