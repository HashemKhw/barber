import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:barber_shop_booking_mvp/src/core/app_theme.dart';
import 'package:barber_shop_booking_mvp/src/core/localization/app_localizations.dart';
import 'package:barber_shop_booking_mvp/src/features/auth/auth_screen.dart';
import 'package:barber_shop_booking_mvp/src/state/providers.dart';

class BarberBookingApp extends ConsumerWidget {
  const BarberBookingApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Barber Booking MVP',
      theme: AppTheme.dark(),
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const AuthGate(),
    );
  }
}
