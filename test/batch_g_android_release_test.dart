import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Batch G Android Release Hardening', () {
    test('build.gradle.kts enables R8 minification, resource shrinking, and ProGuard rules', () {
      final gradle = File('android/app/build.gradle.kts').readAsStringSync();
      expect(gradle.contains('isMinifyEnabled = true'), isTrue);
      expect(gradle.contains('isShrinkResources = true'), isTrue);
      expect(gradle.contains('proguard-rules.pro'), isTrue);
      expect(File('android/app/proguard-rules.pro').existsSync(), isTrue);
    });

    test('AndroidManifest disables allowBackup and cleartext traffic', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(manifest.contains('android:allowBackup="false"'), isTrue);
      expect(manifest.contains('android:usesCleartextTraffic="false"'), isTrue);
    });
  });
}
