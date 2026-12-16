import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/ai/ai_providers.dart';
import 'package:vyom/core/ai/vyom_ai_core.dart';

void main() {
  test('AI core defaults to the server-side provider', () {
    expect(VyomAiCore.instance.provider, isA<SupabaseEdgeAiProvider>());
  });
}
