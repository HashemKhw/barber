import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:barber_shop_booking_mvp/src/core/app_theme.dart';
import 'package:barber_shop_booking_mvp/src/core/localization/app_localizations.dart';
import 'package:barber_shop_booking_mvp/src/data/models.dart';
import 'package:barber_shop_booking_mvp/src/features/admin/admin_shell.dart';
import 'package:barber_shop_booking_mvp/src/features/user/user_shell.dart';
import 'package:barber_shop_booking_mvp/src/state/providers.dart';
import 'package:barber_shop_booking_mvp/src/ui/common.dart';

class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(authStateProvider);
    final profile = ref.watch(currentProfileProvider);
    final session = Supabase.instance.client.auth.currentSession;
    final authUser = Supabase.instance.client.auth.currentUser;

    if (session == null) {
      return const AuthScreen();
    }

    // Enforce email verification: if the user exists but hasn't confirmed email yet,
    // block access to the app and show a dedicated verification screen.
    if (authUser?.email != null && authUser?.emailConfirmedAt == null) {
      return VerifyEmailScreen(email: authUser!.email!);
    }

    return profile.when(
      data: (user) {
        if (user == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (!user.isActive) {
          return const AuthScreen(
            bannerMessage: 'This account has been deactivated.',
          );
        }

        if (user.role == AppRole.superAdmin || user.role == AppRole.barber) {
          return AdminShell(user: user);
        }
        return UserShell(user: user);
      },
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (_, __) => const AuthScreen(),
    );
  }
}

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, this.bannerMessage});

  final String? bannerMessage;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen>
    with SingleTickerProviderStateMixin {
  final _loginKey = GlobalKey<FormState>();
  final _signupKey = GlobalKey<FormState>();

  final _loginEmail = TextEditingController();
  final _loginPassword = TextEditingController();
  final _signupName = TextEditingController();
  final _signupEmail = TextEditingController();
  final _signupPhone = TextEditingController();
  final _signupPassword = TextEditingController();
  final _signupConfirmPassword = TextEditingController();

  bool _loginLoading = false;
  bool _signupLoading = false;

  @override
  void dispose() {
    _loginEmail.dispose();
    _loginPassword.dispose();
    _signupName.dispose();
    _signupEmail.dispose();
    _signupPhone.dispose();
    _signupPassword.dispose();
    _signupConfirmPassword.dispose();
    super.dispose();
  }

  Future<void> _performLogin() async {
    if (!_loginKey.currentState!.validate()) return;
    final networkErrorMessage = context.l10n.get('networkError');
    setState(() => _loginLoading = true);
    try {
      await ref.read(repositoryProvider).signIn(
            email: _loginEmail.text.trim(),
            password: _loginPassword.text.trim(),
          );
    } on AuthException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage(networkErrorMessage);
    } finally {
      if (mounted) setState(() => _loginLoading = false);
    }
  }

  Future<void> _performSignup() async {
    if (!_signupKey.currentState!.validate()) return;
    final networkErrorMessage = context.l10n.get('networkError');
    setState(() => _signupLoading = true);
    try {
      await ref.read(repositoryProvider).signUp(
            email: _signupEmail.text.trim(),
            password: _signupPassword.text.trim(),
            fullName: _signupName.text.trim(),
            phoneNumber: _signupPhone.text.trim(),
          );
      // Even if the backend returns a session, we require email confirmation before
      // allowing the user into the app.
      await Supabase.instance.client.auth.signOut();
      _showMessage('Account created. Check your email to confirm before signing in.');
    } on AuthException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage(networkErrorMessage);
    } finally {
      if (mounted) setState(() => _signupLoading = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = ref.watch(localeProvider);

    return DefaultTabController(
      length: 2,
      child: Directionality(
        textDirection: l10n.textDirection,
        child: Scaffold(
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppTheme.background, Color(0xFF090A0C)],
              ),
            ),
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: GlassCard(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.get('appName'),
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineLarge
                                          ?.copyWith(color: AppTheme.gold),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      l10n.get('signInToContinue'),
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                    ),
                                  ],
                                ),
                              ),
                              SegmentedButton<Locale>(
                                segments: [
                                  ButtonSegment(
                                    value: const Locale('ar'),
                                    label: Text(l10n.get('arabic')),
                                  ),
                                  ButtonSegment(
                                    value: const Locale('en'),
                                    label: Text(l10n.get('english')),
                                  ),
                                ],
                                selected: {locale},
                                onSelectionChanged: (value) {
                                  ref.read(localeProvider.notifier).state =
                                      value.first;
                                },
                              ),
                            ],
                          ),
                          if (widget.bannerMessage != null) ...[
                            const SizedBox(height: 16),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppTheme.danger.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(widget.bannerMessage!),
                            ),
                          ],
                          const SizedBox(height: 20),
                          TabBar(
                            indicatorColor: AppTheme.gold,
                            labelColor: AppTheme.gold,
                            unselectedLabelColor: AppTheme.muted,
                            tabs: [
                              Tab(text: l10n.get('login')),
                              Tab(text: l10n.get('signUp')),
                            ],
                          ),
                          const SizedBox(height: 20),
                          SizedBox(
                            height: 430,
                            child: TabBarView(
                              children: [
                                Form(
                                  key: _loginKey,
                                  child: Column(
                                    children: [
                                      TextFormField(
                                        key: const Key('loginEmailField'),
                                        controller: _loginEmail,
                                        decoration: InputDecoration(
                                          labelText: l10n.get('email'),
                                        ),
                                        validator: (value) => (value == null ||
                                                !value.contains('@'))
                                            ? l10n.get('email')
                                            : null,
                                      ),
                                      const SizedBox(height: 16),
                                      TextFormField(
                                        key: const Key('loginPasswordField'),
                                        controller: _loginPassword,
                                        obscureText: true,
                                        decoration: InputDecoration(
                                          labelText: l10n.get('password'),
                                        ),
                                        validator: (value) => (value == null ||
                                                value.length < 6)
                                            ? l10n.get('password')
                                            : null,
                                      ),
                                      const Spacer(),
                                      ElevatedButton(
                                        key: const Key('loginButton'),
                                        onPressed:
                                            _loginLoading ? null : _performLogin,
                                        child: _loginLoading
                                            ? const CircularProgressIndicator()
                                            : Text(l10n.get('login')),
                                      ),
                                    ],
                                  ),
                                ),
                                Form(
                                  key: _signupKey,
                                  child: Column(
                                    children: [
                                      TextFormField(
                                        key: const Key('signupNameField'),
                                        controller: _signupName,
                                        decoration: InputDecoration(
                                          labelText: l10n.get('fullName'),
                                        ),
                                        validator: (value) =>
                                            (value == null || value.isEmpty)
                                                ? l10n.get('fullName')
                                                : null,
                                      ),
                                      const SizedBox(height: 16),
                                      TextFormField(
                                        key: const Key('signupEmailField'),
                                        controller: _signupEmail,
                                        decoration: InputDecoration(
                                          labelText: l10n.get('email'),
                                        ),
                                        validator: (value) => (value == null ||
                                                !value.contains('@'))
                                            ? l10n.get('email')
                                            : null,
                                      ),
                                      const SizedBox(height: 16),
                                      TextFormField(
                                        key: const Key('signupPhoneField'),
                                        controller: _signupPhone,
                                        keyboardType: TextInputType.phone,
                                        decoration: InputDecoration(
                                          labelText: l10n.get('phoneNumber'),
                                        ),
                                        validator: (value) =>
                                            (value == null || value.trim().isEmpty)
                                                ? l10n.get('phoneNumber')
                                                : null,
                                      ),
                                      const SizedBox(height: 16),
                                      TextFormField(
                                        key: const Key('signupPasswordField'),
                                        controller: _signupPassword,
                                        obscureText: true,
                                        decoration: InputDecoration(
                                          labelText: l10n.get('password'),
                                        ),
                                        validator: (value) => (value == null ||
                                                value.length < 6)
                                            ? l10n.get('password')
                                            : null,
                                      ),
                                      const SizedBox(height: 16),
                                      TextFormField(
                                        key: const Key('signupConfirmPasswordField'),
                                        controller: _signupConfirmPassword,
                                        obscureText: true,
                                        decoration: InputDecoration(
                                          labelText:
                                              l10n.get('confirmPassword'),
                                        ),
                                        validator: (value) =>
                                            value != _signupPassword.text
                                                ? l10n.get('confirmPassword')
                                                : null,
                                      ),
                                      const Spacer(),
                                      ElevatedButton(
                                        key: const Key('signupButton'),
                                        onPressed: _signupLoading
                                            ? null
                                            : _performSignup,
                                        child: _signupLoading
                                            ? const CircularProgressIndicator()
                                            : Text(l10n.get('createAccount')),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key, required this.email});

  final String email;

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  bool _resending = false;

  Future<void> _resend() async {
    if (_resending) return;
    setState(() => _resending = true);
    try {
      await Supabase.instance.client.auth.resend(
        email: widget.email,
        type: OtpType.signup,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Verification email resent.')),
      );
    } on AuthException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to resend verification email.')),
      );
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  Future<void> _signOut() async {
    await Supabase.instance.client.auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Directionality(
      textDirection: l10n.textDirection,
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppTheme.background, Color(0xFF090A0C)],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: GlassCard(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Verify your email',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(color: AppTheme.gold),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'We sent a verification link to:',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          widget.email,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Open your inbox and confirm your email to continue. '
                          'After confirming, come back here — the app will unlock automatically.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                onPressed: _resending ? null : _resend,
                                child: _resending
                                    ? const CircularProgressIndicator()
                                    : const Text('Resend email'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: _signOut,
                          child: const Text('Sign out'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
