import 'package:flutter/material.dart';
import 'package:forui/forui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../../core/media/image_storage.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';

Future<String?> pickRecipeImage({
  required BuildContext context,
  required ImageStorage storage,
  required String ownerId,
}) async {
  final source = await showDialog<ImageSource>(
    context: context,
    builder: (context) {
      final colors = context.colors;
      return Dialog(
        backgroundColor: colors.surface,
        shape: context.radii.sheetShape,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '添加照片',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: colors.ink,
                ),
              ),
              const SizedBox(height: 12),
              AppButton(
                onPress: () => Navigator.pop(context, ImageSource.gallery),
                variant: AppButtonVariant.secondary,
                prefix: const Icon(FLucideIcons.image),
                child: const Text('从相册选择'),
              ),
              const SizedBox(height: 8),
              AppButton(
                onPress: () => Navigator.pop(context, ImageSource.camera),
                variant: AppButtonVariant.secondary,
                prefix: const Icon(FLucideIcons.camera),
                child: const Text('拍照'),
              ),
              const SizedBox(height: 4),
              AppButton(
                onPress: () => Navigator.pop(context),
                variant: AppButtonVariant.ghost,
                child: const Text('取消'),
              ),
            ],
          ),
        ),
      );
    },
  );
  if (source == null || !context.mounted) return null;
  try {
    final picked = await ImagePicker().pickImage(source: source);
    if (picked == null) return null;
    final stored = await storage.store(
      source: picked,
      transactionId: ownerId,
      imageId: const Uuid().v4(),
    );
    return stored.imagePath;
  } catch (error) {
    if (context.mounted) {
      showAppToast(
        context,
        message: '添加照片失败：$error',
        level: AppToastLevel.error,
      );
    }
    return null;
  }
}
