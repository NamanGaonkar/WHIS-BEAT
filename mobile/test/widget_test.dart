import 'package:flutter_test/flutter_test.dart';
import 'package:whis_beats/theme/whis_theme.dart';

void main() {
  test('WHIS BEATS theme defaults to adaptive dark glass palette', () {
    final controller = WhisThemeController();
    expect(controller.mode, WhisThemeMode.adaptive);
    expect(
      controller.palette.background,
      WhisPalette.darkWithAccent(controller.accentColor).background,
    );
  });
}
