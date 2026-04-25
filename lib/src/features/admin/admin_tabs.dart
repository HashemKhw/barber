part of 'admin_shell.dart';

class _DashboardTab extends ConsumerWidget {
  const _DashboardTab({
    required this.viewer,
    required this.managedBarber,
  });

  final AppUser viewer;
  final BarberProfile? managedBarber;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookingsAsync = ref.watch(
      adminBookingsProvider(
        viewer.role == AppRole.superAdmin ? managedBarber?.id : managedBarber?.id,
      ),
    );
    final today = DateTime.now();
    final targetBarberId =
        viewer.role == AppRole.superAdmin ? managedBarber?.id : managedBarber?.id;
    final slotsAsync = targetBarberId == null
        ? const AsyncData<List<TimeSlot>>(<TimeSlot>[])
        : ref.watch(
            slotsProvider((barberId: targetBarberId, date: _dateOnly(today))),
          );

    return PremiumScaffold(
      title: context.l10n.get('adminDashboard'),
      subtitle: managedBarber?.name ?? viewer.fullName,
      embedded: true,
      child: Column(
        children: [
          bookingsAsync.when(
            data: (bookings) {
              final confirmed = bookings
                  .where((booking) => booking.status == BookingStatus.confirmed)
                  .length;
              return slotsAsync.when(
                data: (slots) => GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  children: [
                    MetricTile(
                      label: context.l10n.get('todayBookings'),
                      value: '${bookings.length}',
                    ),
                    MetricTile(
                      label: context.l10n.get('confirmed'),
                      value: '$confirmed',
                    ),
                    MetricTile(
                      label: context.l10n.get('availableToday'),
                      value:
                          '${slots.where((slot) => slot.isAvailable && slot.isEnabled).length}',
                    ),
                    MetricTile(
                      label: context.l10n.get('barberBookings'),
                      value: managedBarber?.name ?? viewer.fullName,
                    ),
                  ],
                ),
                error: (_, __) => const SizedBox.shrink(),
                loading: () => const Center(child: CircularProgressIndicator()),
              );
            },
            error: (error, __) => GlassCard(
              child: Text('${context.l10n.get('errorOccurred')}\n$error'),
            ),
            loading: () => const CircularProgressIndicator(),
          ),
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              context.l10n.get('viewBookings'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 12),
          bookingsAsync.when(
            data: (bookings) => Column(
              children: bookings.take(5).map((booking) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: GlassCard(
                    child: Row(
                      children: [
                        ProfileAvatar(
                          label: booking.customer?.fullName ??
                              booking.customer?.email ??
                              context.l10n.get('client'),
                          imageUrl: booking.customer?.avatarUrl,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                booking.customer?.fullName ??
                                    context.l10n.get('client'),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                booking.customer?.phoneNumber ??
                                    booking.customer?.email ??
                                    context.l10n.get('noPhoneNumber'),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              const SizedBox(height: 6),
                              if (booking.slot != null)
                                Text(context.l10n.formatTime(booking.slot!.startAt)),
                            ],
                          ),
                        ),
                        Text(
                          _statusText(context, booking.status),
                          style: TextStyle(
                            color: _statusColor(booking.status),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            error: (_, __) => const SizedBox.shrink(),
            loading: () => const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _WorkingHoursTab extends ConsumerStatefulWidget {
  const _WorkingHoursTab({super.key, required this.barber});

  final BarberProfile barber;

  @override
  ConsumerState<_WorkingHoursTab> createState() => _WorkingHoursTabState();
}

class _WorkingHoursTabState extends ConsumerState<_WorkingHoursTab> {
  final Map<int, _HourEditorData> _hours = {};
  bool _initialized = false;
  bool _saving = false;

  @override
  void dispose() {
    for (final hour in _hours.values) {
      hour.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hoursAsync = ref.watch(workingHoursProvider(widget.barber.id));
    final l10n = context.l10n;

    return PremiumScaffold(
      title: l10n.get('workingHours'),
      subtitle: widget.barber.name,
      embedded: true,
      child: hoursAsync.when(
        data: (hours) {
          if (!_initialized) {
            for (var day = 0; day < 7; day++) {
              final existing = hours.where((hour) => hour.dayOfWeek == day).firstOrNull;
              _hours[day]?.dispose();
              _hours[day] = _HourEditorData(
                id: existing?.id,
                start: existing?.startTime ?? '09:00:00',
                end: existing?.endTime ?? '17:00:00',
                duration: '${existing?.slotDurationMinutes ?? 30}',
                active: existing?.isActive ?? true,
              );
            }
            _initialized = true;
          }

          return Column(
            children: [
              ...List.generate(7, (day) {
                final data = _hours[day]!;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: GlassCard(
                    child: Column(
                      children: [
                        SwitchListTile(
                          value: data.active,
                          title: Text(_weekdayLabel(context, day)),
                          activeThumbColor: AppTheme.gold,
                          onChanged: (value) => setState(() => data.active = value),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: data.startController,
                                decoration: InputDecoration(
                                  labelText: l10n.get('dateRangeStart'),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: data.endController,
                                decoration: InputDecoration(
                                  labelText: l10n.get('dateRangeEnd'),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: data.durationController,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: l10n.get('slotDuration'),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: _saving
                    ? null
                    : () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final successMessage = l10n.get('workingHoursSaved');
                        setState(() => _saving = true);
                        try {
                          final payload = _hours.entries
                              .map(
                                (entry) => WorkingHour(
                                  id: entry.value.id,
                                  barberId: widget.barber.id,
                                  dayOfWeek: entry.key,
                                  startTime:
                                      entry.value.startController.text.trim(),
                                  endTime: entry.value.endController.text.trim(),
                                  slotDurationMinutes: int.tryParse(
                                        entry.value.durationController.text.trim(),
                                      ) ??
                                      30,
                                  isActive: entry.value.active,
                                ),
                              )
                              .toList();
                          await ref.read(repositoryProvider).saveWorkingHours(payload);
                          ref.invalidate(workingHoursProvider(widget.barber.id));
                          if (mounted) {
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(successMessage),
                              ),
                            );
                          }
                        } finally {
                          if (mounted) setState(() => _saving = false);
                        }
                      },
                child: _saving
                    ? const CircularProgressIndicator(color: Colors.black)
                    : Text(l10n.get('save')),
              ),
            ],
          );
        },
        error: (error, __) => Text('${l10n.get('errorOccurred')}\n$error'),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class _ManageSlotsTab extends ConsumerStatefulWidget {
  const _ManageSlotsTab({super.key, required this.barber});

  final BarberProfile barber;

  @override
  ConsumerState<_ManageSlotsTab> createState() => _ManageSlotsTabState();
}

class _ManageSlotsTabState extends ConsumerState<_ManageSlotsTab> {
  DateTime _selectedDate = _dateOnly(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final slotsAsync = ref.watch(
      slotsProvider((barberId: widget.barber.id, date: _selectedDate)),
    );
    final l10n = context.l10n;

    return PremiumScaffold(
      title: l10n.get('manageSlots'),
      subtitle: widget.barber.name,
      embedded: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GlassCard(
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.get('selectDate')),
                  subtitle: Text(l10n.formatDate(_selectedDate)),
                  trailing: IconButton(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _selectedDate,
                        firstDate: DateTime.now().subtract(const Duration(days: 1)),
                        lastDate: DateTime.now().add(const Duration(days: 120)),
                      );
                      if (picked != null) {
                        setState(() => _selectedDate = _dateOnly(picked));
                      }
                    },
                    icon: const Icon(Icons.calendar_today),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          slotsAsync.when(
            data: (slots) {
              if (slots.isEmpty) {
                return GlassCard(child: Text(l10n.get('noSlots')));
              }

              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: slots.map((slot) {
                  final statusLabel = !slot.isEnabled
                      ? l10n.get('closed')
                      : slot.isAvailable
                          ? l10n.get('enabled')
                          : l10n.get('disabled');
                  final statusColor = !slot.isEnabled
                      ? AppTheme.muted
                      : slot.isAvailable
                          ? AppTheme.success
                          : AppTheme.danger;
                  return SizedBox(
                    width: 150,
                    child: GlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.formatTime(slot.startAt),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            statusLabel,
                            style: TextStyle(
                              color: statusColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (slot.isAvailable) ...[
                            const SizedBox(height: 10),
                            OutlinedButton(
                              onPressed: () => ref.read(repositoryProvider).toggleSlot(
                                    slotId: slot.id,
                                    enabled: !slot.isEnabled,
                                  ),
                              child: Text(
                                slot.isEnabled
                                    ? l10n.get('closed')
                                    : l10n.get('enabled'),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
            error: (error, __) => Text('${l10n.get('errorOccurred')}\n$error'),
            loading: () => const Center(child: CircularProgressIndicator()),
          ),
        ],
      ),
    );
  }
}

class _BookingsTab extends ConsumerWidget {
  const _BookingsTab({
    required this.viewer,
    required this.managedBarber,
  });

  final AppUser viewer;
  final BarberProfile? managedBarber;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final barberId =
        viewer.role == AppRole.superAdmin ? managedBarber?.id : managedBarber?.id;
    final bookingsAsync = ref.watch(adminBookingsProvider(barberId));
    final l10n = context.l10n;

    return PremiumScaffold(
      title: l10n.get('allBookings'),
      subtitle: managedBarber?.name ?? viewer.fullName,
      embedded: true,
      child: bookingsAsync.when(
        data: (bookings) {
          if (bookings.isEmpty) {
            return GlassCard(child: Text(l10n.get('noBookings')));
          }
          return Column(
            children: bookings.map((booking) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: GlassCard(
                  child: Row(
                    children: [
                      ProfileAvatar(
                        label: booking.customer?.fullName ??
                            l10n.get('client'),
                        imageUrl: booking.customer?.avatarUrl,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              booking.customer?.fullName ??
                                  l10n.get('client'),
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              booking.customer?.phoneNumber ??
                                  booking.customer?.email ??
                                  l10n.get('noPhoneNumber'),
                            ),
                            const SizedBox(height: 8),
                            Text(booking.barber?.name ?? ''),
                            if (booking.slot != null)
                              Text(
                                '${l10n.formatDate(booking.slot!.startAt)} - ${l10n.formatTime(booking.slot!.startAt)}',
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
                          _statusText(context, booking.status),
                          style: TextStyle(
                            color: _statusColor(booking.status),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          );
        },
        error: (error, __) => GlassCard(
          child: Text('${l10n.get('errorOccurred')}\n$error'),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}
