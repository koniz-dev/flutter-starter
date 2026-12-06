import 'package:flutter_starter/core/utils/lazy_loader.dart';

Future<void> main() async {
  final descriptions = LazyLoader<String, String>(
    loader: (key) async => 'Description for $key',
  );
  final description = await descriptions.load('settings');
  assert(description == 'Description for settings');
}
