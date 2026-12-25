import 'package:flutter_test/flutter_test.dart';
import 'package:repclub/core/constants.dart';

void main() {
  test('formatCoins shortens large numbers', () {
    expect(AppConstants.formatCoins(-5), '0');
    expect(AppConstants.formatCoins(950), '950');
    expect(AppConstants.formatCoins(1500), '1.5K');
    expect(AppConstants.formatCoins(2000000), '2M');
  });
}
