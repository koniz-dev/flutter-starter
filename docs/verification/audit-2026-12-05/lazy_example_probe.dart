import 'package:flutter_starter/core/utils/lazy_loader.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  final lazyLoader = LazyLoader<String, Widget>(
    loader: (key) async {
      final module = await import('package:app/features/$key.dart');
      return module.createWidget();
    },
  );
  await lazyLoader.load('feature_name');
}
