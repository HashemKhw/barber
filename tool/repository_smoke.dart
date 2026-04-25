import 'dart:convert';
import 'dart:io';

import 'package:supabase/supabase.dart';

Future<void> main() async {
  final env = _readEnv(File('.env'));
  final url = env['SUPABASE_URL'];
  final anonKey = env['SUPABASE_ANON_KEY'];

  if (url == null || anonKey == null) {
    stderr.writeln('Missing SUPABASE_URL or SUPABASE_ANON_KEY in .env');
    exitCode = 1;
    return;
  }

  final client = SupabaseClient(url, anonKey);
  final seed = DateTime.now().millisecondsSinceEpoch;
  final activeBarberName = 'Smoke Barber $seed';
  final removableBarberName = 'Remove Barber $seed';
  final activeBarberEmail = 'smoke+$seed@barber.test';
  final removableBarberEmail = 'remove+$seed@barber.test';

  try {
    stdout.writeln('Admin login...');
    await client.auth.signInWithPassword(
      email: 'a@admin.com',
      password: 'admin1234',
    );

    stdout.writeln('Creating smoke barbers...');
    await _invokeManageBarbers(
      client,
      url,
      anonKey,
      {
        'action': 'create_barber',
        'email': activeBarberEmail,
        'full_name': activeBarberName,
        'password': 'barber1234',
        'phone_number': '0790000001',
      },
    );
    await _invokeManageBarbers(
      client,
      url,
      anonKey,
      {
        'action': 'create_barber',
        'email': removableBarberEmail,
        'full_name': removableBarberName,
        'password': 'barber1234',
        'phone_number': '0790000002',
      },
    );

    final allBarbersAfterCreate = await client
        .from('barbers')
        .select()
        .order('name');
    final activeBarber = allBarbersAfterCreate.firstWhere(
      (barber) => barber['name'] == activeBarberName,
    );
    final removableBarber = allBarbersAfterCreate.firstWhere(
      (barber) => barber['name'] == removableBarberName,
    );

    final targetDate = DateTime.now().add(const Duration(days: 20));
    final normalizedDate = DateTime(
      targetDate.year,
      targetDate.month,
      targetDate.day,
    );
    final isoDate = _isoDate(normalizedDate);

    stdout.writeln('Saving working hours and generating slots...');
    await client.from('working_hours').upsert([
      {
        'barber_id': activeBarber['id'],
        'day_of_week': normalizedDate.weekday % 7,
        'start_time': '09:00:00',
        'end_time': '12:00:00',
        'slot_duration_minutes': 30,
        'is_active': true,
      }
    ], onConflict: 'barber_id,day_of_week');

    await client.rpc(
      'generate_time_slots',
      params: {
        'p_barber_id': activeBarber['id'],
        'p_start_date': isoDate,
        'p_end_date': isoDate,
      },
    );

    final slots = await client
        .from('time_slots')
        .select()
        .eq('barber_id', activeBarber['id'])
        .eq('slot_date', isoDate)
        .eq('is_enabled', true)
        .eq('is_available', true)
        .order('start_at');

    if (slots.isEmpty) {
      throw StateError('No slots generated for smoke barber.');
    }

    stdout.writeln('User login and booking...');
    await client.auth.signOut();
    await client.auth.signInWithPassword(
      email: 'emad@test.com',
      password: 'emad1234',
    );

    final userId = client.auth.currentUser!.id;
    final existingBookings = await client
        .from('bookings')
        .select()
        .eq('user_id', userId)
        .eq('booking_date', isoDate)
        .inFilter('status', ['PENDING', 'CONFIRMED']);

    for (final booking in existingBookings) {
      await client.rpc(
        'cancel_booking',
        params: {'p_booking_id': booking['id']},
      );
    }

    await client.rpc(
      'book_slot',
      params: {'p_slot_id': slots.first['id']},
    );

    final myBookings = await client
        .from('bookings')
        .select()
        .eq('user_id', userId)
        .eq('slot_id', slots.first['id']);

    if (myBookings.isEmpty) {
      throw StateError('User booking was not created.');
    }

    stdout.writeln('Admin booking hydration check...');
    await client.auth.signOut();
    await client.auth.signInWithPassword(
      email: 'a@admin.com',
      password: 'admin1234',
    );

    final adminBookings = await client.rpc(
      'fetch_booking_feed',
      params: {'p_barber_id': activeBarber['id']},
    ) as List;

    if (adminBookings.isEmpty) {
      throw StateError('Admin booking lookup failed.');
    }

    final adminTargetBooking = adminBookings.cast<Map<String, dynamic>>().firstWhere(
          (booking) => booking['slot_id'] == slots.first['id'],
        );
    final customer = adminTargetBooking['customer'] as Map<String, dynamic>?;
    if (customer == null || customer['full_name'] != 'emad') {
      throw StateError('Customer full name was not hydrated correctly.');
    }
    if ((customer['email'] ?? '') != 'emad@test.com') {
      throw StateError('Customer email was not hydrated correctly.');
    }

    stdout.writeln('Delete active barber check...');
    await _invokeManageBarbers(
      client,
      url,
      anonKey,
      {
        'action': 'delete_barber',
        'barber_id': activeBarber['id'],
      },
    );

    stdout.writeln('Delete barber check...');
    await _invokeManageBarbers(
      client,
      url,
      anonKey,
      {
        'action': 'delete_barber',
        'barber_id': removableBarber['id'],
      },
    );

    final allBarbersAfterDelete = await client
        .from('barbers')
        .select()
        .inFilter('id', [activeBarber['id'], removableBarber['id']]);

    if (allBarbersAfterDelete.isNotEmpty) {
      throw StateError('Barber deletion failed.');
    }

    stdout.writeln('SMOKE TEST PASSED');
    stdout.writeln('Created active barber: $activeBarberName');
    stdout.writeln('Created and deleted barber: $removableBarberName');
    stdout.writeln('Booked slot id: ${slots.first['id']}');
  } catch (error, stackTrace) {
    stderr.writeln('SMOKE TEST FAILED');
    stderr.writeln(error);
    stderr.writeln(stackTrace);
    exitCode = 1;
  } finally {
    await client.auth.signOut();
  }
}

Map<String, String> _readEnv(File file) {
  final values = <String, String>{};
  for (final line in file.readAsLinesSync()) {
    final trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#') || !trimmed.contains('=')) {
      continue;
    }
    final separator = trimmed.indexOf('=');
    final key = trimmed.substring(0, separator).trim();
    final value = trimmed.substring(separator + 1).trim();
    values[key] = value;
  }
  return values;
}

String _isoDate(DateTime value) => value.toIso8601String().split('T').first;

Future<void> _invokeManageBarbers(
  SupabaseClient client,
  String baseUrl,
  String anonKey,
  Map<String, dynamic> body,
) async {
  final session = client.auth.currentSession;
  if (session == null) {
    throw StateError('Missing session for manage-barbers invocation.');
  }

  final url = '$baseUrl/functions/v1/manage-barbers';
  final request = await HttpClient().postUrl(Uri.parse(url));
  request.headers.set(HttpHeaders.authorizationHeader, 'Bearer ${session.accessToken}');
  request.headers.set('apikey', anonKey);
  request.headers.contentType = ContentType.json;
  request.write(jsonEncode(body));

  final response = await request.close();
  final payload = await response.transform(SystemEncoding().decoder).join();
  if (response.statusCode >= 400) {
    throw StateError('manage-barbers failed (${response.statusCode}): $payload');
  }
}
