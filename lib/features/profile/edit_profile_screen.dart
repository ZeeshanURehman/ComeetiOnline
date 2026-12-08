import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors/app_failure.dart';
import '../../core/images/photo_picker.dart';
import '../../core/images/photo_processing.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/zyvo_ui.dart';
import '../../data/demo/demo_backend.dart';
import '../../data/registration/registration_repository.dart';
import '../../data/session/session_controller.dart';
import '../../l10n/gen/app_localizations.dart';
import '../competitions/competition_providers.dart';
import '../registration/profile_photo_screen.dart';
import '../registration/sample_avatar.dart';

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

  /// Demonstration builds only: a fictional picture instead of a photo.
  Future<void> _useSample() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref
          .read(registrationRepositoryProvider)
          .uploadAvatar(sampleAvatarJpeg());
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
    final demo = ref.watch(usingDemoBackendProvider);

    return Scaffold(
      backgroundColor: ZyvoColors.porcelain,
      appBar: AppBar(
        title: Text(l10n.editTitle),
        backgroundColor: ZyvoColors.porcelain,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Spacing.screen,
          Spacing.s,
          Spacing.screen,
          Spacing.xxl,
        ),
        children: [
          Center(
            child: AvatarFrame(
              image: avatar,
              busy: _busy,
              radius: 60,
              fallback: Text(
                initial,
                style: AppTypography.display.copyWith(fontSize: 40),
              ),
            ),
          ),
          const SizedBox(height: Spacing.xl),
          ZyvoCard(
            padding: const EdgeInsets.all(Spacing.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.editChangePhoto, style: AppTypography.cardTitle),
                const SizedBox(height: Spacing.m),
                OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _changePhoto(PhotoSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: Text(l10n.photoTake),
                ),
                const SizedBox(height: Spacing.s),
                OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _changePhoto(PhotoSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(l10n.photoChoose),
                ),
                if (demo)
                  TextButton.icon(
                    onPressed: _busy ? null : _useSample,
                    icon: const Icon(Icons.account_circle_outlined),
                    label: Text(l10n.photoUseSample),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Spacing.l),
          ZyvoCard(
            padding: const EdgeInsets.all(Spacing.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  initialValue: session?.fullName,
                  readOnly: true,
                  decoration: InputDecoration(
                    labelText: l10n.nameLabel,
                    prefixIcon: const Icon(Icons.lock_outline),
                  ),
                ),
                const SizedBox(height: Spacing.m),
                InfoNotice(
                  l10n.editNameLocked,
                  icon: Icons.verified_user_outlined,
                  color: ZyvoColors.porcelain,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
