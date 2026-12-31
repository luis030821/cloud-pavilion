import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double ratio(Color a, Color b) {
  final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  test('次要文字对比度不低于 4.5:1', () {
    for (final bg in [
      AppColors.lightSurface,
      AppColors.lightBg,
      AppColors.lightPrimarySoft,
    ]) {
      expect(ratio(AppColors.lightInk3, bg), greaterThanOrEqualTo(4.5));
    }
    for (final bg in [
      AppColors.darkSurface,
      AppColors.darkBg,
      AppColors.darkPrimarySoft,
    ]) {
      expect(ratio(AppColors.darkInk3, bg), greaterThanOrEqualTo(4.5));
    }
  });
}
