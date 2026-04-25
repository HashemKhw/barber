import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:barber_shop_booking_mvp/src/data/models.dart';
import 'package:barber_shop_booking_mvp/src/data/repositories.dart';

final supabaseProvider = Provider<SupabaseClient>(
  (_) => Supabase.instance.client,
);

final repositoryProvider = Provider<AppRepository>(
  (ref) => AppRepository(ref.read(supabaseProvider)),
);

final localeProvider = StateProvider<Locale>((_) => const Locale('ar'));
final selectedDateProvider = StateProvider<DateTime>((_) => DateTime.now());
final selectedBarberProvider = StateProvider<BarberProfile?>((_) => null);
final selectedSlotProvider = StateProvider<TimeSlot?>((_) => null);

final authStateProvider = StreamProvider<AuthState>(
  (ref) => ref.read(repositoryProvider).authChanges(),
);

final currentProfileProvider = FutureProvider<AppUser?>((ref) async {
  ref.watch(authStateProvider);
  return ref.read(repositoryProvider).getCurrentProfile();
});

final currentBarberProfileProvider = FutureProvider<BarberProfile?>((ref) async {
  ref.watch(authStateProvider);
  return ref.read(repositoryProvider).fetchCurrentBarberProfile();
});

final barbersProvider = FutureProvider<List<BarberProfile>>(
  (ref) => ref.read(repositoryProvider).fetchBarbers(),
);

final allBarbersProvider = FutureProvider<List<BarberProfile>>(
  (ref) => ref.read(repositoryProvider).fetchAllBarbers(),
);

final slotsProvider = StreamProvider.family
    .autoDispose<List<TimeSlot>, ({String barberId, DateTime date})>(
  (ref, query) => ref.read(repositoryProvider).watchSlots(
        barberId: query.barberId,
        date: query.date,
      ),
);

final myBookingsProvider = StreamProvider.autoDispose<List<BookingRecord>>(
  (ref) => ref.read(repositoryProvider).watchMyBookings(),
);

final adminBookingsProvider = StreamProvider.family
    .autoDispose<List<BookingRecord>, String?>(
  (ref, barberId) => ref.read(repositoryProvider).watchAdminBookings(
        barberId: barberId,
      ),
);

final workingHoursProvider =
    FutureProvider.family.autoDispose<List<WorkingHour>, String>(
  (ref, barberId) => ref.read(repositoryProvider).fetchWorkingHours(barberId),
);
