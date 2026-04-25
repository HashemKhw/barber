import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:barber_shop_booking_mvp/src/core/app_theme.dart';
import 'package:barber_shop_booking_mvp/src/core/localization/app_localizations.dart';
import 'package:barber_shop_booking_mvp/src/data/models.dart';
import 'package:barber_shop_booking_mvp/src/features/profile/profile_screen.dart';
import 'package:barber_shop_booking_mvp/src/state/providers.dart';
import 'package:barber_shop_booking_mvp/src/ui/common.dart';

class UserShell extends ConsumerStatefulWidget {
  const UserShell({super.key, required this.user});

  final AppUser user;

  @override
  ConsumerState<UserShell> createState() => _UserShellState();
}

class _UserShellState extends ConsumerState<UserShell> {
  int _currentIndex = 0;
  bool _bookingLoading = false;

  @override
  Widget build(BuildContext context) {
    final pages = [
      _BookingHomeTab(
        user: widget.user,
        bookingLoading: _bookingLoading,
        onBook: _bookSelectedSlot,
      ),
      _MyBookingsTab(user: widget.user),
    ];

    return Directionality(
      textDirection: context.l10n.textDirection,
      child: Scaffold(
        body: pages[_currentIndex],
        bottomNavigationBar: NavigationBar(
          selectedIndex: _currentIndex,
          backgroundColor: AppTheme.surface,
          indicatorColor: AppTheme.gold,
          onDestinationSelected: (index) => setState(() => _currentIndex = index),
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home),
              label: context.l10n.get('home'),
              tooltip: 'nav-home',
            ),
            NavigationDestination(
              icon: const Icon(Icons.event_note_outlined),
              selectedIcon: const Icon(Icons.event_note),
              label: context.l10n.get('myBookings'),
              tooltip: 'nav-bookings',
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _bookSelectedSlot() async {
    final slot = ref.read(selectedSlotProvider);
    if (slot == null) return;

    setState(() => _bookingLoading = true);
    try {
      await ref.read(repositoryProvider).bookSlot(slot.id);
      ref.invalidate(myBookingsProvider);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => BookingSuccessPage(slot: slot),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.get('slotUnavailable'))),
        );
      }
    } finally {
      if (mounted) setState(() => _bookingLoading = false);
    }
  }
}

class _BookingHomeTab extends ConsumerWidget {
  const _BookingHomeTab({
    required this.user,
    required this.onBook,
    required this.bookingLoading,
  });

  final AppUser user;
  final Future<void> Function() onBook;
  final bool bookingLoading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final barbersAsync = ref.watch(barbersProvider);
    final myBookingsAsync = ref.watch(myBookingsProvider);
    final selectedDate = _normalizeDate(ref.watch(selectedDateProvider));
    final selectedBarber = ref.watch(selectedBarberProvider);
    final hasBookingForSelectedDate = myBookingsAsync.maybeWhen(
      data: (bookings) => bookings.any(
        (booking) =>
            booking.status != BookingStatus.cancelled &&
            booking.slot != null &&
            _normalizeDate(booking.slot!.startAt) == selectedDate,
      ),
      orElse: () => false,
    );

    return PremiumScaffold(
      title: l10n.get('home'),
      subtitle: l10n.get('bookingFor'),
      embedded: true,
      actions: [
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert, color: Colors.white),
          onSelected: (value) async {
            if (value == 'profile') {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => AccountProfileScreen(user: user),
                ),
              );
              ref.invalidate(currentProfileProvider);
              ref.invalidate(myBookingsProvider);
            } else if (value == 'lang') {
              final next = ref.read(localeProvider).languageCode == 'ar'
                  ? const Locale('en')
                  : const Locale('ar');
              ref.read(localeProvider.notifier).state = next;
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
              child: Text('${l10n.get('language')} / ${l10n.get('english')}'),
            ),
            PopupMenuItem(
              value: 'logout',
              child: Text(l10n.get('logout')),
            ),
          ],
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${l10n.get('welcomeBack')} ${user.fullName}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.get('homeHero'),
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: AppTheme.muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(l10n.get('selectBarber'),
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          barbersAsync.when(
            data: (barbers) {
              final hasSelected = selectedBarber != null &&
                  barbers.any((barber) => barber.id == selectedBarber.id);
              if (barbers.isNotEmpty && !hasSelected) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  ref.read(selectedBarberProvider.notifier).state = barbers.first;
                });
              }

              return LayoutBuilder(
                builder: (context, constraints) {
                  final crossAxisCount = constraints.maxWidth < 520 ? 2 : 3;
                  final itemWidth =
                      (constraints.maxWidth - ((crossAxisCount - 1) * 12)) /
                          crossAxisCount;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: barbers.map((barber) {
                      final selected = barber.id == selectedBarber?.id;
                      return InkWell(
                        onTap: () {
                          ref.read(selectedBarberProvider.notifier).state = barber;
                          ref.read(selectedSlotProvider.notifier).state = null;
                        },
                        borderRadius: BorderRadius.circular(22),
                        child: Ink(
                          width: itemWidth,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceAlt,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: selected
                                  ? AppTheme.gold
                                  : Colors.white.withValues(alpha: 0.05),
                              width: selected ? 1.6 : 1,
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ProfileAvatar(
                                label: barber.name,
                                imageUrl: barber.avatarUrl,
                                radius: 28,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                barber.name,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: selected ? AppTheme.gold : Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                barber.phoneNumber?.trim().isNotEmpty == true
                                    ? barber.phoneNumber!
                                    : l10n.get('barber'),
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: selected ? AppTheme.gold.withValues(alpha: 0.85) : AppTheme.muted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              );
            },
            error: (error, __) => Text('Failed to load barbers: $error'),
            loading: () => const LinearProgressIndicator(),
          ),
          const SizedBox(height: 24),
          Text(l10n.get('selectDate'),
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          SizedBox(
            height: 94,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemBuilder: (_, index) {
                final date = _normalizeDate(DateTime.now().add(Duration(days: index)));
                final selected = date == selectedDate;
                return InkWell(
                  onTap: () {
                    ref.read(selectedDateProvider.notifier).state = date;
                    ref.read(selectedSlotProvider.notifier).state = null;
                  },
                  child: Ink(
                    width: 78,
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceAlt,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: selected
                            ? AppTheme.gold
                            : Colors.white.withValues(alpha: 0.05),
                        width: selected ? 1.6 : 1,
                      ),
                      boxShadow: selected
                          ? const [
                              BoxShadow(
                                color: Color(0x33D4AF37),
                                blurRadius: 18,
                                offset: Offset(0, 6),
                              ),
                            ]
                          : null,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          l10n.formatShortDate(date),
                          style: TextStyle(
                            color: selected ? AppTheme.gold : Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.weekdayName(date.weekday),
                          style: TextStyle(
                            fontSize: 11,
                            color: selected
                                ? AppTheme.gold.withValues(alpha: 0.85)
                                : AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemCount: 7,
            ),
          ),
          const SizedBox(height: 24),
          Text(l10n.get('availableSlots'),
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          if (selectedBarber == null)
            GlassCard(
              child: Text(l10n.get('chooseBarberFirst')),
            )
          else
            _SlotsSection(barber: selectedBarber, date: selectedDate),
          const SizedBox(height: 20),
          if (hasBookingForSelectedDate) ...[
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.get('oneBookingPerDay'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(l10n.get('oneBookingPerDayMessage')),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],
          Consumer(
            builder: (context, ref, _) {
              final slot = ref.watch(selectedSlotProvider);
              if (slot == null || selectedBarber == null) return const SizedBox();

              return GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${l10n.get('bookingFor')} ${selectedBarber.name}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${l10n.formatDate(slot.startAt)} - ${l10n.formatTime(slot.startAt)}',
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton(
                      onPressed: bookingLoading || hasBookingForSelectedDate
                          ? null
                          : onBook,
                      child: bookingLoading
                          ? const CircularProgressIndicator(color: Colors.black)
                          : Text(l10n.get('confirmBooking')),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SlotsSection extends ConsumerWidget {
  const _SlotsSection({
    required this.barber,
    required this.date,
  });

  final BarberProfile barber;
  final DateTime date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slotsAsync = ref.watch(
      slotsProvider((barberId: barber.id, date: date)),
    );
    final selectedSlot = ref.watch(selectedSlotProvider);
    final l10n = context.l10n;

    return slotsAsync.when(
      data: (slots) {
        if (slots.isEmpty) {
          return GlassCard(child: Text(l10n.get('noSlots')));
        }
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: slots.map((slot) {
            final enabled = slot.isEnabled && slot.isAvailable;
            return SizedBox(
              width: 110,
              child: SlotChip(
                label: l10n.formatTime(slot.startAt),
                selected: selectedSlot?.id == slot.id,
                enabled: enabled,
                onTap: () =>
                    ref.read(selectedSlotProvider.notifier).state = slot,
              ),
            );
          }).toList(),
        );
      },
      error: (_, __) => GlassCard(child: Text(l10n.get('errorOccurred'))),
      loading: () => const Center(child: CircularProgressIndicator()),
    );
  }
}

class _MyBookingsTab extends ConsumerWidget {
  const _MyBookingsTab({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookingsAsync = ref.watch(myBookingsProvider);
    final l10n = context.l10n;

    return PremiumScaffold(
      title: l10n.get('myBookings'),
      subtitle: user.fullName,
      embedded: true,
      actions: [
        IconButton(
          onPressed: () => ref.invalidate(myBookingsProvider),
          icon: const Icon(Icons.refresh, color: Colors.white),
        ),
      ],
      child: bookingsAsync.when(
        data: (bookings) {
          if (bookings.isEmpty) {
            return GlassCard(child: Text(l10n.get('noBookings')));
          }

          return Column(
            children: bookings.map((booking) {
              final slot = booking.slot;
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          ProfileAvatar(
                            label: booking.barber?.name ?? l10n.get('barber'),
                            imageUrl: booking.barber?.avatarUrl,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  booking.barber?.name ?? l10n.get('barber'),
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                if ((booking.barber?.phoneNumber ?? '').trim().isNotEmpty)
                                  Text(
                                    booking.barber!.phoneNumber!,
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: _statusColor(booking.status)
                                  .withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              _statusLabel(context, booking.status),
                              style: TextStyle(
                                color: _statusColor(booking.status),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (slot != null) ...[
                        const SizedBox(height: 12),
                        Text(l10n.formatDate(slot.startAt)),
                        const SizedBox(height: 4),
                        Text(l10n.formatTime(slot.startAt)),
                      ],
                      if (booking.status != BookingStatus.cancelled) ...[
                        const SizedBox(height: 14),
                        OutlinedButton(
                          onPressed: () async {
                            await ref
                                .read(repositoryProvider)
                                .cancelBooking(booking.id);
                          },
                          child: Text(l10n.get('cancelBooking')),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }).toList(),
          );
        },
        error: (_, __) => GlassCard(child: Text(l10n.get('errorOccurred'))),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class BookingSuccessPage extends StatelessWidget {
  const BookingSuccessPage({super.key, required this.slot});

  final TimeSlot slot;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Directionality(
      textDirection: l10n.textDirection,
      child: PremiumScaffold(
        title: l10n.get('bookingConfirmed'),
        subtitle: l10n.get('bookingSuccessMessage'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(height: 24),
            const CircleAvatar(
              radius: 42,
              backgroundColor: AppTheme.gold,
              child: Icon(Icons.check, size: 40, color: Colors.black),
            ),
            const SizedBox(height: 24),
            GlassCard(
              child: Column(
                children: [
                  Text(l10n.formatDate(slot.startAt)),
                  const SizedBox(height: 8),
                  Text(
                    l10n.formatTime(slot.startAt),
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.get('close')),
            ),
          ],
        ),
      ),
    );
  }
}

DateTime _normalizeDate(DateTime value) =>
    DateTime(value.year, value.month, value.day);

Color _statusColor(BookingStatus status) {
  switch (status) {
    case BookingStatus.pending:
      return AppTheme.info;
    case BookingStatus.cancelled:
      return AppTheme.danger;
    case BookingStatus.confirmed:
      return AppTheme.success;
  }
}

String _statusLabel(BuildContext context, BookingStatus status) {
  switch (status) {
    case BookingStatus.pending:
      return context.l10n.get('pending');
    case BookingStatus.cancelled:
      return context.l10n.get('cancelled');
    case BookingStatus.confirmed:
      return context.l10n.get('confirmed');
  }
}
