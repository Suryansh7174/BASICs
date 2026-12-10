import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../ask/view_models/basics_view_model.dart';

/// Optional, user-controlled settings and prominent disclosure screen for
/// pre-send AI-app suggestions via Android AccessibilityService.
class AccessibilitySettingsScreen extends StatefulWidget {
  const AccessibilitySettingsScreen({super.key, required this.viewModel});

  final BasicsViewModel viewModel;

  @override
  State<AccessibilitySettingsScreen> createState() =>
      _AccessibilitySettingsScreenState();
}

class _AccessibilitySettingsScreenState
    extends State<AccessibilitySettingsScreen> with WidgetsBindingObserver {
  bool _disclosureAccepted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _disclosureAccepted = widget.viewModel.accessibilityState.consentGiven;
    widget.viewModel.refreshAccessibilityState();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.viewModel.refreshAccessibilityState();
    }
  }

  Future<void> _showProminentDisclosureDialog() async {
    var localConsentChecked = false;
    final p = context.palette;

    final agreed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 20,
            ),
            contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
            title: const Text('Optional AI-app suggestions'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'If you turn this on, BASICs can read text in the AI apps you select so it can offer a local answer before you send. BASICs processes this text on your phone, does not save it as history, and does not send it to an AI service. You can choose which apps are included, pause the feature, or turn it off at any time. Android will show that an accessibility service is active.',
                  ),
                  const SizedBox(height: 14),
                  Container(
                    decoration: BoxDecoration(
                      color: p.panelSubtle,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: p.border),
                    ),
                    child: CheckboxListTile(
                      value: localConsentChecked,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      controlAffinity: ListTileControlAffinity.leading,
                      title: const Text(
                        'I want BASICs to evaluate focused drafts only in the AI apps I select.',
                        style: TextStyle(fontSize: 13.5),
                      ),
                      onChanged: (v) => setDialogState(
                        () => localConsentChecked = v ?? false,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: p.inkPrimary,
                ),
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Not now'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  backgroundColor: p.accent,
                  foregroundColor: p.onAccent,
                ),
                onPressed: localConsentChecked
                    ? () => Navigator.pop(ctx, true)
                    : null,
                child: const Text('I understand — continue'),
              ),
            ],
          );
        },
      ),
    );

    if (agreed == true) {
      setState(() => _disclosureAccepted = true);
      await widget.viewModel.grantAccessibilityConsentAndOpenSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final state = widget.viewModel.accessibilityState;
        final apps = state.allowedApps;

        return Scaffold(
          appBar: AppBar(
            title: const Text('AI-app suggestions'),
            shape: Border(bottom: BorderSide(color: p.border)),
          ),
          body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                  children: [
                    Text(
                      'Optional AI-app suggestions',
                      style: Theme.of(context).textTheme.displaySmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'If you turn this on, BASICs can read text in the AI apps you select so it can offer a local answer before you send. BASICs processes this text on your phone, does not save it as history, and does not send it to an AI service. You can choose which apps are included, pause the feature, or turn it off at any time. Android will show that an accessibility service is active.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: p.inkSecondary,
                          ),
                    ),
                    const SizedBox(height: 16),

                    // Service & Android Settings status banner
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
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'Android accessibility status',
                                style:
                                    Theme.of(context).textTheme.titleMedium,
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: state.isActivelyWatching
                                      ? p.softAccentBg
                                      : p.panelSubtle,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  state.summaryLabel,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: p.inkPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            state.serviceEnabledInSystem
                                ? 'BASICs accessibility access is enabled in Android Settings. Password fields and authentication codes are always ignored.'
                                : 'Off by default. Android’s Accessibility settings control whether BASICs can see focused fields in selected apps.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          if (state.serviceEnabledInSystem &&
                              !state.notificationsPermitted) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Notification permission is off: grant notifications so Android can display the active-suggestions status bar notice.',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: p.warnInk),
                            ),
                          ],
                          const SizedBox(height: 14),
                          if (!state.serviceEnabledInSystem) ...[
                            // No pre-checked consent box
                            CheckboxListTile(
                              value: _disclosureAccepted,
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              title: const Text(
                                'I understand this disclosure and want to enable local draft checks for apps I choose.',
                                style: TextStyle(fontSize: 13.5),
                              ),
                              onChanged: (v) => setState(
                                () => _disclosureAccepted = v ?? false,
                              ),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: p.accent,
                                  foregroundColor: p.onAccent,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                onPressed: _disclosureAccepted
                                    ? () => widget.viewModel
                                        .grantAccessibilityConsentAndOpenSettings()
                                    : _showProminentDisclosureDialog,
                                child: Text(
                                  _disclosureAccepted
                                      ? 'I understand — continue'
                                      : 'Review & Turn On',
                                ),
                              ),
                            ),
                          ] else ...[
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                if (state.isPausedNow)
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(48, 48),
                                      backgroundColor: p.accent,
                                      foregroundColor: p.onAccent,
                                    ),
                                    onPressed: widget.viewModel
                                        .resumeAccessibilitySuggestions,
                                    child: const Text('Resume suggestions'),
                                  )
                                else ...[
                                  OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(48, 48),
                                      foregroundColor: p.inkPrimary,
                                      side: BorderSide(color: p.border),
                                    ),
                                    onPressed: widget.viewModel
                                        .pauseAccessibilityOneHour,
                                    child: const Text('Pause for 1 hour'),
                                  ),
                                  OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(48, 48),
                                      foregroundColor: p.inkPrimary,
                                      side: BorderSide(color: p.border),
                                    ),
                                    onPressed: widget.viewModel
                                        .pauseAccessibilityIndefinitely,
                                    child: const Text(
                                      'Pause until I turn it back on',
                                    ),
                                  ),
                                ],
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(48, 48),
                                    foregroundColor: p.dangerInk,
                                    side: BorderSide(color: p.dangerInk),
                                  ),
                                  onPressed: widget.viewModel
                                      .openTurnOffAccessibilityInSettings,
                                  child:
                                      const Text('Turn off in Android settings'),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    const Divider(),
                    const SizedBox(height: 16),

                    // Narrowly scoped app allow-list (no QUERY_ALL_PACKAGES)
                    Text(
                      'Selected AI apps (allow-list)',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'BASICs only receives focus and editor text events for apps toggled on below. Custom editors or WebViews may not expose draft text.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    if (apps.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: p.panel,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: p.border),
                        ),
                        child: Text(
                          'Run on Android to view supported app status. BASICs never scans your full list of installed apps.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      )
                    else
                      for (var i = 0; i < apps.length; i++) ...[
                        if (i > 0) const Divider(),
                        SwitchListTile(
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 4),
                          title: Text(apps[i].displayName),
                          subtitle: Text(
                            '${apps[i].packageId}\n${apps[i].compatibilityStatus}'
                            '${apps[i].isInstalled ? " · Installed${apps[i].installedVersion != null ? " (${apps[i].installedVersion})" : ""}" : " · Not detected"}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          value: apps[i].isSelected,
                          onChanged: (value) => widget.viewModel
                              .setAllowedAppEnabled(apps[i].packageId, value),
                        ),
                      ],
                    const SizedBox(height: 20),
                    const Divider(),
                    const SizedBox(height: 14),

                    // Honest help section for unsupported editors
                    Text(
                      'Help & known limits',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '• “Suggestions aren’t available in this screen”: Android accessibility events cannot see drafts inside custom canvases, protected fields, or certain WebViews.\n'
                      '• When an on-device .litertlm model is downloaded in Models, general questions can also offer “Chipset AI · Local” processed strictly on your device.\n'
                      '• BASICs never intercepts or blocks another app’s Send button and never stores prompts as chat history.\n'
                      '• You can always use Android Share or text selection (“Ask BASICs”) without turning Accessibility on.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
