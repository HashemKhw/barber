import 'package:flutter/material.dart';
import 'package:intl/intl.dart' as intl;

class AppLocalizations {
  AppLocalizations(this.locale);

  final Locale locale;

  static const supportedLocales = [
    Locale('ar'),
    Locale('en'),
  ];

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static AppLocalizations of(BuildContext context) {
    final value = Localizations.of<AppLocalizations>(
      context,
      AppLocalizations,
    );
    assert(value != null, 'AppLocalizations not found in widget tree.');
    return value!;
  }

  bool get isArabic => locale.languageCode == 'ar';
  TextDirection get textDirection =>
      isArabic ? TextDirection.rtl : TextDirection.ltr;

  String weekdayName(int weekday) {
    final date = DateTime(2024, 1, weekday);
    return intl.DateFormat.EEEE(locale.languageCode).format(date);
  }

  String formatDate(DateTime value) =>
      intl.DateFormat.yMMMMd(locale.languageCode).format(value);

  String formatShortDate(DateTime value) =>
      intl.DateFormat('dd MMM', locale.languageCode).format(value);

  String formatTime(DateTime value) =>
      intl.DateFormat('hh:mm a', locale.languageCode).format(value);

  String get(String key) => _localizedValues[locale.languageCode]![key] ?? key;

  static const Map<String, Map<String, String>> _localizedValues = {
    'ar': {
      'appName': 'أتيلية الحلاقة',
      'welcomeBack': 'مرحباً بعودتك',
      'signInToContinue': 'سجّل الدخول لإدارة أو حجز مواعيدك',
      'login': 'تسجيل الدخول',
      'signUp': 'إنشاء حساب',
      'email': 'البريد الإلكتروني',
      'password': 'كلمة المرور',
      'fullName': 'الاسم الكامل',
      'phoneNumber': 'رقم الهاتف',
      'profile': 'الملف الشخصي',
      'changePhoto': 'تغيير الصورة',
      'removePhoto': 'إزالة الصورة',
      'confirmPassword': 'تأكيد كلمة المرور',
      'dontHaveAccount': 'ليس لديك حساب؟',
      'alreadyHaveAccount': 'لديك حساب بالفعل؟',
      'createAccount': 'إنشاء حساب',
      'logout': 'تسجيل الخروج',
      'language': 'اللغة',
      'arabic': 'العربية',
      'english': 'English',
      'bookings': 'الحجوزات',
      'myBookings': 'حجوزاتي',
      'home': 'الرئيسية',
      'barbers': 'الحلاقون',
      'selectBarber': 'اختر الحلاق',
      'selectDate': 'اختر التاريخ',
      'availableSlots': 'المواعيد المتاحة',
      'confirmBooking': 'تأكيد الحجز',
      'bookingConfirmed': 'تم تأكيد الحجز',
      'bookNow': 'احجز الآن',
      'cancelBooking': 'إلغاء الحجز',
      'workingHours': 'ساعات العمل',
      'manageSlots': 'إدارة الفترات',
      'adminDashboard': 'لوحة التحكم',
      'viewBookings': 'عرض الحجوزات',
      'manageBarbers': 'إدارة الحلاقين',
      'todayBookings': 'حجوزات اليوم',
      'availableToday': 'الفترات المتاحة اليوم',
      'generateSlots': 'توليد الفترات',
      'slotDuration': 'مدة الفترة',
      'save': 'حفظ',
      'disabled': 'محجوز',
      'closed': 'مغلق',
      'enabled': 'متاح',
      'confirmed': 'مؤكد',
      'pending': 'قيد المعالجة',
      'cancelled': 'ملغي',
      'chooseBarberFirst': 'اختر الحلاق أولاً',
      'noSlots': 'لا توجد فترات متاحة لهذا اليوم',
      'noBookings': 'لا توجد حجوزات حالياً',
      'bookingFor': 'الحجز لدى',
      'retry': 'إعادة المحاولة',
      'loading': 'جاري التحميل...',
      'errorOccurred': 'حدث خطأ غير متوقع',
      'slotUnavailable': 'الفترة لم تعد متاحة',
      'networkError': 'تعذر الاتصال. حاول مرة أخرى.',
      'sessionExpired': 'انتهت الجلسة، يرجى تسجيل الدخول مجدداً',
      'superAdmin': 'المدير العام',
      'barber': 'حلاق',
      'client': 'العميل',
      'noPhoneNumber': 'لا يوجد رقم هاتف',
      'user': 'مستخدم',
      'createBarber': 'إضافة حلاق',
      'removeBarber': 'حذف الحلاق',
      'slotDisabled': 'تم تعطيل الفترة',
      'slotEnabled': 'تم تفعيل الفترة',
      'workingHoursSaved': 'تم حفظ ساعات العمل',
      'slotsGenerated': 'تم توليد الفترات',
      'bookingSuccessMessage': 'تم حجز الموعد بنجاح وسنراك قريباً.',
      'oneBookingPerDay': 'حجز واحد فقط يومياً',
      'oneBookingPerDayMessage': 'لا يمكنك حجز أكثر من موعد واحد نشط في اليوم نفسه.',
      'status': 'الحالة',
      'refresh': 'تحديث',
      'allBookings': 'كل الحجوزات',
      'barberBookings': 'حجوزات الحلاق',
      'bookWithConfidence': 'اختر الوقت المناسب وأكد حجزك بسرعة.',
      'mainAdminOnly': 'هذه الشاشة للمدير العام فقط',
      'addBarberHint': 'أضف اسم الحلاق ليظهر للعملاء والإدارة',
      'temporaryPassword': 'كلمة مرور مؤقتة',
      'dateRangeStart': 'من تاريخ',
      'dateRangeEnd': 'إلى تاريخ',
      'monday': 'الاثنين',
      'tuesday': 'الثلاثاء',
      'wednesday': 'الأربعاء',
      'thursday': 'الخميس',
      'friday': 'الجمعة',
      'saturday': 'السبت',
      'sunday': 'الأحد',
      'close': 'إغلاق',
      'regenerate': 'إعادة التوليد',
      'homeHero': 'حلاقة أنيقة، حجز سريع، تجربة راقية.',
    },
    'en': {
      'appName': 'Modern Atelier',
      'welcomeBack': 'Welcome Back',
      'signInToContinue': 'Sign in to manage or book your appointments',
      'login': 'Login',
      'signUp': 'Sign Up',
      'email': 'Email',
      'password': 'Password',
      'fullName': 'Full Name',
      'phoneNumber': 'Phone Number',
      'profile': 'Profile',
      'changePhoto': 'Change Photo',
      'removePhoto': 'Remove Photo',
      'confirmPassword': 'Confirm Password',
      'dontHaveAccount': 'Don\'t have an account?',
      'alreadyHaveAccount': 'Already have an account?',
      'createAccount': 'Create Account',
      'logout': 'Logout',
      'language': 'Language',
      'arabic': 'العربية',
      'english': 'English',
      'bookings': 'Bookings',
      'myBookings': 'My Bookings',
      'home': 'Home',
      'barbers': 'Barbers',
      'selectBarber': 'Select Barber',
      'selectDate': 'Select Date',
      'availableSlots': 'Available Slots',
      'confirmBooking': 'Confirm Booking',
      'bookingConfirmed': 'Booking Confirmed',
      'bookNow': 'Book Now',
      'cancelBooking': 'Cancel Booking',
      'workingHours': 'Working Hours',
      'manageSlots': 'Manage Slots',
      'adminDashboard': 'Admin Dashboard',
      'viewBookings': 'View Bookings',
      'manageBarbers': 'Manage Barbers',
      'todayBookings': 'Today Bookings',
      'availableToday': 'Available Today',
      'generateSlots': 'Generate Slots',
      'slotDuration': 'Slot Duration',
      'save': 'Save',
      'disabled': 'Booked',
      'closed': 'Closed',
      'enabled': 'Available',
      'confirmed': 'Confirmed',
      'pending': 'Pending',
      'cancelled': 'Cancelled',
      'chooseBarberFirst': 'Choose a barber first',
      'noSlots': 'No available slots for this day',
      'noBookings': 'No bookings yet',
      'bookingFor': 'Booking with',
      'retry': 'Retry',
      'loading': 'Loading...',
      'errorOccurred': 'Unexpected error occurred',
      'slotUnavailable': 'This slot is no longer available',
      'networkError': 'Connection failed. Please try again.',
      'sessionExpired': 'Session expired. Please login again.',
      'superAdmin': 'Super Admin',
      'barber': 'Barber',
      'client': 'Client',
      'noPhoneNumber': 'No phone number',
      'user': 'User',
      'createBarber': 'Create Barber',
      'removeBarber': 'Delete Barber',
      'slotDisabled': 'Slot disabled',
      'slotEnabled': 'Slot enabled',
      'workingHoursSaved': 'Working hours saved',
      'slotsGenerated': 'Slots generated',
      'bookingSuccessMessage': 'Your appointment is confirmed.',
      'oneBookingPerDay': 'One booking per day',
      'oneBookingPerDayMessage': 'You cannot keep more than one active booking on the same day.',
      'status': 'Status',
      'refresh': 'Refresh',
      'allBookings': 'All Bookings',
      'barberBookings': 'Barber Bookings',
      'bookWithConfidence': 'Pick a time and confirm in seconds.',
      'mainAdminOnly': 'This screen is for the super admin only',
      'addBarberHint': 'Add a barber name so it appears for admin scheduling and user booking',
      'temporaryPassword': 'Temporary Password',
      'dateRangeStart': 'Start Date',
      'dateRangeEnd': 'End Date',
      'monday': 'Monday',
      'tuesday': 'Tuesday',
      'wednesday': 'Wednesday',
      'thursday': 'Thursday',
      'friday': 'Friday',
      'saturday': 'Saturday',
      'sunday': 'Sunday',
      'close': 'Close',
      'regenerate': 'Regenerate',
      'homeHero': 'Premium grooming, instant booking, clean experience.',
    },
  };
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      AppLocalizations.supportedLocales.any(
        (supported) => supported.languageCode == locale.languageCode,
      );

  @override
  Future<AppLocalizations> load(Locale locale) async {
    intl.Intl.defaultLocale = locale.languageCode;
    return AppLocalizations(locale);
  }

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppLocalizations> old) =>
      false;
}

extension LocalizationX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
