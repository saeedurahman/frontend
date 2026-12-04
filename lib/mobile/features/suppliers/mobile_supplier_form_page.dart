import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/connectivity/connectivity_probe.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/features/suppliers/presentation/cubit/supplier_form_cubit.dart';
import 'package:frantend/features/suppliers/presentation/cubit/supplier_form_state.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// M5-S3 Supplier create/edit screen backed by [SupplierFormCubit]
/// (offline-safe via shared [OfflineSuppliersRepository] outbox).
class MobileSupplierFormPage extends StatefulWidget {
  const MobileSupplierFormPage({
    super.key,
    this.supplierId,
    this.cubit,
    this.connectivityProbe,
  });

  final String? supplierId;
  final SupplierFormCubit? cubit;
  final ConnectivityProbe? connectivityProbe;

  static Future<bool?> open(
    BuildContext context, {
    String? supplierId,
  }) {
    return Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MobileSupplierFormPage(supplierId: supplierId),
      ),
    );
  }

  @override
  State<MobileSupplierFormPage> createState() => _MobileSupplierFormPageState();
}

class _MobileSupplierFormPageState extends State<MobileSupplierFormPage> {
  late final SupplierFormCubit _cubit =
      widget.cubit ?? sl<SupplierFormCubit>();
  late final ConnectivityProbe? _probe = widget.connectivityProbe ??
      (sl.isRegistered<ConnectivityProbe>() ? sl<ConnectivityProbe>() : null);
  StreamSubscription<ReachabilityStatus>? _connSub;
  bool _offline = false;

  final _nameCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _taxCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _termsCtrl = TextEditingController(text: '30');
  bool _hydrated = false;

  @override
  void initState() {
    super.initState();
    _offline = _probe?.current == ReachabilityStatus.offline;
    _connSub = _probe?.status.listen((s) {
      if (mounted) setState(() => _offline = s == ReachabilityStatus.offline);
    });
    if (widget.cubit == null) {
      if (widget.supplierId != null) {
        unawaited(_cubit.loadForEdit(widget.supplierId!));
      } else {
        _cubit.initCreate();
        _hydrated = true;
      }
    } else {
      _hydrateFromState(_cubit.state);
    }
  }

  void _hydrateFromState(SupplierFormState s) {
    if (_hydrated || s.isLoading) return;
    _hydrated = true;
    _nameCtrl.text = s.name;
    _contactCtrl.text = s.contactPerson;
    _phoneCtrl.text = s.phone;
    _emailCtrl.text = s.email;
    _taxCtrl.text = s.taxId;
    _addressCtrl.text = s.addressLine1;
    _cityCtrl.text = s.city;
    _termsCtrl.text = s.paymentTermsDays;
  }

  @override
  void dispose() {
    unawaited(_connSub?.cancel() ?? Future<void>.value());
    _nameCtrl.dispose();
    _contactCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _taxCtrl.dispose();
    _addressCtrl.dispose();
    _cityCtrl.dispose();
    _termsCtrl.dispose();
    if (widget.cubit == null) unawaited(_cubit.close());
    super.dispose();
  }

  Future<void> _submit() async {
    final err = await _cubit.submit();
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.supplierId != null;

    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      appBar: AppBar(
        backgroundColor: AppDesignColors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const AppIcon(AppIcons.back, size: 22),
        ),
        title: Text(isEdit ? 'Edit supplier' : 'New supplier'),
      ),
      body: BlocConsumer<SupplierFormCubit, SupplierFormState>(
        bloc: _cubit,
        listener: (context, state) => _hydrateFromState(state),
        builder: (context, state) {
          if (state.isLoading) {
            return const Padding(
              padding: EdgeInsets.all(AppDesignSpacing.screenHorizontal),
              child: AppProductGridSkeleton(itemCount: 5),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(AppDesignSpacing.screenHorizontal),
            children: [
              if (_offline) ...[
                Container(
                  padding: const EdgeInsets.all(AppDesignSpacing.md12),
                  decoration: BoxDecoration(
                    color: AppDesignColors.warningTint,
                    borderRadius: BorderRadius.circular(AppDesignRadii.input),
                    border: Border.all(color: AppDesignColors.warningBorder),
                  ),
                  child: Text(
                    'Offline · Changes save to the device and sync when connected.',
                    style: AppDesignTypography.bodySm,
                  ),
                ),
                const SizedBox(height: AppDesignSpacing.sm),
              ],
              if (state.errors['_general'] != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppDesignSpacing.md12),
                  decoration: BoxDecoration(
                    color: AppDesignColors.udhaarTint,
                    borderRadius: BorderRadius.circular(AppDesignRadii.input),
                  ),
                  child: Text(
                    state.errors['_general']!,
                    style: AppDesignTypography.bodySm.copyWith(
                      color: AppDesignColors.udhaar,
                    ),
                  ),
                ),
                const SizedBox(height: AppDesignSpacing.sm),
              ],
              TextField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: 'Supplier name *',
                  errorText: state.errors['name'],
                ),
                onChanged: _cubit.updateName,
              ),
              const SizedBox(height: AppDesignSpacing.sm),
              TextField(
                controller: _contactCtrl,
                decoration: const InputDecoration(labelText: 'Contact person'),
                onChanged: _cubit.updateContactPerson,
              ),
              const SizedBox(height: AppDesignSpacing.sm),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone number'),
                onChanged: _cubit.updatePhone,
              ),
              const SizedBox(height: AppDesignSpacing.sm),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
                onChanged: _cubit.updateEmail,
              ),
              const SizedBox(height: AppDesignSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _taxCtrl,
                      decoration: const InputDecoration(labelText: 'NTN / Tax ID'),
                      onChanged: _cubit.updateTaxId,
                    ),
                  ),
                  const SizedBox(width: AppDesignSpacing.sm),
                  Expanded(
                    child: TextField(
                      controller: _termsCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Payment terms (days)',
                      ),
                      onChanged: _cubit.updatePaymentTermsDays,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppDesignSpacing.sm),
              TextField(
                controller: _addressCtrl,
                decoration: const InputDecoration(labelText: 'Address'),
                onChanged: _cubit.updateAddressLine1,
              ),
              const SizedBox(height: AppDesignSpacing.sm),
              TextField(
                controller: _cityCtrl,
                decoration: const InputDecoration(labelText: 'City'),
                onChanged: _cubit.updateCity,
              ),
              const SizedBox(height: AppDesignSpacing.lg),
              AppButton(
                label: state.isSubmitting
                    ? 'Saving…'
                    : (isEdit ? 'Save changes' : 'Save supplier'),
                loading: state.isSubmitting,
                onPressed: state.isSubmitting ? null : _submit,
              ),
            ],
          );
        },
      ),
    );
  }
}
