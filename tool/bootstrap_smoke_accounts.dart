import 'dart:io';

import 'package:supabase/supabase.dart';

/// Creates fixed smoke-test Auth users and `public.users` roles used by
/// `test/repository_smoke_test.dart`, `integration_test/app_smoke_test.dart`,
/// and `tool/repository_smoke.dart`.
///
/// Requires [SUPABASE_SERVICE_ROLE_KEY] in the environment **or** in a
/// gitignored `.secrets_local` file (single line, JWT only).
Future<void> main() async {
  final env = _readEnv(File('.env'));
  final url = env['SUPABASE_URL'] ?? Platform.environment['SUPABASE_URL'];
  final serviceKey = _serviceRoleKey(env);

  if (url == null || url.isEmpty) {
    stderr.writeln('Missing SUPABASE_URL (.env or environment).');
    exitCode = 1;
    return;
  }
  if (serviceKey == null || serviceKey.isEmpty) {
    stderr.writeln(
      'Missing SUPABASE_SERVICE_ROLE_KEY. Set it in the environment, '
      'add it to .env for local tooling only, or put the JWT alone in '
      'gitignored .secrets_local',
    );
    exitCode = 1;
    return;
  }

  final admin = SupabaseClient(url, serviceKey);

  const adminEmail = 'a@admin.com';
  const adminPassword = 'admin1234';
  const customerEmail = 'emad@test.com';
  const customerPassword = 'emad1234';

  try {
    await _ensureAuthUser(
      admin,
      email: adminEmail,
      password: adminPassword,
      userMetadata: const {
        'full_name': 'Smoke Admin',
        'phone_number': '',
      },
    );
    await _ensureAuthUser(
      admin,
      email: customerEmail,
      password: customerPassword,
      userMetadata: const {
        'full_name': 'emad',
        'phone_number': '0790000000',
      },
    );

    await admin.from('users').update({
      'role': 'SUPER_ADMIN',
      'full_name': 'Smoke Admin',
    }).eq('email', adminEmail);

    await admin.from('users').update({
      'role': 'USER',
      'full_name': 'emad',
    }).eq('email', customerEmail);

    stdout.writeln(
        'Bootstrap OK: $adminEmail (SUPER_ADMIN), $customerEmail (USER).');
  } catch (e, st) {
    stderr.writeln('Bootstrap failed: $e');
    stderr.writeln(st);
    exitCode = 1;
  }
}

String? _serviceRoleKey(Map<String, String> env) {
  final fromEnv = Platform.environment['SUPABASE_SERVICE_ROLE_KEY'];
  if (fromEnv != null && fromEnv.isNotEmpty) return fromEnv.trim();

  final fromDotEnv = env['SUPABASE_SERVICE_ROLE_KEY'];
  if (fromDotEnv != null && fromDotEnv.isNotEmpty) return fromDotEnv.trim();

  final secretsFile = File('.secrets_local');
  if (secretsFile.existsSync()) {
    final line = secretsFile.readAsStringSync().trim();
    if (line.isNotEmpty) return line;
  }
  return null;
}

Future<void> _ensureAuthUser(
  SupabaseClient admin, {
  required String email,
  required String password,
  required Map<String, dynamic> userMetadata,
}) async {
  final existingId = await _findUserIdByEmail(admin, email);
  if (existingId != null) {
    await admin.auth.admin.updateUserById(
      existingId,
      attributes: AdminUserAttributes(
        password: password,
        emailConfirm: true,
        userMetadata: userMetadata,
      ),
    );
    return;
  }

  await admin.auth.admin.createUser(
    AdminUserAttributes(
      email: email,
      password: password,
      emailConfirm: true,
      userMetadata: userMetadata,
    ),
  );
}

Future<String?> _findUserIdByEmail(SupabaseClient admin, String email) async {
  final normalized = email.toLowerCase();
  var page = 1;
  const perPage = 200;
  while (true) {
    final users =
        await admin.auth.admin.listUsers(page: page, perPage: perPage);
    if (users.isEmpty) return null;
    for (final u in users) {
      if ((u.email ?? '').toLowerCase() == normalized) {
        return u.id;
      }
    }
    if (users.length < perPage) return null;
    page++;
  }
}

Map<String, String> _readEnv(File file) {
  final values = <String, String>{};
  if (!file.existsSync()) return values;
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
