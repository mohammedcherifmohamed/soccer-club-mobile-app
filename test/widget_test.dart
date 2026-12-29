import 'package:flutter_test/flutter_test.dart';
import 'package:soccer_star/model.dart';

void main() {
  test('Cherrad gets 36 points and 5 stars', () {
    final r = Store().result(Store().players.first);
    expect(r.total, 36);
    expect(r.stars, 5);
  });
}
