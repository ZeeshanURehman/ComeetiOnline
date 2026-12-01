import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors/app_failure.dart';
import '../../core/images/photo_picker.dart';
import '../../core/images/photo_processing.dart';
import '../../core/theme/app_theme.dart';
import '../../data/registration/registration_repository.dart';
import '../../data/session/session_controller.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_widgets.dart';
import 'setup_scaffold.dart';

/// Registration step 2: profile picture, square-cropped and compressed on the
/// device with all metadata removed.
class ProfilePhotoScreen extends ConsumerStatefulWidget {
  const ProfilePhotoScreen({super.key});

  @override
  ConsumerState<ProfilePhotoScreen> createState() => _ProfilePhotoScreenState();
}

class _ProfilePhotoScreenState extends ConsumerState<ProfilePhotoScreen> {
  ProcessedPhoto? _photo;
  bool _busy = false;
  String? _error;

  Future<void> _pick(PhotoSource source) async {
    final l10n = AppLocalizations.of(context);
    final raw = await ref.read(photoPickerProvider).pick(source);
    if (raw == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final photo = await ref.read(photoProcessorProvider).avatar(raw);
      if (mounted) setState(() => _photo = photo);
    } catch (_) {
      if (mounted) setState(() => _error = l10n.photoUnreadable);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _upload() async {
    final photo = _photo;
    if (photo == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(registrationRepositoryProvider).uploadAvatar(photo.bytes);
      ref.read(sessionControllerProvider.notifier).refresh();
    } catch (error) {
      if (mounted) setState(() => _error = AppFailure.from(error).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final photo = _photo;
    return SetupScaffold(
      title: l10n.photoTitle,
      step: 2,
      child: ListView(
        padding: const EdgeInsets.all(Spacing.screen),
        children: [
          Text(l10n.photoIntro, style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: Spacing.xxl),
          Center(
            child: CircleAvatar(
              radius: 80,
              backgroundColor: scheme.surfaceContainerHighest,
              foregroundImage: photo == null ? null : MemoryImage(photo.bytes),
              child: _busy && photo == null
                  ? Semantics(
                      label: l10n.photoProcessing,
                      child: const CircularProgressIndicator(),
                    )
                  : Icon(Icons.person, size: 80, color: scheme.outline),
            ),
          ),
          FormErrorText(_error),
          const SizedBox(height: Spacing.xxl),
          if (photo != null) ...[
            FilledButton(
              onPressed: _busy ? null : _upload,
              child: _busy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.photoUse),
            ),
            const SizedBox(height: Spacing.s),
          ],
          if (photo == null)
            FilledButton.icon(
              onPressed: _busy ? null : () => _pick(PhotoSource.camera),
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(l10n.photoTake),
            )
          else
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _pick(PhotoSource.camera),
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(l10n.photoTake),
            ),
          const SizedBox(height: Spacing.s),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _pick(PhotoSource.gallery),
            icon: const Icon(Icons.photo_library_outlined),
            label: Text(l10n.photoChoose),
          ),
        ],
      ),
    );
  }
}
