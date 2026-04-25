import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:barber_shop_booking_mvp/src/data/models.dart';

class AppRepository {
  AppRepository(this._client);

  final SupabaseClient _client;

  User? get authUser => _client.auth.currentUser;

  Stream<AuthState> authChanges() => _client.auth.onAuthStateChange;

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    await _client.auth.signInWithPassword(email: email, password: password);
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String fullName,
    required String phoneNumber,
  }) async {
    await _client.auth.signUp(
      email: email,
      password: password,
      data: {
        'full_name': fullName,
        'phone_number': phoneNumber,
      },
    );
  }

  Future<void> signOut() => _client.auth.signOut();

  Future<AppUser?> getCurrentProfile() async {
    final userId = authUser?.id;
    if (userId == null) return null;

    final data = await _client
        .from('users')
        .select()
        .eq('id', userId)
        .maybeSingle();

    if (data == null) return null;
    return AppUser.fromMap(data);
  }

  Future<List<BarberProfile>> fetchBarbers() async {
    try {
      final data = await _client
          .from('barbers')
          .select()
          .eq('is_active', true)
          .order('name');

      return data.map<BarberProfile>(BarberProfile.fromMap).toList();
    } catch (error) {
      _logError('fetchBarbers', error);
      rethrow;
    }
  }

  Future<List<BarberProfile>> fetchAllBarbers() async {
    final data = await _client.from('barbers').select().order('is_active', ascending: false).order('name');
    return data.map<BarberProfile>(BarberProfile.fromMap).toList();
  }

  Future<BarberProfile?> fetchCurrentBarberProfile() async {
    final userId = authUser?.id;
    if (userId == null) return null;
    final data = await _client
        .from('barbers')
        .select()
        .eq('user_id', userId)
        .maybeSingle();
    return data == null ? null : BarberProfile.fromMap(data);
  }

  Future<List<TimeSlot>> fetchSlots({
    required String barberId,
    required DateTime date,
  }) async {
    final isoDate = date.toIso8601String().split('T').first;
    final data = await _client
        .from('time_slots')
        .select()
        .eq('barber_id', barberId)
        .eq('slot_date', isoDate)
        .eq('is_enabled', true)
        .order('start_at');

    return data.map<TimeSlot>(TimeSlot.fromMap).toList();
  }

  Stream<List<TimeSlot>> watchSlots({
    required String barberId,
    required DateTime date,
  }) {
    return _watchQuery<List<TimeSlot>>(
      channelName: 'slots-$barberId-${date.toIso8601String()}',
      tables: ['time_slots'],
      loader: () => fetchSlots(barberId: barberId, date: date),
    );
  }

  Future<List<BookingRecord>> fetchMyBookings() async {
    final userId = authUser?.id;
    if (userId == null) return [];

    final data = await _client.rpc('fetch_my_booking_feed');
    return (data as List)
        .cast<Map<String, dynamic>>()
        .map((row) => BookingRecord.fromMap(row))
        .toList();
  }

  Stream<List<BookingRecord>> watchMyBookings() {
    final userId = authUser?.id;
    if (userId == null) return const Stream.empty();

    return _watchQuery<List<BookingRecord>>(
      channelName: 'my-bookings-$userId',
      tables: ['bookings', 'time_slots'],
      loader: fetchMyBookings,
    );
  }

  Future<List<BookingRecord>> fetchAdminBookings({
    String? barberId,
  }) async {
    try {
      final data = await _client.rpc(
        'fetch_booking_feed',
        params: barberId == null ? {} : {'p_barber_id': barberId},
      );
      return (data as List)
          .cast<Map<String, dynamic>>()
          .map((row) => BookingRecord.fromMap(row))
          .toList();
    } catch (error) {
      _logError('fetchAdminBookings', error);
      rethrow;
    }
  }

  Stream<List<BookingRecord>> watchAdminBookings({String? barberId}) {
    return _watchQuery<List<BookingRecord>>(
      channelName: 'admin-bookings-${barberId ?? 'all'}',
      tables: ['bookings', 'time_slots', 'users', 'barbers'],
      loader: () => fetchAdminBookings(barberId: barberId),
    );
  }

  Future<List<WorkingHour>> fetchWorkingHours(String barberId) async {
    try {
      final data = await _client
          .from('working_hours')
          .select()
          .eq('barber_id', barberId)
          .order('day_of_week');

      return data.map<WorkingHour>(WorkingHour.fromMap).toList();
    } catch (error) {
      _logError('fetchWorkingHours', error);
      rethrow;
    }
  }

  Future<void> saveWorkingHours(List<WorkingHour> hours) async {
    await _client.from('working_hours').upsert(
          hours.map((hour) => hour.toMap()).toList(),
          onConflict: 'barber_id,day_of_week',
        );
    if (hours.isNotEmpty) {
      final now = DateTime.now();
      await _client.rpc(
        'sync_time_slots',
        params: {
          'p_barber_id': hours.first.barberId,
          'p_start_date': now.toIso8601String().split('T').first,
          'p_end_date': now.add(const Duration(days: 90)).toIso8601String().split('T').first,
        },
      );
    }
  }

  Future<void> generateSlots({
    required String barberId,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    await _client.rpc(
      'generate_time_slots',
      params: {
        'p_barber_id': barberId,
        'p_start_date': startDate.toIso8601String().split('T').first,
        'p_end_date': endDate.toIso8601String().split('T').first,
      },
    );
  }

  Future<void> toggleSlot({
    required String slotId,
    required bool enabled,
  }) async {
    final activeBookings = await _client
        .from('bookings')
        .select('id')
        .eq('slot_id', slotId)
        .inFilter('status', ['PENDING', 'CONFIRMED']);
    await _client.from('time_slots').update({
      'is_enabled': enabled,
      'is_available': activeBookings.isEmpty,
    }).eq('id', slotId);
  }

  Future<void> createManualSlot({
    required String barberId,
    required DateTime startAt,
    required DateTime endAt,
  }) async {
    await _client.from('time_slots').insert({
      'barber_id': barberId,
      'slot_date': startAt.toIso8601String().split('T').first,
      'start_at': startAt.toIso8601String(),
      'end_at': endAt.toIso8601String(),
      'is_enabled': true,
      'is_available': true,
      'created_by': authUser?.id,
    });
  }

  Future<void> bookSlot(String slotId) async {
    await _client.rpc('book_slot', params: {'p_slot_id': slotId});
  }

  Future<void> cancelBooking(String bookingId) async {
    await _client.rpc('cancel_booking', params: {'p_booking_id': bookingId});
  }

  Future<void> createBarber({
    required String email,
    required String name,
    required String password,
    required String phoneNumber,
  }) async {
    await _invokeManageBarbers({
      'action': 'create_barber',
      'email': email,
      'full_name': name,
      'password': password,
      'phone_number': phoneNumber,
    });
  }

  Future<void> deleteBarber(String barberId) async {
    await _invokeManageBarbers({
      'action': 'delete_barber',
      'barber_id': barberId,
    });
  }

  Future<AppUser> updateCurrentProfile({
    required String fullName,
    required String phoneNumber,
    String? avatarUrl,
  }) async {
    final userId = authUser?.id;
    if (userId == null) {
      throw StateError('Not authenticated');
    }
    final data = await _client
        .from('users')
        .update({
          'full_name': fullName.trim(),
          'phone_number': phoneNumber.trim().isEmpty ? null : phoneNumber.trim(),
          'avatar_url': avatarUrl,
        })
        .eq('id', userId)
        .select()
        .single();
    return AppUser.fromMap(data);
  }

  Future<BarberProfile> updateBarberProfile({
    required String barberId,
    required String name,
    required String phoneNumber,
    String? avatarUrl,
    bool? isActive,
  }) async {
    final payload = <String, dynamic>{
      'name': name.trim(),
      'phone_number': phoneNumber.trim().isEmpty ? null : phoneNumber.trim(),
      'avatar_url': avatarUrl,
    };
    if (isActive != null) {
      payload['is_active'] = isActive;
    }
    final data = await _client
        .from('barbers')
        .update(payload)
        .eq('id', barberId)
        .select()
        .single();
    final profile = BarberProfile.fromMap(data);
    if (profile.userId != null) {
      await _client.from('users').update({
        'full_name': name.trim(),
        'phone_number': phoneNumber.trim().isEmpty ? null : phoneNumber.trim(),
        'avatar_url': avatarUrl,
      }).eq('id', profile.userId!);
    }
    return profile;
  }

  Future<String> uploadUserAvatar({
    required Uint8List bytes,
    required String fileName,
  }) {
    final userId = authUser?.id;
    if (userId == null) {
      throw StateError('Not authenticated');
    }
    return _uploadAvatar(
      folder: 'users',
      entityId: userId,
      bytes: bytes,
      fileName: fileName,
    );
  }

  Future<String> uploadBarberAvatar({
    required String barberId,
    required Uint8List bytes,
    required String fileName,
  }) {
    return _uploadAvatar(
      folder: 'barbers',
      entityId: barberId,
      bytes: bytes,
      fileName: fileName,
    );
  }

  Stream<T> _watchQuery<T>({
    required String channelName,
    required List<String> tables,
    required Future<T> Function() loader,
  }) {
    late final StreamController<T> controller;
    RealtimeChannel? channel;

    Future<void> push() async {
      try {
        controller.add(await loader());
      } catch (error, stackTrace) {
        _logError('Repository stream error for $channelName', error);
        controller.addError(error, stackTrace);
      }
    }

    controller = StreamController<T>.broadcast(
      onListen: () async {
        await push();
        channel = _client.channel(channelName);
        for (final table in tables) {
          channel = channel!.onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: table,
            callback: (_) => push(),
          );
        }
        channel!.subscribe();
      },
      onCancel: () async {
        if (!controller.hasListener && channel != null) {
          await _client.removeChannel(channel!);
        }
      },
    );

    return controller.stream;
  }

  Future<String> _uploadAvatar({
    required String folder,
    required String entityId,
    required Uint8List bytes,
    required String fileName,
  }) async {
    final extension = _extractExtension(fileName);
    final path =
        '$folder/$entityId/${DateTime.now().millisecondsSinceEpoch}.$extension';
    await _client.storage.from('avatars').uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(upsert: true),
        );
    return _client.storage.from('avatars').getPublicUrl(path);
  }

  String _extractExtension(String fileName) {
    final lastDot = fileName.lastIndexOf('.');
    if (lastDot == -1 || lastDot == fileName.length - 1) {
      return 'jpg';
    }
    return fileName.substring(lastDot + 1).toLowerCase();
  }

  void _logError(String source, Object error) {
    if (kDebugMode) {
      debugPrint('$source error: $error');
    }
  }

  Future<void> _invokeManageBarbers(Map<String, dynamic> body) async {
    final accessToken = _client.auth.currentSession?.accessToken;
    if (accessToken == null) {
      throw StateError('Not authenticated');
    }

    await _client.functions.invoke(
      'manage-barbers',
      headers: {
        'Authorization': 'Bearer $accessToken',
      },
      body: body,
    );
  }
}
