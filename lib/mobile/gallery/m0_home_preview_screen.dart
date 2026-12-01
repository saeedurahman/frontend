import 'package:flutter/material.dart';
import 'package:frantend/core/design/design.dart';
import 'package:frantend/core/storage/preferences_storage.dart';
import 'package:frantend/mobile/features/home/mobile_home_view.dart';
import 'package:frantend/mobile/gallery/m2_s1_debug_preview.dart';
import 'package:frantend/mobile/shell/mobile_access_map.dart';
import 'package:frantend/mobile/widgets/widgets.dart';

/// Debug-only M0 visual shell preview backed synchronously on frame 1 by real
/// [MobileHomeContent] and [M2S1PreviewBundle] (zero throw-away Home UI).
class M0HomePreviewScreen extends StatefulWidget {
  const M0HomePreviewScreen({
    super.key,
    this.initialGrid,
    this.initialColumns = 2,
    this.preferences,
  });

  final bool? initialGrid;
  final int initialColumns;
  final PreferencesStorage? preferences;

  @override
  State<M0HomePreviewScreen> createState() => _M0HomePreviewScreenState();
}

class _M0HomePreviewScreenState extends State<M0HomePreviewScreen> {
  late final M2S1PreviewBundle _bundle = createM2S1PreviewBundleSync(
    itemCount: 6,
    seedCart: true,
  );

  @override
  void dispose() {
    _bundle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppDesignColors.canvas,
      bottomNavigationBar: AppBottomNavBar(
        activeTab: AppMobileNavTab.home,
        onSelect: (_) {},
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const AppMobileTopBar(
              shopName: 'Sehat Pharmacy',
              branchName: 'Lahore Main',
              syncState: AppSyncState.allSynced,
              hasUnreadNotifications: true,
            ),
            Expanded(
              child: MobileHomeContent(
                permittedModes: MobileHomeMode.values,
                posCubit: _bundle.posCubit,
                customersCubit: _bundle.customersCubit,
                suppliersCubit: _bundle.suppliersCubit,
                autoInitCubits: false,
                initialGrid: widget.initialGrid,
                columns: widget.initialColumns,
                preferences: widget.preferences,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
