import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/theme/app_text_styles.dart';
import 'package:vyom/core/theme/app_theme.dart';

void main() {
  group('VYOM typography', () {
    test('bundles Manrope and Devanagari fallback fonts locally', () async {
      final manrope = File('assets/fonts/manrope/Manrope-Variable.ttf');
      final devanagari = File(
        'assets/fonts/noto_sans_devanagari/NotoSansDevanagari-Variable.ttf',
      );

      expect(await manrope.exists(), isTrue);
      expect(await manrope.length(), greaterThan(100000));
      expect(await devanagari.exists(), isTrue);
      expect(await devanagari.length(), greaterThan(300000));
    });

    test('light and dark themes share the compact Manrope text scale', () {
      for (final theme in <ThemeData>[
        AppTheme.lightTheme,
        AppTheme.darkTheme,
      ]) {
        expect(theme.textTheme.bodyLarge?.fontFamily, AppTextStyles.fontFamily);
        expect(
          theme.textTheme.bodyLarge?.fontFamilyFallback,
          AppTextStyles.fontFamilyFallback,
        );
        expect(theme.textTheme.displayLarge?.fontSize, 26);
        expect(theme.textTheme.displayLarge?.fontWeight, FontWeight.w700);
        expect(theme.textTheme.headlineLarge?.fontSize, 22);
        expect(theme.textTheme.headlineSmall?.fontSize, 18);
        expect(theme.textTheme.bodyLarge?.fontSize, 14);
        expect(theme.textTheme.bodyMedium?.fontSize, 13);
        expect(theme.textTheme.bodySmall?.fontSize, 12);
        expect(
          theme.textTheme.bodyLarge?.fontFamilyFallback,
          contains('NotoSansDevanagari'),
        );
      }
    });

    testWidgets('English and Hindi remain visible with system text scaling', (
      tester,
    ) async {
      const sampleText =
          '\u0928\u092E\u0938\u094D\u0924\u0947 VYOM \u2014 welcome';
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final screenSize in <Size>[
        const Size(320, 640),
        const Size(1080, 2400),
      ]) {
        tester.view.physicalSize = screenSize;
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              home: const Scaffold(
                body: Center(
                  child: SizedBox(width: 170, child: Text(sampleText)),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text(sampleText), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
