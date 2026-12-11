import 'package:flutter_test/flutter_test.dart';
import 'package:neurodesk/services/neuro_client.dart';

void main() {
  test('NeuroClient formats and normalizes 9-digit IDs', () {
    expect(NeuroClient.formatId('482910374'), '482 910 374');
    expect(NeuroClient.normalizeId('482 910 374'), '482910374');
  });
}
