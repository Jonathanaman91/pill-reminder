import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import '../auth/domain/auth_user.dart';
import '../dashboard/view/dashboard_screen.dart';
import '../facilities/view/nearby_screen.dart';
import '../history/view/history_screen.dart';
import '../medications/view/medications_screen.dart';
import '../profile/view/profile_tab.dart';

/// Five tabs: Today (the dose dashboard), Meds (search, edit or delete what
/// is saved), History (the last 30 days), Nearby (pharmacies & clinics) and
/// Profile (display name, photo, appearance and the health profile).
///
/// IndexedStack keeps each tab alive when switching, so the dashboard
/// doesn't reload. The other tabs are only built the first time they're
/// opened, so the app never asks for location until the user wants the map.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.user,
    required this.onAddMedication,
    required this.onOpenAccount,
  });

  final AuthUser user;
  final VoidCallback onAddMedication;
  final VoidCallback onOpenAccount;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  final _opened = <int>{0};

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: context.colors.background,
      child: Column(
        children: [
          Expanded(
            // The NavigationBar below handles the bottom safe area, so the
            // tabs don't need to leave room for it again.
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: true,
              child: IndexedStack(
              index: _index,
              children: [
                DashboardScreen(
                  onAddMedication: widget.onAddMedication,
                  onOpenAccount: widget.onOpenAccount,
                ),
                if (_opened.contains(1))
                  MedicationsScreen(onAddMedication: widget.onAddMedication)
                else
                  const SizedBox.shrink(),
                if (_opened.contains(2)) const HistoryScreen() else const SizedBox.shrink(),
                if (_opened.contains(3)) const NearbyScreen() else const SizedBox.shrink(),
                if (_opened.contains(4))
                  ProfileTab(user: widget.user, onOpenAccount: widget.onOpenAccount)
                else
                  const SizedBox.shrink(),
              ],
              ),
            ),
          ),
          NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() {
              _index = i;
              _opened.add(i);
            }),
            destinations: const [
              NavigationDestination(
                  icon: Icon(Icons.today_outlined),
                  selectedIcon: Icon(Icons.today_rounded),
                  label: 'Today'),
              NavigationDestination(
                  icon: Icon(Icons.medication_outlined),
                  selectedIcon: Icon(Icons.medication_rounded),
                  label: 'Meds',
                  tooltip: 'Medications'),
              NavigationDestination(icon: Icon(Icons.history_rounded), label: 'History'),
              NavigationDestination(
                  icon: Icon(Icons.local_hospital_outlined),
                  selectedIcon: Icon(Icons.local_hospital_rounded),
                  label: 'Nearby'),
              NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded),
                  label: 'Profile'),
            ],
          ),
        ],
      ),
    );
  }
}
