import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:barber_shop_booking_mvp/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('admin and user smoke flow', (tester) async {
    tester.view.physicalSize = const Size(1440, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await app.main();
    await tester.pumpAndSettle();

    await Supabase.instance.client.auth.signOut();
    await tester.pumpAndSettle();

    final smokeBarberName =
        'Smoke Barber ${DateTime.now().millisecondsSinceEpoch}';
    final smokeBarberEmail = 'ui+${DateTime.now().millisecondsSinceEpoch}@barber.test';

    await _login(
      tester,
      email: 'a@admin.com',
      password: 'admin1234',
    );
    await _waitFor(tester, find.byKey(const Key('dashboardTab')));

    await tester.tap(find.byKey(const Key('barbersTab')));
    await tester.pumpAndSettle();
    await _waitFor(tester, find.byKey(const Key('manageBarberNameField')));

    await tester.enterText(
      find.byKey(const Key('manageBarberNameField')),
      smokeBarberName,
    );
    await tester.enterText(
      find.byKey(const Key('manageBarberPhoneField')),
      '0790000001',
    );
    await tester.enterText(
      find.byKey(const Key('manageBarberEmailField')),
      smokeBarberEmail,
    );
    await tester.enterText(
      find.byKey(const Key('manageBarberPasswordField')),
      'barber1234',
    );
    await tester.tap(find.byKey(const Key('createBarberButton')));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    await _waitFor(tester, find.text(smokeBarberName));
    expect(find.byKey(const Key('removeBarberButton')), findsWidgets);

    final barberRow = await Supabase.instance.client
        .from('barbers')
        .select()
        .eq('name', smokeBarberName)
        .single();
    final barberId = barberRow['id'] as String;

    final targetDate = DateTime.now().add(const Duration(days: 10));
    final isoDate = _isoDate(targetDate);
    final dayOfWeek = targetDate.weekday % 7;

    await Supabase.instance.client.from('working_hours').upsert([
      {
        'barber_id': barberId,
        'day_of_week': dayOfWeek,
        'start_time': '09:00:00',
        'end_time': '12:00:00',
        'slot_duration_minutes': 30,
        'is_active': true,
      }
    ], onConflict: 'barber_id,day_of_week');
    await Supabase.instance.client.rpc(
      'generate_time_slots',
      params: {
        'p_barber_id': barberId,
        'p_start_date': isoDate,
        'p_end_date': isoDate,
      },
    );

    await Supabase.instance.client.auth.signOut();
    await tester.pumpAndSettle();

    await _login(
      tester,
      email: 'emad@test.com',
      password: 'emad1234',
    );
    await _waitFor(tester, find.byType(NavigationBar));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    expect(find.text(smokeBarberName), findsWidgets);

    final userId = Supabase.instance.client.auth.currentUser!.id;
    final existingBookings = await Supabase.instance.client
        .from('bookings')
        .select()
        .eq('user_id', userId)
        .eq('booking_date', isoDate)
        .inFilter('status', ['PENDING', 'CONFIRMED']);

    for (final booking in existingBookings) {
      await Supabase.instance.client.rpc(
        'cancel_booking',
        params: {'p_booking_id': booking['id']},
      );
    }

    final slotRows = await Supabase.instance.client
        .from('time_slots')
        .select()
        .eq('barber_id', barberId)
        .eq('slot_date', isoDate)
        .eq('is_enabled', true)
        .eq('is_available', true)
        .order('start_at');
    expect(slotRows, isNotEmpty);

    await Supabase.instance.client.rpc(
      'book_slot',
      params: {'p_slot_id': slotRows.first['id']},
    );
    await tester.pumpAndSettle(const Duration(seconds: 2));

    await tester.tap(find.text('حجوزاتي'));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    await _waitFor(tester, find.text(smokeBarberName));
    expect(find.text(smokeBarberName), findsWidgets);

    await Supabase.instance.client.auth.signOut();
    await tester.pumpAndSettle();

    await _login(
      tester,
      email: 'a@admin.com',
      password: 'admin1234',
    );
    await _waitFor(tester, find.byKey(const Key('dashboardTab')));

    await tester.tap(find.byKey(const Key('bookingsTab')));
    await tester.pumpAndSettle();

    final dropdownFinder = find.byKey(const Key('managedBarberDropdown'));
    await tester.tap(dropdownFinder);
    await tester.pumpAndSettle();
    await tester.tap(find.text(smokeBarberName).last);
    await tester.pumpAndSettle(const Duration(seconds: 2));

    await _waitFor(tester, find.text('emad'));
    expect(find.text('emad'), findsWidgets);
    expect(find.text('emad@test.com'), findsWidgets);
  });
}

Future<void> _login(
  WidgetTester tester, {
  required String email,
  required String password,
}) async {
  await _waitFor(tester, find.byKey(const Key('loginEmailField')));
  await tester.enterText(find.byKey(const Key('loginEmailField')), email);
  await tester.enterText(find.byKey(const Key('loginPasswordField')), password);
  await tester.tap(find.byKey(const Key('loginButton')));
  await tester.pumpAndSettle(const Duration(seconds: 2));
}

Future<void> _waitFor(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 250));
    if (finder.evaluate().isNotEmpty) {
      return;
    }
  }
  throw TestFailure('Timed out waiting for $finder');
}

String _isoDate(DateTime value) {
  final normalized = DateTime(value.year, value.month, value.day);
  return normalized.toIso8601String().split('T').first;
}
