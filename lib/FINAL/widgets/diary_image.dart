import 'dart:io' show File;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Показывает фото из файловой системы: Image.file(File(path)).
/// В браузере файлов нет (path это blob-ссылка), поэтому там Image.network.
class DiaryImage extends StatelessWidget {
  final String path;
  final BoxFit fit;

  const DiaryImage({super.key, required this.path, this.fit = BoxFit.cover});

  Widget _broken(BuildContext context) {
    return Container(
      color: Theme.of(context).colorScheme.primary.withOpacity(0.10),
      alignment: Alignment.center,
      child: Icon(Icons.broken_image_outlined, color: AppColors.muted),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return Image.network(
        path,
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (context, error, stackTrace) => _broken(context),
      );
    }
    return Image.file(
      File(path),
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (context, error, stackTrace) => _broken(context),
    );
  }
}
