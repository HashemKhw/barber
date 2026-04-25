part of 'admin_shell.dart';

class _ManageBarbersTab extends ConsumerStatefulWidget {
  const _ManageBarbersTab();

  @override
  ConsumerState<_ManageBarbersTab> createState() => _ManageBarbersTabState();
}

class _ManageBarbersTabState extends ConsumerState<_ManageBarbersTab> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final barbersAsync = ref.watch(allBarbersProvider);
    final l10n = context.l10n;

    return PremiumScaffold(
      title: l10n.get('manageBarbers'),
      subtitle: l10n.get('superAdmin'),
      embedded: true,
      child: Column(
        children: [
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.get('addBarberHint')),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('manageBarberNameField'),
                  controller: _nameController,
                  decoration: InputDecoration(labelText: l10n.get('fullName')),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('manageBarberPhoneField'),
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(labelText: l10n.get('phoneNumber')),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('manageBarberEmailField'),
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(labelText: l10n.get('email')),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('manageBarberPasswordField'),
                  controller: _passwordController,
                  obscureText: true,
                  decoration: InputDecoration(labelText: l10n.get('password')),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  key: const Key('createBarberButton'),
                  onPressed: _busy
                      ? null
                      : () async {
                          final name = _nameController.text.trim();
                          final email = _emailController.text.trim();
                          final password = _passwordController.text.trim();
                          final phone = _phoneController.text.trim();
                          if (name.isEmpty || email.isEmpty || password.length < 6) {
                            return;
                          }
                          setState(() => _busy = true);
                          try {
                            await ref.read(repositoryProvider).createBarber(
                                  email: email,
                                  name: name,
                                  password: password,
                                  phoneNumber: phone,
                                );
                            ref.invalidate(barbersProvider);
                            ref.invalidate(allBarbersProvider);
                            _nameController.clear();
                            _phoneController.clear();
                            _emailController.clear();
                            _passwordController.clear();
                          } finally {
                            if (mounted) setState(() => _busy = false);
                          }
                        },
                  child: _busy
                      ? const CircularProgressIndicator(color: Colors.black)
                      : Text(l10n.get('createBarber')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          barbersAsync.when(
            data: (barbers) => Column(
              children: barbers.map((barber) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: GlassCard(
                    child: Row(
                      children: [
                        ProfileAvatar(
                          label: barber.name,
                          imageUrl: barber.avatarUrl,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                barber.name,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 6),
                              if ((barber.phoneNumber ?? '').trim().isNotEmpty)
                                Text(barber.phoneNumber!),
                              if ((barber.phoneNumber ?? '').trim().isNotEmpty)
                                const SizedBox(height: 6),
                              Text(
                                barber.isActive
                                    ? l10n.get('enabled')
                                    : l10n.get('closed'),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 132,
                              child: OutlinedButton(
                                onPressed: () async {
                                  final saved = await showDialog<bool>(
                                    context: context,
                                    builder: (_) => _BarberEditorDialog(barber: barber),
                                  );
                                  if (saved == true) {
                                    ref.invalidate(barbersProvider);
                                    ref.invalidate(allBarbersProvider);
                                  }
                                },
                                child: Text(l10n.get('save')),
                              ),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              width: 132,
                              child: OutlinedButton(
                                key: const Key('removeBarberButton'),
                                onPressed: () async {
                                  await ref.read(repositoryProvider).deleteBarber(barber.id);
                                  ref.invalidate(barbersProvider);
                                  ref.invalidate(allBarbersProvider);
                                },
                                child: Text(l10n.get('removeBarber')),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            error: (error, __) => Text('${l10n.get('errorOccurred')}\n$error'),
            loading: () => const Center(child: CircularProgressIndicator()),
          ),
        ],
      ),
    );
  }
}

class _BarberEditorDialog extends ConsumerStatefulWidget {
  const _BarberEditorDialog({required this.barber});

  final BarberProfile barber;

  @override
  ConsumerState<_BarberEditorDialog> createState() => _BarberEditorDialogState();
}

class _BarberEditorDialogState extends ConsumerState<_BarberEditorDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  Uint8List? _pendingBytes;
  String? _pendingFileName;
  late String? _avatarUrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.barber.name);
    _phoneController = TextEditingController(text: widget.barber.phoneNumber ?? '');
    _avatarUrl = widget.barber.avatarUrl;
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
    return AlertDialog(
      backgroundColor: AppTheme.card,
      title: Text(l10n.get('manageBarbers')),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Column(
                  children: [
                    _pendingBytes != null
                        ? CircleAvatar(
                            radius: 38,
                            backgroundImage: MemoryImage(_pendingBytes!),
                          )
                        : ProfileAvatar(
                            label: _nameController.text,
                            imageUrl: _avatarUrl,
                            radius: 38,
                          ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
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
              const SizedBox(height: 16),
              TextField(
                controller: _nameController,
                decoration: InputDecoration(labelText: l10n.get('fullName')),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: l10n.get('phoneNumber')),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: Text(l10n.get('close')),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const CircularProgressIndicator(color: Colors.black)
              : Text(l10n.get('save')),
        ),
      ],
    );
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

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      var avatarUrl = _avatarUrl;
      if (_pendingBytes != null && _pendingFileName != null) {
        avatarUrl = await ref.read(repositoryProvider).uploadBarberAvatar(
              barberId: widget.barber.id,
              bytes: _pendingBytes!,
              fileName: _pendingFileName!,
            );
      }
      await ref.read(repositoryProvider).updateBarberProfile(
            barberId: widget.barber.id,
            name: _nameController.text.trim(),
            phoneNumber: _phoneController.text.trim(),
            avatarUrl: avatarUrl,
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }
}
