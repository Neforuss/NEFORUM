// The composer's bottom bar in a narrow column, with normal and larger text.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neforum_app/state/composer.dart';
import 'package:neforum_app/state/providers.dart';
import 'package:neforum_app/state/services.dart';
import 'package:neforum_app/theme/app_theme.dart';
import 'package:neforum_app/theme/tokens.dart';
import 'package:neforum_app/ui/compose/action_bar.dart';

import 'photo_editor_support.dart';

/// Enlarges text the way Android 14 does: large sizes stay as they are.
class _AndroidLike extends TextScaler {
  const _AndroidLike(this.factor);
  final double factor;

  @override
  double scale(double fontSize) => fontSize >= 100 ? fontSize : fontSize * factor;

  @override
  double get textScaleFactor => factor;
}

void main() {
  setUpAll(loadFonts);

  for (final scheduled in [false, true]) {
    testWidgets('no button is cut off, ${scheduled ? 'scheduled' : 'not scheduled'}', (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final services = (await tester.runAsync(() => AppServices.create(demo: true, storage: MemoryStorage())))!;
      for (final scale in [1.0, 1.3, 1.6]) {
        for (final width in [470.0, 520.0, 640.0, 800.0]) {
          await tester.pumpWidget(ProviderScope(
            overrides: [servicesProvider.overrideWithValue(services)],
            child: MaterialApp(
              theme: buildTheme(Brightness.light, AccentChoice.ocean),
              home: MediaQuery(
                data: MediaQueryData(size: const Size(1200, 900), textScaler: _AndroidLike(scale)),
                child: Scaffold(
                  body: Center(
                    child: SizedBox(
                      width: width,
                      child: ComposerActionBar(onSaveDraft: () {}, onSchedule: () {}, onPublish: () {}, onShowProblems: () {}),
                    ),
                  ),
                ),
              ),
            ),
          ));
          final c = ProviderScope.containerOf(tester.element(find.byType(ComposerActionBar)));
          c.read(composerProvider.notifier)
            ..setText('Words')
            ..setSchedule(scheduled ? DateTime.now().add(const Duration(days: 1)) : null);
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.takeException(), isNull, reason: 'width $width, text x$scale');
        }
      }
      await finish(tester);
    });
  }
}
