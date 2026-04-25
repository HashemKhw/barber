enum AppRole { user, barber, superAdmin }

enum BookingStatus { pending, confirmed, cancelled }

class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    this.phoneNumber,
    this.avatarUrl,
    this.isActive = true,
    this.createdAt,
  });

  final String id;
  final String email;
  final String fullName;
  final AppRole role;
  final String? phoneNumber;
  final String? avatarUrl;
  final bool isActive;
  final DateTime? createdAt;

  bool get isAdmin => role == AppRole.superAdmin;
  String get initials => _initialsFrom(fullName.trim().isEmpty ? email : fullName);

  factory AppUser.fromMap(Map<String, dynamic> map) {
    return AppUser(
      id: map['id'] as String,
      email: (map['email'] ?? '') as String,
      fullName: (map['full_name'] ?? map['fullName'] ?? '') as String,
      role: parseRole(map['role'] as String? ?? 'USER'),
      phoneNumber: (map['phone_number'] ?? map['phoneNumber']) as String?,
      avatarUrl: map['avatar_url'] as String?,
      isActive: map['is_active'] as bool? ?? true,
      createdAt: map['created_at'] == null
          ? null
          : DateTime.parse(map['created_at'] as String),
    );
  }
}

class BarberProfile {
  const BarberProfile({
    required this.id,
    required this.name,
    this.userId,
    this.phoneNumber,
    this.avatarUrl,
    this.isActive = true,
    this.createdAt,
  });

  final String id;
  final String name;
  final String? userId;
  final String? phoneNumber;
  final String? avatarUrl;
  final bool isActive;
  final DateTime? createdAt;
  String get initials => _initialsFrom(name, fallback: 'B');

  factory BarberProfile.fromMap(Map<String, dynamic> map) {
    return BarberProfile(
      id: map['id'] as String,
      name: (map['name'] ?? '') as String,
      userId: map['user_id'] as String?,
      phoneNumber: (map['phone_number'] ?? map['phoneNumber']) as String?,
      avatarUrl: (map['avatar_url'] ?? map['avatarUrl']) as String?,
      isActive: map['is_active'] as bool? ?? true,
      createdAt: map['created_at'] == null
          ? null
          : DateTime.parse(map['created_at'] as String),
    );
  }
}

class TimeSlot {
  const TimeSlot({
    required this.id,
    required this.barberId,
    required this.slotDate,
    required this.startAt,
    required this.endAt,
    required this.isAvailable,
    required this.isEnabled,
    this.createdBy,
    this.barber,
  });

  final String id;
  final String barberId;
  final DateTime slotDate;
  final DateTime startAt;
  final DateTime endAt;
  final bool isAvailable;
  final bool isEnabled;
  final String? createdBy;
  final BarberProfile? barber;

  factory TimeSlot.fromMap(Map<String, dynamic> map) {
    final barberRaw = map['barber'];
    return TimeSlot(
      id: map['id'] as String,
      barberId: map['barber_id'] as String,
      slotDate: DateTime.parse(map['slot_date'] as String),
      startAt: DateTime.parse(map['start_at'] as String),
      endAt: DateTime.parse(map['end_at'] as String),
      isAvailable: map['is_available'] as bool? ?? false,
      isEnabled: map['is_enabled'] as bool? ?? false,
      createdBy: map['created_by'] as String?,
      barber: barberRaw is Map<String, dynamic>
          ? BarberProfile.fromMap(barberRaw)
          : barberRaw is List && barberRaw.isNotEmpty
              ? BarberProfile.fromMap(barberRaw.first as Map<String, dynamic>)
              : null,
    );
  }
}

class BookingRecord {
  const BookingRecord({
    required this.id,
    required this.userId,
    required this.slotId,
    required this.barberId,
    required this.status,
    required this.createdAt,
    this.customer,
    this.slot,
    this.barber,
  });

  final String id;
  final String userId;
  final String slotId;
  final String barberId;
  final BookingStatus status;
  final DateTime createdAt;
  final AppUser? customer;
  final TimeSlot? slot;
  final BarberProfile? barber;

  factory BookingRecord.fromMap(Map<String, dynamic> map) {
    final userRaw = map['customer'] ?? map['user'];
    final barberRaw = map['barber'];
    final slotRaw = map['slot'];
    return BookingRecord(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      slotId: map['slot_id'] as String,
      barberId: map['barber_id'] as String,
      status: parseBookingStatus(map['status'] as String? ?? 'CONFIRMED'),
      createdAt: DateTime.parse(map['created_at'] as String),
      customer: userRaw is Map<String, dynamic>
          ? AppUser.fromMap(userRaw)
          : userRaw is List && userRaw.isNotEmpty
              ? AppUser.fromMap(userRaw.first as Map<String, dynamic>)
              : null,
      barber: barberRaw is Map<String, dynamic>
          ? BarberProfile.fromMap(barberRaw)
          : barberRaw is List && barberRaw.isNotEmpty
              ? BarberProfile.fromMap(barberRaw.first as Map<String, dynamic>)
              : null,
      slot: slotRaw is Map<String, dynamic>
          ? TimeSlot.fromMap(slotRaw)
          : slotRaw is List && slotRaw.isNotEmpty
              ? TimeSlot.fromMap(slotRaw.first as Map<String, dynamic>)
              : null,
    );
  }
}

class WorkingHour {
  const WorkingHour({
    this.id,
    required this.barberId,
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    required this.slotDurationMinutes,
    this.isActive = true,
  });

  final String? id;
  final String barberId;
  final int dayOfWeek;
  final String startTime;
  final String endTime;
  final int slotDurationMinutes;
  final bool isActive;

  factory WorkingHour.fromMap(Map<String, dynamic> map) {
    return WorkingHour(
      id: map['id'] as String?,
      barberId: map['barber_id'] as String,
      dayOfWeek: map['day_of_week'] as int,
      startTime: map['start_time'] as String,
      endTime: map['end_time'] as String,
      slotDurationMinutes: map['slot_duration_minutes'] as int? ?? 30,
      isActive: map['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    final data = <String, dynamic>{
      'barber_id': barberId,
      'day_of_week': dayOfWeek,
      'start_time': startTime,
      'end_time': endTime,
      'slot_duration_minutes': slotDurationMinutes,
      'is_active': isActive,
    };
    if (id != null) {
      data['id'] = id;
    }
    return data;
  }
}

AppRole parseRole(String input) {
  switch (input.toUpperCase()) {
    case 'BARBER':
      return AppRole.barber;
    case 'SUPER_ADMIN':
      return AppRole.superAdmin;
    case 'USER':
    default:
      return AppRole.user;
  }
}

BookingStatus parseBookingStatus(String input) {
  switch (input.toUpperCase()) {
    case 'PENDING':
      return BookingStatus.pending;
    case 'CANCELLED':
      return BookingStatus.cancelled;
    case 'CONFIRMED':
    default:
      return BookingStatus.confirmed;
  }
}

String roleName(AppRole role) {
  switch (role) {
    case AppRole.barber:
      return 'BARBER';
    case AppRole.superAdmin:
      return 'SUPER_ADMIN';
    case AppRole.user:
      return 'USER';
  }
}

String bookingStatusName(BookingStatus status) {
  switch (status) {
    case BookingStatus.pending:
      return 'PENDING';
    case BookingStatus.cancelled:
      return 'CANCELLED';
    case BookingStatus.confirmed:
      return 'CONFIRMED';
  }
}

String _initialsFrom(String value, {String fallback = '?'}) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return fallback;
  return trimmed.substring(0, 1).toUpperCase();
}
