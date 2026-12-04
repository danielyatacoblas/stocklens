import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../app/app_state.dart';

/// Flag file in the app support folder. No preferences plugin needed.
class FileOnboardingStore implements OnboardingStore {
  const FileOnboardingStore();

  Future<File> _file() async =>
      File('${(await getApplicationSupportDirectory()).path}/onboarding_done');

  @override
  Future<bool> isDone() async {
    try {
      return (await _file()).existsSync();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> markDone() async {
    try {
      final f = await _file();
      await f.parent.create(recursive: true);
      await f.writeAsString('1');
    } catch (_) {
      // Worst case the onboarding shows again next launch.
    }
  }
}
