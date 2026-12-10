import 'package:flutter/material.dart';

import '../../../../domain/models/personal_fact.dart';
import '../../../core/theme.dart';
import '../../ask/view_models/basics_view_model.dart';

/// Saved facts tab: consent-gated encrypted storage where users can view, add,
/// edit, and delete individual personal facts, or erase all local data.
class SavedFactsScreen extends StatefulWidget {
  const SavedFactsScreen({super.key, required this.viewModel});

  final BasicsViewModel viewModel;

  @override
  State<SavedFactsScreen> createState() => _SavedFactsScreenState();
}

class _SavedFactsScreenState extends State<SavedFactsScreen> {
  final TextEditingController _labelCtrl = TextEditingController();
  final TextEditingController _valueCtrl = TextEditingController();

  @override
  void dispose() {
    _labelCtrl.dispose();
    _valueCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveNewFact() async {
    if (_labelCtrl.text.trim().isEmpty || _valueCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter both a label and a value.')),
      );
      return;
    }

    if (!widget.viewModel.consentGranted) {
      final agreed = await _askConsentDialog();
      if (!agreed) return;
    }

    await widget.viewModel.saveOrUpdateFact(
      label: _labelCtrl.text,
      value: _valueCtrl.text,
    );
    _labelCtrl.clear();
    _valueCtrl.clear();
  }

  Future<bool> _askConsentDialog() async {
    final p = context.palette;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save on this device?'),
        content: const Text(
          'Personal details stay encrypted on this device and are excluded from cloud backups. '
          'You can edit or delete each fact at any time.',
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: p.inkPrimary,
            ),
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 48),
              backgroundColor: p.accent,
              foregroundColor: p.onAccent,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Consent & Save'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _editFactDialog(PersonalFact fact) async {
    final editLabel = TextEditingController(text: fact.label);
    final editVal = TextEditingController(text: fact.value);
    final p = context.palette;

    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit saved fact'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: editLabel,
              decoration: const InputDecoration(labelText: 'Label'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: editVal,
              decoration: const InputDecoration(labelText: 'Value'),
            ),
          ],
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: p.inkPrimary,
            ),
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 48),
              backgroundColor: p.accent,
              foregroundColor: p.onAccent,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (save == true) {
      await widget.viewModel.saveOrUpdateFact(
        id: fact.id,
        label: editLabel.text,
        value: editVal.text,
      );
    }
    editLabel.dispose();
    editVal.dispose();
  }

  Future<void> _confirmDeleteAll() async {
    final p = context.palette;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete all local data?'),
        content: const Text(
          'This erases all saved personal facts, clears your on-device usage counts, deletes any downloaded local AI models, and removes the local encryption key.',
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: p.inkPrimary,
            ),
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 48),
              backgroundColor: p.dangerInk,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete all'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await widget.viewModel.deleteAllLocalData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('All local data deleted.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final p = context.palette;

    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        final facts = vm.personalFacts;

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              children: [
                Text(
                  'Saved facts',
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'Saved only with your consent using Android Keystore encryption. BASICs never guesses unsaved personal facts.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 18),
                const Divider(),
                const SizedBox(height: 16),

                // Entry form section on the clean surface (not nested inside heavy card chrome)
                Text(
                  'Add a personal fact',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ['Name', 'Birthday', 'City'].map((preset) {
                    return ActionChip(
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      label: Text(preset),
                      backgroundColor: p.panel,
                      side: BorderSide(color: p.border),
                      labelStyle: TextStyle(
                        color: p.inkPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                      onPressed: () => _labelCtrl.text = preset,
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _labelCtrl,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Label (for example: Name, Birthday, City)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _valueCtrl,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _saveNewFact(),
                  decoration: const InputDecoration(
                    labelText: 'Saved value',
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    height: 48,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        backgroundColor: p.accent,
                        foregroundColor: p.onAccent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: _saveNewFact,
                      icon: const ExcludeSemantics(
                        child: Icon(Icons.lock_outline, size: 18),
                      ),
                      label: const Text('Save on device'),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                const Divider(),
                const SizedBox(height: 16),

                Text(
                  'Your saved items (${facts.length})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                if (facts.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: p.panel,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'No personal facts saved yet. Add optional details above only if you want BASICs to retrieve them locally.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  )
                else
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: p.panel,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: p.border),
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < facts.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        facts[i].label,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        facts[i].value,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Edit ${facts[i].label}',
                                  constraints: const BoxConstraints(
                                    minWidth: 48,
                                    minHeight: 48,
                                  ),
                                  onPressed: () => _editFactDialog(facts[i]),
                                  icon: Icon(
                                    Icons.edit_outlined,
                                    color: p.inkPrimary,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Delete ${facts[i].label}',
                                  constraints: const BoxConstraints(
                                    minWidth: 48,
                                    minHeight: 48,
                                  ),
                                  onPressed: () => vm.deleteFact(facts[i].id),
                                  icon: Icon(
                                    Icons.delete_outline,
                                    color: p.dangerInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                const SizedBox(height: 22),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    foregroundColor: p.dangerInk,
                    side: BorderSide(color: p.dangerInk),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _confirmDeleteAll,
                  icon: const ExcludeSemantics(
                    child: Icon(Icons.delete_forever_outlined, size: 20),
                  ),
                  label: const Text('Delete all local data'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
