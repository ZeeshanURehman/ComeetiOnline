import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors/app_failure.dart';
import '../../core/images/photo_picker.dart';
import '../../core/images/photo_processing.dart';
import '../../core/theme/app_theme.dart';
import '../../data/registration/registration_repository.dart';
import '../../data/session/session_controller.dart';
import '../../l10n/gen/app_localizations.dart';
import '../competitions/competition_providers.dart';

/// Change the profile picture. The name is shown read-only: it was checked
/// against the CNIC and the server refuses changes after review.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  bool _busy = false;

  Future<void> _changePhoto(PhotoSource source) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final raw = await ref.read(photoPickerProvider).pick(source);
    if (raw == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final photo = await ref.read(photoProcessorProvider).avatar(raw);
      await ref.read(registrationRepositoryProvider).uploadAvatar(photo.bytes);
      ref
        ..invalidate(avatarImageProvider)
        ..read(sessionControllerProvider.notifier).refresh();
      messenger.showSnackBar(SnackBar(content: Text(l10n.editPhotoSaved)));
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(AppFailure.from(error).message)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final session = ref.watch(sessionControllerProvider).value;
    final avatar = ref.watch(avatarImageProvider).value;
    final initial = (session?.firstName.isNotEmpty ?? false)
        ? session!.firstName[0].toUpperCase()
        : '?';

    return Scaffold(
      appBar: AppBar(title: Text(l10n.editTitle)),
      body: ListView(
        padding: const EdgeInsets.all(Spacing.screen),
        children: [
          Center(
            child: CircleAvatar(
              radius: 64,
              foregroundImage: avatar,
              child: _busy ? const CircularProgressIndicator() : Text(initial),
            ),
          ),
          const SizedBox(height: Spacing.l),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _changePhoto(PhotoSource.camera),
            icon: const Icon(Icons.photo_camera_outlined),
            label: Text(l10n.photoTake),
          ),
          const SizedBox(height: Spacing.s),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _changePhoto(PhotoSource.gallery),
            icon: const Icon(Icons.photo_library_outlined),
            label: Text(l10n.photoChoose),
          ),
          const SizedBox(height: Spacing.xl),
          TextFormField(
            initialValue: session?.fullName,
            readOnly: true,
            decoration: InputDecoration(
              labelText: l10n.nameLabel,
              helperText: l10n.editNameLocked,
              helperMaxLines: 3,
              prefixIcon: const Icon(Icons.lock_outline),
            ),
          ),
        ],
      ),
    );
  }
}
