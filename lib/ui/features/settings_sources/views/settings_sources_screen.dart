import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../ask/view_models/basics_view_model.dart';
import 'accessibility_settings_screen.dart';

/// Settings & Sources tab: measured local BASICs counts, plain-language
/// privacy & backup disclosure, and honest 12-topic offline source directory.
class SettingsSourcesScreen extends StatelessWidget {
  const SettingsSourcesScreen({super.key, required this.viewModel});

  final BasicsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final counts = viewModel.usageCounts;
        final docs = viewModel.knowledgePack;

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              children: [
                Text(
                  'Settings & Sources',
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                const SizedBox(height: 16),

                // Single factual local-only activity summary strip
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: p.panel,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Measured local activity',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      LayoutBuilder(
                        builder: (context, box) {
                          final twoCol = box.maxWidth >= 360;
                          final itemWidth = twoCol
                              ? (box.maxWidth - 12) / 2
                              : box.maxWidth;
                          return Wrap(
                            spacing: 12,
                            runSpacing: 10,
                            children: [
                              SizedBox(
                                width: itemWidth,
                                child: _MeasuredRow(
                                  label: 'Answered locally today',
                                  value: '${counts.answersToday()}',
                                ),
                              ),
                              SizedBox(
                                width: itemWidth,
                                child: _MeasuredRow(
                                  label: 'Local answers this week',
                                  value: '${counts.answersThisWeek()}',
                                ),
                              ),
                              SizedBox(
                                width: itemWidth,
                                child: _MeasuredRow(
                                  label: 'From Share / Select text',
                                  value: '${counts.fromSharedOrSelectedCount}',
                                ),
                              ),
                              SizedBox(
                                width: itemWidth,
                                child: _MeasuredRow(
                                  label: 'Answered on this device',
                                  value: '${counts.totalLocalAnswers}',
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Counts reflect answers completed inside BASICs on this phone only. BASICs never tracks other apps or estimates remote AI tokens.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Preferences list
                const Divider(),
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                  title: const Text('Live Web Lookups (Keyless)'),
                  subtitle: const Text(
                    'Fetch live news, weather, stocks, and scores from public feeds cleanly without remote AI APIs.',
                  ),
                  value: viewModel.liveWebEnabled,
                  onChanged: (_) => viewModel.toggleLiveWeb(),
                ),
                const Divider(),
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                  title: const Text('Dark Forest Theme'),
                  subtitle: const Text(
                    'Follows Android dark mode automatically, or toggle to override.',
                  ),
                  value: Theme.of(context).brightness == Brightness.dark,
                  onChanged: (dark) => viewModel.toggleDarkMode(dark),
                ),
                const Divider(),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                  title: const Text('AI-app suggestions (Optional)'),
                  subtitle: Text(
                    'Off by default. ${viewModel.accessibilityState.summaryLabel}',
                  ),
                  trailing: ExcludeSemantics(
                    child: Icon(Icons.chevron_right, color: p.inkPrimary),
                  ),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            AccessibilitySettingsScreen(viewModel: viewModel),
                      ),
                    );
                  },
                ),
                const Divider(),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                  title: const Text('Review Onboarding & Android Flows'),
                  subtitle: const Text(
                    'See how Select Text, Share to BASICs, and local privacy work.',
                  ),
                  trailing: ExcludeSemantics(
                    child: Icon(Icons.chevron_right, color: p.inkPrimary),
                  ),
                  onTap: viewModel.reopenOnboarding,
                ),
                const Divider(),
                const SizedBox(height: 18),

                // Plain-language Privacy, Storage & Backup Disclosure
                Text(
                  'Privacy, Encryption & Android Flows',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  '• On Android, saved facts and local counts are encrypted with AES-256-GCM using a key stored in Android Keystore.\n'
                  '• Cloud auto-backup and device transfer are disabled in AndroidManifest.xml (allowBackup="false") so saved facts remain on this phone.\n'
                  '• Questions, saved facts, LiteRT-LM inference, and optional Accessibility checks run 100% offline on-device.\n'
                  '• When Live Web Lookups is enabled, real-time queries (weather, news, prices, sports) fetch public feeds directly and synthesize on-device—zero external AI APIs are used.\n'
                  '• BASICs requests no contacts, location, microphone, or QUERY_ALL_PACKAGES permissions.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 22),
                const Divider(),
                const SizedBox(height: 16),

                // Curated Knowledge Library
                Text(
                  'Offline Knowledge Library (${docs.length} curated topics)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Covers ${docs.length} open educational and public-safety references (NCERT, NIST, OpenStax, NASA, WHO, CISA, I4C, PlainLanguage.gov)—strictly separated from your personal vault.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                for (var i = 0; i < docs.length; i++) ...[
                  if (i > 0) const Divider(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                docs[i].title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                docs[i].category,
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: p.inkSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Publisher: ${docs[i].publisher} | Updated: ${docs[i].updatedDate}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Text(
                          'License: ${docs[i].license}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Text(
                          'Source ID: ${docs[i].sourceUrlOrId}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MeasuredRow extends StatelessWidget {
  const _MeasuredRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'AtkinsonHyperlegible',
              fontSize: 21,
              fontWeight: FontWeight.w700,
              color: p.inkPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
