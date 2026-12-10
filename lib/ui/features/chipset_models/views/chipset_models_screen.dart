import 'package:flutter/material.dart';

import '../../../../domain/models/chipset_models.dart';
import '../../../core/theme.dart';
import '../../ask/view_models/basics_view_model.dart';

/// Device Cookbook hardware profiler and local `.litertlm` model manager.
/// Inspects real Android RAM, SoC, Vulkan/OpenCL, and NPU dispatch specs
/// without fabricating hardware support or hiding CPU fallbacks.
class ChipsetModelsScreen extends StatefulWidget {
  const ChipsetModelsScreen({
    super.key,
    required this.viewModel,
    required this.onRunSamplePromptInAsk,
  });

  final BasicsViewModel viewModel;
  final VoidCallback onRunSamplePromptInAsk;

  @override
  State<ChipsetModelsScreen> createState() => _ChipsetModelsScreenState();
}

class _ChipsetModelsScreenState extends State<ChipsetModelsScreen> {
  static const List<({String id, String label})> _backends = [
    (id: 'auto', label: 'Auto'),
    (id: 'npu', label: 'NPU'),
    (id: 'gpu', label: 'GPU'),
    (id: 'cpu', label: 'CPU'),
  ];

  @override
  void initState() {
    super.initState();
    widget.viewModel.refreshChipsetCatalog();
  }

  String _formatBytesMb(int bytes) {
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(0)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final hw = vm.chipsetProfile;
        final catalog = vm.modelCatalog;
        final dl = vm.downloadProgress;
        final active = catalog.activeModel;

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              children: [
                Text(
                  'Chipset & Models',
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'Pre-installed Qwen3 0.6B INT4 runs locally on your phone chipset via LiteRT-LM. Instant math, units, dates, actions, and saved facts run in <5 ms without loading neural weights.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: p.inkSecondary,
                      ),
                ),
                const SizedBox(height: 18),

                // Device Cookbook telemetry surface (flat panel with hairline rows)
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
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Device hardware profile',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              foregroundColor: p.inkPrimary,
                            ),
                            onPressed: vm.refreshChipsetCatalog,
                            child: const Text('Refresh'),
                          ),
                        ],
                      ),
                      const Divider(height: 16),
                      _SpecRow(label: 'Device', value: hw.deviceLabel),
                      const SizedBox(height: 6),
                      _SpecRow(label: 'SoC / Chipset', value: hw.socLabel),
                      const SizedBox(height: 6),
                      _SpecRow(
                        label: 'Memory',
                        value:
                            '${hw.availRamMb} MB free / ${hw.totalRamMb} MB total',
                      ),
                      const SizedBox(height: 6),
                      _SpecRow(
                        label: 'Free storage',
                        value: '${hw.freeStorageMb} MB',
                      ),
                      const SizedBox(height: 6),
                      _SpecRow(
                        label: 'Compute & GPU',
                        value:
                            '${hw.cpuCores} cores, ${hw.vulkanVersionLabel}${hw.hasOpenCl ? ', OpenCL' : ''}',
                      ),
                      const SizedBox(height: 6),
                      _SpecRow(label: 'NPU status', value: hw.npuDetailLabel),
                      const SizedBox(height: 6),
                      _SpecRow(
                        label: 'Safe bundle limit',
                        value: 'Up to ~${hw.recommendedMaxModelMb} MB on RAM',
                      ),
                      const Divider(height: 22),
                      Text(
                        'Preferred accelerator',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Auto picks NPU when vendor dispatch is present, then GPU (OpenCL), falling back to CPU (${hw.recommendedThreadCount} threads).',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _backends.map((b) {
                          final selected = catalog.preferredBackend == b.id;
                          return ChoiceChip(
                            backgroundColor: p.panelSubtle,
                            checkmarkColor: p.accent,
                            materialTapTargetSize:
                                MaterialTapTargetSize.padded,
                            label: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 6,
                              ),
                              child: Text(b.label),
                            ),
                            selected: selected,
                            selectedColor: p.softAccentBg,
                            labelStyle: TextStyle(
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                              color: p.inkPrimary,
                            ),
                            side: BorderSide(
                              color: selected ? p.accent : p.border,
                            ),
                            onSelected: (_) => vm.setPreferredBackend(b.id),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Active runtime & local offline import bar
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
                        'Runtime & offline import',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        active == null
                            ? 'No .litertlm model downloaded or imported yet. Download over Wi-Fi below or import a file from device storage.'
                            : (catalog.loadedModelId == active.id
                                ? 'Loaded in memory: ${active.displayName} (${catalog.loadedBackend ?? 'CPU'}).'
                                : 'Active default: ${active.displayName} (loads cleanly on first query or tap Load into RAM).'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (vm.modelActionMessage != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          vm.modelActionMessage!,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: p.inkPrimary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (active != null &&
                              catalog.loadedModelId != active.id)
                            FilledButton(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(48, 48),
                                backgroundColor: p.accent,
                                foregroundColor: p.onAccent,
                              ),
                              onPressed: vm.isLoadingModel
                                  ? null
                                  : () => vm.loadActiveChipsetModel(active.id),
                              child: Text(
                                vm.isLoadingModel
                                    ? 'Loading model…'
                                    : 'Load into RAM',
                              ),
                            ),
                          if (catalog.loadedModelId != null)
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(48, 48),
                                foregroundColor: p.inkPrimary,
                                side: BorderSide(color: p.border),
                              ),
                              onPressed: vm.unloadChipsetModel,
                              child: const Text('Unload'),
                            ),
                          if (active != null)
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(48, 48),
                                foregroundColor: p.inkPrimary,
                                side: BorderSide(color: p.border),
                              ),
                              onPressed: widget.onRunSamplePromptInAsk,
                              child: const Text('Test in Ask'),
                            ),
                          if (catalog.canRestoreBundled)
                            FilledButton(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(48, 48),
                                backgroundColor: p.accent,
                                foregroundColor: p.onAccent,
                              ),
                              onPressed: vm.restoreBundledChipsetModel,
                              child: const Text('Restore built-in Qwen3'),
                            ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              foregroundColor: p.inkPrimary,
                              side: BorderSide(color: p.border),
                            ),
                            onPressed: vm.importLocalChipsetModel,
                            icon: const ExcludeSemantics(
                              child: Icon(Icons.folder_open_outlined, size: 18),
                            ),
                            label: const Text('Import .litertlm'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 16),

                Text(
                  'Open-weight models (${catalog.models.length})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Downloads fetch .litertlm files from Hugging Face into private app storage only when you tap Download.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),

                for (var i = 0; i < catalog.models.length; i++) ...[
                  if (i > 0) const Divider(height: 24),
                  _ModelRow(
                    model: catalog.models[i],
                    hardware: hw,
                    downloadProgress: dl?.modelId == catalog.models[i].id
                        ? dl
                        : null,
                    anyDownloading: catalog.downloadingModelId != null,
                    isLoadingModel: vm.isLoadingModel,
                    formatBytesMb: _formatBytesMb,
                    onDownload: () =>
                        vm.downloadChipsetModel(catalog.models[i].id),
                    onCancelDownload: vm.cancelChipsetDownload,
                    onSetActive: () =>
                        vm.setActiveChipsetModel(catalog.models[i].id),
                    onLoadNow: () =>
                        vm.loadActiveChipsetModel(catalog.models[i].id),
                    onDelete: () => vm.deleteChipsetModel(catalog.models[i].id),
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

class _SpecRow extends StatelessWidget {
  const _SpecRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 3,
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 13.5,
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

class _ModelRow extends StatelessWidget {
  const _ModelRow({
    required this.model,
    required this.hardware,
    required this.downloadProgress,
    required this.anyDownloading,
    required this.isLoadingModel,
    required this.formatBytesMb,
    required this.onDownload,
    required this.onCancelDownload,
    required this.onSetActive,
    required this.onLoadNow,
    required this.onDelete,
  });

  final LocalChipsetModel model;
  final ChipsetProfile hardware;
  final ModelDownloadProgress? downloadProgress;
  final bool anyDownloading;
  final bool isLoadingModel;
  final String Function(int bytes) formatBytesMb;
  final VoidCallback onDownload;
  final VoidCallback onCancelDownload;
  final VoidCallback onSetActive;
  final VoidCallback onLoadNow;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fitsRam = model.fitsRam(hardware.totalRamMb);
    final isDl = downloadProgress != null || model.isDownloading;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                model.displayName,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: model.isLoaded
                    ? p.softAccentBg
                    : (model.isInstalled ? p.panelSubtle : p.panel),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: model.isActive ? p.accent : p.border,
                ),
              ),
              child: Text(
                model.isLoaded
                    ? 'Loaded'
                    : (model.isActive
                        ? (model.hasBundledAsset ? 'Built-in (Active)' : 'Active')
                        : (model.isInstalled
                            ? (model.hasBundledAsset ? 'Built-in' : 'Ready')
                            : (model.hasBundledAsset
                                ? 'Built-in, ${model.sizeMb} MB'
                                : '${model.sizeMb} MB'))),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: p.inkPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '${model.license}, ${model.sizeMb} MB — ${model.recommendedNote}',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
        ),
        const SizedBox(height: 4),
        Text(
          model.summary,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (!fitsRam) ...[
          const SizedBox(height: 4),
          Text(
            'Note: Recommends ~${model.minRamMb} MB total RAM (${hardware.totalRamMb} MB detected on device).',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: p.warnInk,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
        if (model.isInstalled && model.supportedBackends.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            'Backends: ${model.supportedBackends.join(', ')} (Context: ${model.maxContextTokens} tokens)',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
        ],
        if (isDl) ...[
          const SizedBox(height: 10),
          Semantics(
            label: 'Model download progress',
            child: LinearProgressIndicator(
              value: downloadProgress?.state == 'verifying'
                  ? null
                  : downloadProgress?.fraction,
              backgroundColor: p.panelSubtle,
              color: p.accent,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            downloadProgress?.state == 'verifying'
                ? 'Verifying .litertlm metadata…'
                : (downloadProgress?.state == 'extracting'
                    ? 'Unpacking built-in model: ${formatBytesMb(downloadProgress?.downloadedBytes ?? 0)} / ${formatBytesMb(downloadProgress?.totalBytes ?? model.expectedBytes)}'
                    : 'Downloading: ${formatBytesMb(downloadProgress?.downloadedBytes ?? 0)} / ${formatBytesMb(downloadProgress?.totalBytes ?? model.expectedBytes)}'),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
        ],
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (isDl)
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: p.dangerInk,
                  side: BorderSide(color: p.dangerInk),
                ),
                onPressed: onCancelDownload,
                child: const Text('Cancel'),
              )
            else if (!model.isInstalled && !model.isImported)
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  backgroundColor: p.accent,
                  foregroundColor: p.onAccent,
                ),
                onPressed: anyDownloading ? null : onDownload,
                child: const Text('Download'),
              )
            else ...[
              if (!model.isActive)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    foregroundColor: p.inkPrimary,
                    side: BorderSide(color: p.border),
                  ),
                  onPressed: onSetActive,
                  child: const Text('Set active'),
                ),
              if (!model.isLoaded)
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    backgroundColor: p.accent,
                    foregroundColor: p.onAccent,
                  ),
                  onPressed: isLoadingModel ? null : onLoadNow,
                  child: const Text('Load'),
                ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: p.dangerInk,
                  side: BorderSide(color: p.border),
                ),
                onPressed: onDelete,
                child: const Text('Remove'),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
