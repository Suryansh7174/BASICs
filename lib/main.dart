import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'domain/engine/background_route_evaluator.dart';
import 'ui/core/brand_mark.dart';
import 'ui/core/status_capsule.dart';
import 'ui/core/theme.dart';
import 'ui/features/ask/view_models/basics_view_model.dart';
import 'ui/features/ask/views/ask_screen.dart';
import 'ui/features/chipset_models/views/chipset_models_screen.dart';
import 'ui/features/onboarding/views/onboarding_screen.dart';
import 'ui/features/saved_facts/views/saved_facts_screen.dart';
import 'ui/features/settings_sources/views/accessibility_settings_screen.dart';
import 'ui/features/settings_sources/views/settings_sources_screen.dart';

/// Background Dart VM entrypoint invoked strictly in RAM by
/// BasicsAccessibilityService to evaluate a focused draft via BasicsRouter.
@pragma('vm:entry-point')
void basicsBackgroundRouterMain() {
  WidgetsFlutterBinding.ensureInitialized();
  BackgroundRouteEvaluator.registerChannel();
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const BasicsApp());
}

class BasicsApp extends StatefulWidget {
  const BasicsApp({super.key, this.viewModel});

  final BasicsViewModel? viewModel;

  @override
  State<BasicsApp> createState() => _BasicsAppState();
}

class _BasicsAppState extends State<BasicsApp> {
  late final BasicsViewModel _viewModel;
  late final bool _ownsViewModel;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel = widget.viewModel ?? BasicsViewModel();
    _viewModel.initialize();
  }

  @override
  void dispose() {
    if (_ownsViewModel) {
      _viewModel.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        return MaterialApp(
          title: 'BASICs',
          debugShowCheckedModeBanner: false,
          theme: buildBasicsTheme(Brightness.light),
          darkTheme: buildBasicsTheme(Brightness.dark),
          themeMode: _viewModel.themeMode,
          home: !_viewModel.isReady
              ? const _StartupScreen()
              : (!_viewModel.onboardingCompleted
                  ? OnboardingScreen(viewModel: _viewModel)
                  : BasicsShell(viewModel: _viewModel)),
        );
      },
    );
  }
}

class _StartupScreen extends StatelessWidget {
  const _StartupScreen();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.canvas,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const BasicsBrandMark(height: 36),
            const SizedBox(height: 10),
            Text(
              'Loading encrypted local state…',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class BasicsShell extends StatefulWidget {
  const BasicsShell({super.key, required this.viewModel});

  final BasicsViewModel viewModel;

  @override
  State<BasicsShell> createState() => _BasicsShellState();
}

class _BasicsShellState extends State<BasicsShell> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_handleViewModelEvents);
    _scheduleEventDrain();
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_handleViewModelEvents);
    super.dispose();
  }

  void _handleViewModelEvents() {
    _scheduleEventDrain();
  }

  void _scheduleEventDrain() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final route = widget.viewModel.consumePendingRoute();
      if (route == 'accessibility_settings') {
        setState(() => _selectedIndex = 3);
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                AccessibilitySettingsScreen(viewModel: widget.viewModel),
          ),
        );
      } else if (widget.viewModel.consumePendingSwitchToAsk()) {
        Navigator.of(context).popUntil((r) => r.isFirst);
        if (_selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
        }
      }
    });
  }

  void _showStatusDetails(BuildContext context) {
    final vm = widget.viewModel;
    final p = context.palette;
    final counts = vm.usageCounts;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Local runtime status',
                        style: Theme.of(ctx).textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close status details',
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: Icon(Icons.close, color: p.inkPrimary),
                    ),
                  ],
                ),
                const Divider(),
                const SizedBox(height: 12),
                _StatusLine(label: 'Current state', value: vm.statusLabel),
                const SizedBox(height: 8),
                _StatusLine(
                  label: 'Answered locally today',
                  value: '${counts.answersToday()}',
                ),
                const SizedBox(height: 8),
                _StatusLine(
                  label: 'Chipset runtime',
                  value: vm.modelCatalog.loadedBackend ??
                      (vm.modelCatalog.activeModel != null
                          ? '${vm.modelCatalog.activeModel!.displayName} (ready)'
                          : 'Rules & reference pack only'),
                ),
                const SizedBox(height: 8),
                _StatusLine(
                  label: 'Internet & web policy',
                  value: vm.liveWebEnabled
                      ? 'Offline-first + Live Web feeds (zero AI APIs)'
                      : 'Strict 100% offline (downloads only)',
                ),
                const SizedBox(height: 8),
                _StatusLine(
                  label: 'Selected AI apps',
                  value: vm.accessibilityState.isActivelyWatching
                      ? 'Opt-in suggestions active (${vm.accessibilityState.selectedCount})'
                      : 'Not monitored; user-shared only',
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final brightness = Theme.of(context).brightness;

    return PopScope(
      canPop: _selectedIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: p.systemOverlayStyle(brightness),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 720;

            final page = switch (_selectedIndex) {
              0 => AskScreen(
                  viewModel: widget.viewModel,
                  useBottomSafeInset: isWide,
                  onGoToSavedFacts: () => setState(() => _selectedIndex = 2),
                  onGoToModels: () => setState(() => _selectedIndex = 1),
                ),
              1 => ChipsetModelsScreen(
                  viewModel: widget.viewModel,
                  onRunSamplePromptInAsk: () {
                    setState(() => _selectedIndex = 0);
                    widget.viewModel.submitQuery(
                      'Explain in two simple sentences why the sky appears blue.',
                      forceChipsetModel: true,
                    );
                  },
                ),
              2 => SavedFactsScreen(viewModel: widget.viewModel),
              _ => SettingsSourcesScreen(viewModel: widget.viewModel),
            };

            return Scaffold(
              appBar: AppBar(
                toolbarHeight: 62,
                shape: Border(bottom: BorderSide(color: p.border)),
                titleSpacing: 16,
                title: Row(
                  children: [
                    const Flexible(
                      flex: 0,
                      child: BasicsBrandMark(height: 26),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: ListenableBuilder(
                          listenable: widget.viewModel,
                          builder: (context, _) {
                            return BasicsStatusCapsule(
                              label: widget.viewModel.statusLabel,
                              isWorking: widget.viewModel.isWorking,
                              onTap: () => _showStatusDetails(context),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              body: isWide
                  ? Row(
                      children: [
                        NavigationRail(
                          selectedIndex: _selectedIndex,
                          onDestinationSelected: (i) =>
                              setState(() => _selectedIndex = i),
                          labelType: NavigationRailLabelType.all,
                          destinations: const [
                            NavigationRailDestination(
                              icon: Icon(Icons.question_answer_outlined),
                              selectedIcon: Icon(Icons.question_answer),
                              label: Text('Ask'),
                            ),
                            NavigationRailDestination(
                              icon: Icon(Icons.memory_outlined),
                              selectedIcon: Icon(Icons.memory),
                              label: Text('Models'),
                            ),
                            NavigationRailDestination(
                              icon: Icon(Icons.bookmark_border),
                              selectedIcon: Icon(Icons.bookmark),
                              label: Text('Saved facts'),
                            ),
                            NavigationRailDestination(
                              icon: Icon(Icons.tune_outlined),
                              selectedIcon: Icon(Icons.tune),
                              label: Text('Settings & Sources'),
                            ),
                          ],
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(child: page),
                      ],
                    )
                  : page,
              bottomNavigationBar: isWide
                  ? null
                  : DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(top: BorderSide(color: p.border)),
                      ),
                      child: NavigationBar(
                        selectedIndex: _selectedIndex,
                        onDestinationSelected: (i) =>
                            setState(() => _selectedIndex = i),
                        destinations: const [
                          NavigationDestination(
                            icon: Icon(Icons.question_answer_outlined),
                            selectedIcon: Icon(Icons.question_answer),
                            label: 'Ask',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.memory_outlined),
                            selectedIcon: Icon(Icons.memory),
                            label: 'Models',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.bookmark_border),
                            selectedIcon: Icon(Icons.bookmark),
                            label: 'Saved facts',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.tune_outlined),
                            selectedIcon: Icon(Icons.tune),
                            label: 'Settings',
                          ),
                        ],
                      ),
                    ),
            );
          },
        ),
      ),
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: p.inkPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
