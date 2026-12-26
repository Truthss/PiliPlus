import 'dart:io';

import 'package:PiliPlus/models/common/glass_navigation_quality.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp(
      'piliplus-glass-quality-test-',
    );
    Hive.init(tempDir.path);
    GStorage.setting = await Hive.openBox('setting');
  });

  setUp(() => GStorage.setting.clear());

  tearDownAll(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  test('missing and invalid values fall back to standard', () async {
    expect(Pref.glassNavigationQuality, GlassNavigationQuality.standard);

    await GStorage.setting.put(
      SettingBoxKey.glassNavigationQuality,
      GlassNavigationQuality.values.length,
    );
    expect(Pref.glassNavigationQuality, GlassNavigationQuality.standard);

    await GStorage.setting.put(SettingBoxKey.glassNavigationQuality, 'premium');
    expect(Pref.glassNavigationQuality, GlassNavigationQuality.standard);
  });

  test('saved quality values are read back', () async {
    for (final quality in GlassNavigationQuality.values) {
      await GStorage.setting.put(
        SettingBoxKey.glassNavigationQuality,
        quality.index,
      );
      expect(Pref.glassNavigationQuality, quality);
    }
  });

  test('quality values map to the glass package', () {
    expect(
      MainController.toGlassQuality(GlassNavigationQuality.standard),
      GlassQuality.standard,
    );
    expect(
      MainController.toGlassQuality(GlassNavigationQuality.premium),
      GlassQuality.premium,
    );
    expect(
      MainController.toGlassQuality(GlassNavigationQuality.minimal),
      GlassQuality.minimal,
    );
  });
}
