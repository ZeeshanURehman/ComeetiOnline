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
import '../auth/auth_widgets.dart';
import 'sample_avatar.dart';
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

  /// Demonstration builds only: a fictional picture instead of a selfie.
  void _useSample() => setState(() {
    _error = null;
    _photo = ProcessedPhoto(bytes: sampleAvatarJpeg(), width: 512, height: 512);
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final photo = _photo;
    final demo = ref.watch(usingDemoBackendProvider);
    return SetupScaffold(
      title: l10n.photoTitle,
      step: 2,
      child: FormPage(
        padding: const EdgeInsets.all(Spacing.screen),
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.photoTitle,
              style: AppTypography.title,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: Spacing.s),
          Text(
            l10n.photoIntro,
            style: AppTypography.support.copyWith(height: 1.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: Spacing.xl),
          Center(
            child: AvatarFrame(
              image: photo == null ? null : MemoryImage(photo.bytes),
              busy: _busy && photo == null,
              busyLabel: l10n.photoProcessing,
            ),
          ),
          FormErrorText(_error),
          const SizedBox(height: Spacing.xl),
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
          if (demo) ...[
            const SizedBox(height: Spacing.l),
            InfoNotice(l10n.photoSampleNote),
            TextButton.icon(
              onPressed: _busy ? null : _useSample,
              icon: const Icon(Icons.account_circle_outlined),
              label: Text(l10n.photoUseSample),
            ),
          ],
        ],
      ),
    );
  }
}

/// Large round profile picture with a white ring on sage, a placeholder
/// figure when empty and a small camera badge.
class AvatarFrame extends StatelessWidget {
  const AvatarFrame({
    super.key,
    this.image,
    this.busy = false,
    this.busyLabel,
    this.radius = 76,
    this.fallback,
  });

  final ImageProvider? image;
  final bool busy;
  final String? busyLabel;
  final double radius;

  /// Shown when there is no picture (defaults to a person icon).
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [ZyvoColors.sage, Color(0xFFEDF4EE)],
            ),
          ),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: const BoxDecoration(
              color: ZyvoColors.white,
              shape: BoxShape.circle,
            ),
            child: CircleAvatar(
              radius: radius,
              backgroundColor: ZyvoColors.blush,
              foregroundImage: image,
              child: busy
                  ? Semantics(
                      label: busyLabel,
                      child: const CircularProgressIndicator(),
                    )
                  : fallback ??
                        Icon(
                          Icons.person_rounded,
                          size: radius,
                          color: ZyvoColors.maroonSoft,
                        ),
            ),
          ),
        ),
        Positioned(
          right: 6,
          bottom: 6,
          child: ExcludeSemantics(
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: ZyvoColors.maroon,
                shape: BoxShape.circle,
                border: Border.all(color: ZyvoColors.white, width: 3),
              ),
              child: const Icon(
                Icons.photo_camera_rounded,
                color: ZyvoColors.white,
                size: 20,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
