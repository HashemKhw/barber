import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase/supabase.dart';

import 'package:barber_shop_booking_mvp/src/data/models.dart';
import 'package:barber_shop_booking_mvp/src/data/repositories.dart';

void main() {
  late AppRepository repository;

  setUpAll(() async {
    await dotenv.load(fileName: '.env');
    repository = AppRepository(
      SupabaseClient(
        dotenv.get('SUPABASE_URL'),
        dotenv.get('SUPABASE_ANON_KEY'),
      ),
    );
  });

  tearDown(() async {
    await repository.signOut();
  });

  test('repository smoke flow', () async {
    final seed = DateTime.now().millisecondsSinceEpoch;
    final activeBarberName = 'Smoke Barber $seed';
    final removableBarberName = 'Remove Barber $seed';
    final activeBarberEmail = 'smoke+$seed@barber.test';
    final removableBarberEmail = 'remove+$seed@barber.test';

    await repository.signIn(
      email: 'a@admin.com',
      password: 'admin1234',
    );

    await repository.createBarber(
      email: activeBarberEmail,
      name: activeBarberName,
      password: 'barber1234',
      phoneNumber: '0790000001',
    );
    await repository.createBarber(
      email: removableBarberEmail,
      name: removableBarberName,
      password: 'barber1234',
      phoneNumber: '0790000002',
    );

    final allBarbersAfterCreate = await repository.fetchAllBarbers();
    final activeBarber = allBarbersAfterCreate.firstWhere(
      (barber) => barber.name == activeBarberName,
    );
    final removableBarber = allBarbersAfterCreate.firstWhere(
      (barber) => barber.name == removableBarberName,
    );

    expect(activeBarber.isActive, isTrue);
    expect(removableBarber.isActive, isTrue);

    final targetDate = DateTime.now().add(const Duration(days: 20));
    final normalizedDate = DateTime(
      targetDate.year,
      targetDate.month,
      targetDate.day,
    );

    await repository.saveWorkingHours([
      WorkingHour(
        barberId: activeBarber.id,
        dayOfWeek: normalizedDate.weekday % 7,
        startTime: '09:00:00',
        endTime: '12:00:00',
        slotDurationMinutes: 30,
        isActive: true,
      ),
    ]);

    await repository.generateSlots(
      barberId: activeBarber.id,
      startDate: normalizedDate,
      endDate: normalizedDate,
    );

    final slots = await repository.fetchSlots(
      barberId: activeBarber.id,
      date: normalizedDate,
    );
    expect(slots, isNotEmpty);

    await repository.signOut();
    await repository.signIn(
      email: 'emad@test.com',
      password: 'emad1234',
    );

    final myExistingBookings = await repository.fetchMyBookings();
    final sameDayBookings = myExistingBookings.where((booking) {
      final slot = booking.slot;
      if (slot == null) return false;
      final slotDate = DateTime(
        slot.startAt.year,
        slot.startAt.month,
        slot.startAt.day,
      );
      return booking.status != BookingStatus.cancelled &&
          slotDate == normalizedDate;
    });

    for (final booking in sameDayBookings) {
      await repository.cancelBooking(booking.id);
    }

    await repository.bookSlot(slots.first.id);

    final myBookings = await repository.fetchMyBookings();
    final targetBooking = myBookings.firstWhere(
      (booking) => booking.slotId == slots.first.id,
    );

    expect(targetBooking.barber?.name, activeBarberName);

    await repository.signOut();
    await repository.signIn(
      email: 'a@admin.com',
      password: 'admin1234',
    );

    final adminBookings = await repository.fetchAdminBookings(
      barberId: activeBarber.id,
    );
    final adminTargetBooking = adminBookings.firstWhere(
      (booking) => booking.slotId == slots.first.id,
    );

    expect(adminTargetBooking.customer?.fullName, 'emad');
    expect(adminTargetBooking.customer?.email, 'emad@test.com');

    await repository.deleteBarber(activeBarber.id);
    await repository.deleteBarber(removableBarber.id);

    final allBarbersAfterDelete = await repository.fetchAllBarbers();
    expect(
      allBarbersAfterDelete.any((barber) => barber.id == activeBarber.id),
      isFalse,
    );
    expect(
      allBarbersAfterDelete.any((barber) => barber.id == removableBarber.id),
      isFalse,
    );
  });
}
