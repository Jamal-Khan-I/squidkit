import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/liquid_tokens.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/widgets/frosted_sheet.dart';
import '../../../../core/widgets/frosted_snackbar.dart';
import '../../../../core/widgets/tonal_card.dart';
import '../../viewmodel/studio_providers.dart';

/// Compact sheet for editing the local preview profile identity used in the
/// static LinkedIn Feed Preview (stored strictly in Drift SQLite).
Future<void> showPreviewProfileEditorSheet(
  BuildContext context, {
  required String initialName,
  required String initialHeadline,
}) {
  return showLiquidGlassSheet<void>(
    context,
    maxHeightFactor: 0.72,
    builder: (_) => _PreviewProfileEditorContent(
      initialName: initialName,
      initialHeadline: initialHeadline,
    ),
  );
}

class _PreviewProfileEditorContent extends ConsumerStatefulWidget {
  const _PreviewProfileEditorContent({
    required this.initialName,
    required this.initialHeadline,
  });

  final String initialName;
  final String initialHeadline;

  @override
  ConsumerState<_PreviewProfileEditorContent> createState() =>
      _PreviewProfileEditorContentState();
}

class _PreviewProfileEditorContentState
    extends ConsumerState<_PreviewProfileEditorContent> {
  late final TextEditingController _nameController;
  late final TextEditingController _headlineController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _headlineController = TextEditingController(text: widget.initialHeadline);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _headlineController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await ref
        .read(studioControllerProvider.notifier)
        .updatePreviewProfile(
          displayName: _nameController.text,
          headline: _headlineController.text,
        );
    if (!mounted) return;
    AppHaptics.light();
    Navigator.of(context).pop();
    showFrostedSnackBar(
      context,
      message: 'Preview profile saved locally.',
      icon: LucideIcons.circleCheck,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        tokens.spaceMd,
        tokens.spaceSm,
        tokens.spaceMd,
        tokens.spaceMd,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Preview profile', style: tokens.displayHeading(fontSize: 22)),
          const SizedBox(height: 4),
          Text(
            'Shown only inside your local LinkedIn preview card.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          SizedBox(height: tokens.spaceMd),
          TonalCard(
            level: TonalSurfaceLevel.secondary,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            borderRadius: tokens.radiusSmall + 2,
            child: TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              style: Theme.of(context).textTheme.bodyMedium,
              decoration: InputDecoration(
                labelText: 'Display name',
                labelStyle: Theme.of(context).textTheme.labelMedium,
                border: InputBorder.none,
              ),
            ),
          ),
          SizedBox(height: tokens.spaceSm + 2),
          TonalCard(
            level: TonalSurfaceLevel.secondary,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            borderRadius: tokens.radiusSmall + 2,
            child: TextField(
              controller: _headlineController,
              maxLines: 2,
              minLines: 1,
              textCapitalization: TextCapitalization.sentences,
              style: Theme.of(context).textTheme.bodyMedium,
              decoration: InputDecoration(
                labelText: 'Headline',
                labelStyle: Theme.of(context).textTheme.labelMedium,
                border: InputBorder.none,
              ),
            ),
          ),
          SizedBox(height: tokens.spaceMd),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _save,
              child: const Text('Save profile'),
            ),
          ),
        ],
      ),
    );
  }
}
