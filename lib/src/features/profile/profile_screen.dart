import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:barber_shop_booking_mvp/src/core/localization/app_localizations.dart';
import 'package:barber_shop_booking_mvp/src/data/models.dart';
import 'package:barber_shop_booking_mvp/src/features/profile/image_cropper_dialog.dart';
import 'package:barber_shop_booking_mvp/src/state/providers.dart';
import 'package:barber_shop_booking_mvp/src/ui/common.dart';

class AccountProfileScreen extends ConsumerStatefulWidget {
  const AccountProfileScreen({
    super.key,
    required this.user,
  });

  final AppUser user;

  @override
  ConsumerState<AccountProfileScreen> createState() => _AccountProfileScreenState();
}

class _AccountProfileScreenState extends ConsumerState<AccountProfileScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  bool _saving = false;
  String? _avatarUrl;
  Uint8List? _pendingBytes;
  String? _pendingFileName;
  String? _lastSeedKey;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.user.fullName);
    _phoneController = TextEditingController(text: widget.user.phoneNumber ?? '');
    _avatarUrl = widget.user.avatarUrl;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final barberProfileAsync = widget.user.role == AppRole.barber
        ? ref.watch(currentBarberProfileProvider)
        : const AsyncData<BarberProfile?>(null);

    return Directionality(
      textDirection: l10n.textDirection,
      child: barberProfileAsync.when(
        data: (barberProfile) {
          _syncControllersFromProfiles(barberProfile);
          return PremiumScaffold(
            title: l10n.get('profile'),
            subtitle: widget.user.email,
            child: GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Column(
                      children: [
                        _pendingBytes != null
                            ? CircleAvatar(
                                radius: 42,
                                backgroundImage: MemoryImage(_pendingBytes!),
                              )
                            : ProfileAvatar(
                                label: _nameController.text.isEmpty
                                    ? widget.user.email
                                    : _nameController.text,
                                imageUrl: _avatarUrl,
                                radius: 42,
                              ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          alignment: WrapAlignment.center,
                          children: [
                            OutlinedButton(
                              onPressed: _pickImage,
                              child: Text(l10n.get('changePhoto')),
                            ),
                            OutlinedButton(
                              onPressed: () => setState(() {
                                _pendingBytes = null;
                                _pendingFileName = null;
                                _avatarUrl = null;
                              }),
                              child: Text(l10n.get('removePhoto')),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _nameController,
                    decoration: InputDecoration(labelText: l10n.get('fullName')),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(labelText: l10n.get('phoneNumber')),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    initialValue: widget.user.email,
                    enabled: false,
                    decoration: InputDecoration(labelText: l10n.get('email')),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: _saving ? null : () => _save(barberProfile),
                    child: _saving
                        ? const CircularProgressIndicator(color: Colors.black)
                        : Text(l10n.get('save')),
                  ),
                ],
              ),
            ),
          );
        },
        error: (error, __) => Center(child: Text('$error')),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }

  void _syncControllersFromProfiles(BarberProfile? barberProfile) {
    final desiredName = barberProfile?.name ?? widget.user.fullName;
    final desiredPhone = barberProfile?.phoneNumber ?? widget.user.phoneNumber ?? '';
    final desiredAvatar = barberProfile?.avatarUrl ?? widget.user.avatarUrl;
    final seedKey = '${barberProfile?.id ?? widget.user.id}|$desiredName|$desiredPhone|$desiredAvatar';

    if (_lastSeedKey == seedKey) return;

    _nameController.text = desiredName;
    _phoneController.text = desiredPhone;
    _avatarUrl = desiredAvatar;
    _lastSeedKey = seedKey;
  }

  Future<void> _save(BarberProfile? barberProfile) async {
    setState(() => _saving = true);
    try {
      var avatarUrl = _avatarUrl;
      if (_pendingBytes != null && _pendingFileName != null) {
        avatarUrl = widget.user.role == AppRole.barber && barberProfile != null
            ? await ref.read(repositoryProvider).uploadBarberAvatar(
                  barberId: barberProfile.id,
                  bytes: _pendingBytes!,
                  fileName: _pendingFileName!,
                )
            : await ref.read(repositoryProvider).uploadUserAvatar(
                  bytes: _pendingBytes!,
                  fileName: _pendingFileName!,
                );
      }

      await ref.read(repositoryProvider).updateCurrentProfile(
            fullName: _nameController.text.trim(),
            phoneNumber: _phoneController.text.trim(),
            avatarUrl: avatarUrl,
          );

      if (widget.user.role == AppRole.barber && barberProfile != null) {
        await ref.read(repositoryProvider).updateBarberProfile(
              barberId: barberProfile.id,
              name: _nameController.text.trim(),
              phoneNumber: _phoneController.text.trim(),
              avatarUrl: avatarUrl,
            );
        ref.invalidate(currentBarberProfileProvider);
        ref.invalidate(barbersProvider);
        ref.invalidate(allBarbersProvider);
      }

      ref.invalidate(currentProfileProvider);
      if (!mounted) return;
      Navigator.of(context).pop();
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _pickImage() async {
    final result = await FilePicker.pickFiles(
      type: FileType.image,
      withData: true,
    );
    final file = result?.files.single;
    if (file?.bytes == null) return;
    if (!mounted) return;
    final cropped = await showImageCropperDialog(
      context,
      image: file!.bytes!,
    );
    if (cropped == null) return;
    if (!mounted) return;
    setState(() {
      _pendingBytes = cropped;
      _pendingFileName = file.name;
    });
  }

}
