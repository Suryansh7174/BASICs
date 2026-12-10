import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/brand_mark.dart';
import '../../../core/status_capsule.dart';
import '../../../core/theme.dart';
import '../../ask/view_models/basics_view_model.dart';

/// Short, skippable, accessible onboarding explaining how BASICs works locally,
/// how Android selected-text/Share entry points work, and consent for optional facts.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.viewModel});

  final BasicsViewModel viewModel;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _bdayCtrl = TextEditingController();
  final TextEditingController _cityCtrl = TextEditingController();
  bool _consentChecked = false;
  int _step = 0;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _bdayCtrl.dispose();
    _cityCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final brightness = Theme.of(context).brightness;

    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step > 0) {
          setState(() => _step = 0);
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: p.systemOverlayStyle(brightness),
        child: Scaffold(
          backgroundColor: p.canvas,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Flexible(
                            child: BasicsBrandMark(height: 30),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              foregroundColor: p.inkPrimary,
                            ),
                            onPressed: widget.viewModel.skipOnboarding,
                            child: const Text('Skip'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: BasicsStatusCapsule(
                          label: 'Ready offline',
                          isWorking: false,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'A calm, local-first helper on your phone.',
                        style: Theme.of(context).textTheme.displaySmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Handles math, units, saved facts, timers/alarms, and human-edited writing guides offline with pre-installed Qwen3 AI, plus keyless Live Web when online.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: p.inkSecondary,
                            ),
                      ),
                      const SizedBox(height: 20),
                      const Divider(),
                      if (_step == 0) ...[
                        const SizedBox(height: 18),
                        Text(
                          'How BASICs works on Android',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        const _EntryPointRow(
                          icon: Icons.edit_note_outlined,
                          title: 'Ask inside BASICs',
                          detail:
                              'Run pre-installed Qwen3 0.6B offline AI, deterministic math, units, device actions, verified school/safety notes, and guided templates.',
                        ),
                        const Divider(height: 24),
                        const _EntryPointRow(
                          icon: Icons.text_fields_outlined,
                          title: 'Select text in another app',
                          detail:
                              'Highlight text where supported and pick "Ask BASICs" from Android’s text toolbar to check only that selection.',
                        ),
                        const Divider(height: 24),
                        const _EntryPointRow(
                          icon: Icons.share_outlined,
                          title: 'Share or opt in to AI-app suggestions',
                          detail:
                              'Share plain text anytime, or optionally opt in under Settings so BASICs checks focused drafts on-device before you send.',
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          height: 48,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: p.accent,
                              foregroundColor: p.onAccent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () => setState(() => _step = 1),
                            child: const Text('Next: Optional Saved Facts'),
                          ),
                        ),
                      ] else ...[
                        const SizedBox(height: 18),
                        Text(
                          'Optional personal details',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Save details only if you want BASICs to answer "What name did I save?" or "When is my birthday?" offline. Stored encrypted on this device and excluded from cloud backups.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _nameCtrl,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Name (optional)',
                            helperText:
                                'Used only for local name lookups and templates.',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _bdayCtrl,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Birthday (optional)',
                            helperText:
                                'Used only when you ask for your saved birthday.',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _cityCtrl,
                          textInputAction: TextInputAction.done,
                          decoration: const InputDecoration(
                            labelText: 'City (optional)',
                            helperText: 'Saved strictly on this device.',
                          ),
                        ),
                        const SizedBox(height: 12),
                        CheckboxListTile(
                          value: _consentChecked,
                          tileColor: p.panel,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(color: p.border),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          controlAffinity: ListTileControlAffinity.leading,
                          title: const Text(
                            'Store these optional facts encrypted on this device. I can edit or delete them anytime.',
                            style: TextStyle(fontSize: 13.5),
                          ),
                          onChanged: (v) =>
                              setState(() => _consentChecked = v ?? false),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(48, 48),
                                  foregroundColor: p.inkPrimary,
                                  side: BorderSide(color: p.border),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                onPressed: widget.viewModel.skipOnboarding,
                                child: const Text('Skip for now'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(48, 48),
                                  backgroundColor: p.accent,
                                  foregroundColor: p.onAccent,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                onPressed: _consentChecked
                                    ? () => widget.viewModel
                                        .grantConsentAndSaveProfile(
                                          name: _nameCtrl.text,
                                          birthday: _bdayCtrl.text,
                                          city: _cityCtrl.text,
                                        )
                                    : null,
                                child: const Text('Save & Start'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EntryPointRow extends StatelessWidget {
  const _EntryPointRow({
    required this.icon,
    required this.title,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 22, color: p.accent),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 3),
              Text(detail, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}
