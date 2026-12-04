import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/platform/file_saver_service.dart';
import 'package:frantend/features/product_import/data/import_file_picker.dart';
import 'package:frantend/features/product_import/domain/import_models.dart';
import 'package:frantend/features/product_import/domain/import_repository.dart';
import 'package:frantend/features/product_import/presentation/cubit/product_import_cubit.dart';
import 'package:frantend/features/product_import/presentation/cubit/product_import_state.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// M5-S2 Basic Product Import screen backed by shared [ProductImportCubit].
class MobileProductImportPage extends StatefulWidget {
  const MobileProductImportPage({
    super.key,
    this.cubit,
    this.filePicker,
  });

  final ProductImportCubit? cubit;
  final ImportFilePicker? filePicker;

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => const MobileProductImportPage(),
      ),
    );
  }

  @override
  State<MobileProductImportPage> createState() =>
      _MobileProductImportPageState();
}

class _MobileProductImportPageState extends State<MobileProductImportPage> {
  late final ProductImportCubit _cubit =
      widget.cubit ??
      ProductImportCubit(repository: sl<ProductImportRepository>());
  late final ImportFilePicker _picker =
      widget.filePicker ?? ImportFilePicker(sl<FileSaverService>());

  @override
  void initState() {
    super.initState();
    if (widget.cubit == null) {
      unawaited(_cubit.start());
    }
  }

  @override
  void dispose() {
    if (widget.cubit == null) {
      unawaited(_cubit.close());
    }
    super.dispose();
  }

  Future<void> _pickFile() async {
    final picked = await _picker.pick();
    if (picked == null || !mounted) return;
    switch (picked) {
      case PickedOk(:final file):
        await _cubit.chooseFile(file);
      case PickedWrongType(:final name):
        _cubit.rejectFile(name);
      case PickedUnreadable(:final name):
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text('Could not read $name')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      appBar: AppBar(
        backgroundColor: AppDesignColors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const AppIcon(AppIcons.back, size: 22),
        ),
        title: const Text('Import products'),
      ),
      body: BlocBuilder<ProductImportCubit, ProductImportState>(
        bloc: _cubit,
        builder: (context, state) {
          return ListView(
            padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
            children: [
              if (state.offline) ...[
                Container(
                  padding: const EdgeInsets.all(AppDesignSpacing.md),
                  decoration: BoxDecoration(
                    color: AppDesignColors.warningTint,
                    borderRadius: BorderRadius.circular(AppDesignRadii.input),
                    border: Border.all(color: AppDesignColors.warningBorder),
                  ),
                  child: Text(
                    'Offline · Importing needs internet. Your chosen file stays ready.',
                    style: AppDesignTypography.bodySm.copyWith(
                      color: AppDesignColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: AppDesignSpacing.sm),
              ],
              if (state.error != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppDesignSpacing.md),
                  decoration: BoxDecoration(
                    color: AppDesignColors.udhaarTint,
                    borderRadius: BorderRadius.circular(AppDesignRadii.input),
                  ),
                  child: Text(
                    state.error!,
                    style: AppDesignTypography.bodySm.copyWith(
                      color: AppDesignColors.udhaar,
                    ),
                  ),
                ),
                const SizedBox(height: AppDesignSpacing.sm),
              ],
              switch (state.step) {
                ImportStep.choose => _buildChooseStep(state),
                ImportStep.review => _buildReviewStep(state),
                ImportStep.done => _buildDoneStep(state),
              },
            ],
          );
        },
      ),
    );
  }

  Widget _buildChooseStep(ProductImportState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppDesignSpacing.md),
          decoration: BoxDecoration(
            color: AppDesignColors.surfaceCard,
            borderRadius: BorderRadius.circular(AppDesignRadii.card),
            border: Border.all(color: AppDesignColors.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Pick a CSV or Excel file', style: AppDesignTypography.titleMd),
              const SizedBox(height: AppDesignSpacing.xs),
              Text(
                'Choose a .csv or .xlsx spreadsheet (up to 5 MB) from your phone storage.',
                style: AppDesignTypography.bodySm,
              ),
              const SizedBox(height: AppDesignSpacing.md),
              AppButton(
                label: state.checking ? 'Checking file…' : 'Choose file',
                leadingIcon: AppIcons.posList,
                loading: state.checking,
                onPressed: state.checking ? null : _pickFile,
              ),
            ],
          ),
        ),
        if (state.batches.isNotEmpty) ...[
          const SizedBox(height: AppDesignSpacing.md),
          Text('Recent imports', style: AppDesignTypography.titleMd),
          const SizedBox(height: AppDesignSpacing.xs),
          for (final b in state.batches)
            Padding(
              padding: const EdgeInsets.only(bottom: AppDesignSpacing.sm),
              child: Container(
                padding: const EdgeInsets.all(AppDesignSpacing.md12),
                decoration: BoxDecoration(
                  color: AppDesignColors.surfaceCard,
                  borderRadius: BorderRadius.circular(AppDesignRadii.card),
                  border: Border.all(color: AppDesignColors.borderSubtle),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            b.filename,
                            style: AppDesignTypography.labelMd,
                          ),
                          Text(
                            '${b.createdCount} added · ${b.updatedCount} updated',
                            style: AppDesignTypography.bodySm,
                          ),
                        ],
                      ),
                    ),
                    if (b.canUndo)
                      AppButton(
                        label: 'Undo',
                        variant: AppButtonVariant.secondary,
                        onPressed:
                            state.undoing ? null : () => _cubit.undo(b.id),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildReviewStep(ProductImportState state) {
    final s = state.summary;
    return Material(
      color: AppDesignColors.surfaceCard,
      borderRadius: BorderRadius.circular(AppDesignRadii.card),
      child: Container(
        padding: const EdgeInsets.all(AppDesignSpacing.md),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppDesignRadii.card),
          border: Border.all(color: AppDesignColors.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              state.file?.name ?? 'Review import',
              style: AppDesignTypography.titleMd,
            ),
            const SizedBox(height: AppDesignSpacing.xs),
            Text(
              '${s.create} new · ${s.update} updates · ${s.errors} problems',
              style: AppDesignTypography.bodyMd.tnum,
            ),
            const SizedBox(height: AppDesignSpacing.sm),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Create new categories & units automatically'),
              value: state.createAutomatically,
              onChanged: _cubit.setCreateAutomatically,
            ),
            if (state.setup.categories.isNotEmpty) ...[
              const SizedBox(height: AppDesignSpacing.sm),
              Text('Map categories', style: AppDesignTypography.labelMd),
              for (final item in state.setup.categories)
                DropdownButtonFormField<String?>(
                  initialValue: state.categoryMap[item.input],
                  decoration: InputDecoration(labelText: item.input),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Create automatically'),
                    ),
                    for (final c in state.options.categories)
                      DropdownMenuItem<String?>(
                        value: c.id,
                        child: Text(c.label),
                      ),
                  ],
                  onChanged: (v) => _cubit.mapCategory(item.input, v),
                ),
            ],
            if (state.setup.units.isNotEmpty) ...[
              const SizedBox(height: AppDesignSpacing.sm),
              Text('Map units', style: AppDesignTypography.labelMd),
              for (final item in state.setup.units)
                DropdownButtonFormField<String?>(
                  initialValue: state.unitMap[item.input],
                  decoration: InputDecoration(labelText: item.input),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Create automatically'),
                    ),
                    for (final u in state.options.units)
                      DropdownMenuItem<String?>(
                        value: u.id,
                        child: Text(u.label),
                      ),
                  ],
                  onChanged: (v) => _cubit.mapUnit(item.input, v),
                ),
            ],
            const SizedBox(height: AppDesignSpacing.md),
            AppButton(
              label: state.applying ? 'Importing…' : 'Import products',
              loading: state.applying,
              onPressed: state.applying || state.offline || !state.canApply
                  ? null
                  : _cubit.apply,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDoneStep(ProductImportState state) {
    final batch = state.appliedBatch;
    final s = state.applied?.summary ?? const ImportSummary();
    return Container(
      padding: const EdgeInsets.all(AppDesignSpacing.md),
      decoration: BoxDecoration(
        color: AppDesignColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppDesignRadii.card),
        border: Border.all(color: AppDesignColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Import complete', style: AppDesignTypography.headlineSm),
          const SizedBox(height: AppDesignSpacing.xs),
          Text(
            '${s.create} added · ${s.update} updated',
            style: AppDesignTypography.bodyMd.tnum,
          ),
          if (state.undoMessage != null) ...[
            const SizedBox(height: AppDesignSpacing.sm),
            Text(
              state.undoMessage!,
              style: AppDesignTypography.bodySm.copyWith(
                color: AppDesignColors.jama,
              ),
            ),
          ],
          const SizedBox(height: AppDesignSpacing.md),
          if (batch != null && batch.canUndo && state.undoResult == null) ...[
            AppButton(
              label: state.undoing ? 'Undoing…' : 'Undo import (24h)',
              variant: AppButtonVariant.secondary,
              loading: state.undoing,
              onPressed: state.undoing ? null : () => _cubit.undo(batch.id),
            ),
            const SizedBox(height: AppDesignSpacing.sm),
          ],
          AppButton(
            label: 'Done',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}
