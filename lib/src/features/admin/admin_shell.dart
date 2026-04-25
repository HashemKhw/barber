import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:barber_shop_booking_mvp/src/core/app_theme.dart';
import 'package:barber_shop_booking_mvp/src/core/localization/app_localizations.dart';
import 'package:barber_shop_booking_mvp/src/data/models.dart';
import 'package:barber_shop_booking_mvp/src/features/profile/image_cropper_dialog.dart';
import 'package:barber_shop_booking_mvp/src/features/profile/profile_screen.dart';
import 'package:barber_shop_booking_mvp/src/state/providers.dart';
import 'package:barber_shop_booking_mvp/src/ui/common.dart';

part 'admin_barbers.dart';
part 'admin_shared.dart';
part 'admin_tabs.dart';

class AdminShell extends ConsumerStatefulWidget {
  const AdminShell({super.key, required this.user});

  final AppUser user;

  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell> {
  BarberProfile? _selectedManagedBarber;
  int _selectedSection = 0;

  bool get _isSuperAdmin => widget.user.role == AppRole.superAdmin;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final barbersAsync = ref.watch(barbersProvider);
    final sections = _buildSections(l10n);
    final safeSelectedSection = _selectedSection >= sections.length ? 0 : _selectedSection;
    final activeSection = sections[safeSelectedSection];

    return Directionality(
      textDirection: l10n.textDirection,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 920;
          return Scaffold(
            appBar: AppBar(
              title: Text(activeSection.label),
              actions: [
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert),
                  onSelected: (value) async {
                    if (value == 'profile') {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => AccountProfileScreen(user: widget.user),
                        ),
                      );
                      ref.invalidate(currentProfileProvider);
                    } else if (value == 'lang') {
                      ref.read(localeProvider.notifier).state =
                          ref.read(localeProvider).languageCode == 'ar'
                              ? const Locale('en')
                              : const Locale('ar');
                    } else if (value == 'logout') {
                      await ref.read(repositoryProvider).signOut();
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'profile',
                      child: Text(l10n.get('profile')),
                    ),
                    PopupMenuItem(
                      value: 'lang',
                      child: Text(l10n.get('language')),
                    ),
                    PopupMenuItem(
                      value: 'logout',
                      child: Text(l10n.get('logout')),
                    ),
                  ],
                ),
              ],
            ),
            drawer: isWide ? null : Drawer(child: _AdminSidebar(
              items: sections,
              selectedIndex: safeSelectedSection,
              onSelected: (index) {
                setState(() => _selectedSection = index);
                Navigator.of(context).pop();
              },
            )),
            body: barbersAsync.when(
              data: (barbers) {
                final barberOwnedByUser = barbers.cast<BarberProfile?>().firstWhere(
                      (barber) => barber?.userId == widget.user.id,
                      orElse: () => null,
                    );
                final hasSelectedBarber = _selectedManagedBarber != null &&
                    barbers.any((barber) => barber.id == _selectedManagedBarber!.id);
                if (_isSuperAdmin && !hasSelectedBarber && barbers.isNotEmpty) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    setState(() => _selectedManagedBarber = barbers.first);
                  });
                } else if (!_isSuperAdmin &&
                    barberOwnedByUser != null &&
                    _selectedManagedBarber?.id != barberOwnedByUser.id) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    setState(() => _selectedManagedBarber = barberOwnedByUser);
                  });
                }

                final managedBarber = _isSuperAdmin
                    ? _selectedManagedBarber
                    : barberOwnedByUser;
                final showBarberSelector = _isSuperAdmin && activeSection.usesBarberContext;
                final page = Column(
                  children: [
                    if (showBarberSelector)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                        child: DropdownButtonFormField<String>(
                          key: const Key('managedBarberDropdown'),
                          initialValue: managedBarber?.id,
                          decoration: InputDecoration(
                            labelText: l10n.get('selectBarber'),
                          ),
                          items: barbers
                              .map(
                                (barber) => DropdownMenuItem(
                                  value: barber.id,
                                  child: Text(barber.name),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            if (value == null) return;
                            setState(
                              () => _selectedManagedBarber = barbers.firstWhere(
                                (barber) => barber.id == value,
                              ),
                            );
                          },
                        ),
                      ),
                    Expanded(
                      child: _buildSectionBody(
                        context: context,
                        section: activeSection.id,
                        managedBarber: managedBarber,
                      ),
                    ),
                  ],
                );

                if (!isWide) return page;

                return Row(
                  children: [
                    _AdminSidebar(
                      items: sections,
                      selectedIndex: safeSelectedSection,
                      onSelected: (index) => setState(() => _selectedSection = index),
                    ),
                    Expanded(child: page),
                  ],
                );
              },
              error: (error, __) =>
                  Center(child: Text('${l10n.get('errorOccurred')}\n$error')),
              loading: () => const Center(child: CircularProgressIndicator()),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSectionBody({
    required BuildContext context,
    required String section,
    required BarberProfile? managedBarber,
  }) {
    final l10n = context.l10n;

    switch (section) {
      case 'dashboard':
        return _DashboardTab(
          viewer: widget.user,
          managedBarber: managedBarber,
        );
      case 'hours':
        return managedBarber == null
            ? _NoBarberSelected(label: l10n.get('chooseBarberFirst'))
            : _WorkingHoursTab(
                key: ValueKey('hours-${managedBarber.id}'),
                barber: managedBarber,
              );
      case 'slots':
        return managedBarber == null
            ? _NoBarberSelected(label: l10n.get('chooseBarberFirst'))
            : _ManageSlotsTab(
                key: ValueKey('slots-${managedBarber.id}'),
                barber: managedBarber,
              );
      case 'bookings':
        return _BookingsTab(
          viewer: widget.user,
          managedBarber: managedBarber,
        );
      case 'barbers':
        return const _ManageBarbersTab();
      default:
        return const SizedBox.shrink();
    }
  }

  List<_AdminSection> _buildSections(AppLocalizations l10n) {
    return [
      _AdminSection(
        id: 'dashboard',
        label: l10n.get('adminDashboard'),
        icon: Icons.dashboard_outlined,
        usesBarberContext: true,
      ),
      _AdminSection(
        id: 'hours',
        label: l10n.get('workingHours'),
        icon: Icons.schedule_outlined,
        usesBarberContext: true,
      ),
      _AdminSection(
        id: 'slots',
        label: l10n.get('manageSlots'),
        icon: Icons.grid_view_rounded,
        usesBarberContext: true,
      ),
      _AdminSection(
        id: 'bookings',
        label: l10n.get('viewBookings'),
        icon: Icons.event_note_outlined,
        usesBarberContext: true,
      ),
      if (_isSuperAdmin)
        _AdminSection(
          id: 'barbers',
          label: l10n.get('manageBarbers'),
          icon: Icons.content_cut_outlined,
          usesBarberContext: false,
        ),
    ];
  }
}
