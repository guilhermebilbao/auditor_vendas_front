import 'package:auditor_vendas_front/core/config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('resolverApiUrl', () {
    test('release sem API_URL vai para a produção, nunca para localhost', () {
      for (final emulador in [true, false]) {
        expect(
          resolverApiUrl(
            definida: '',
            release: true,
            emuladorAndroid: emulador,
          ),
          apiUrlProducao,
        );
      }
    });

    test('debug sem API_URL usa o backend local', () {
      expect(
        resolverApiUrl(definida: '', release: false, emuladorAndroid: true),
        'http://10.0.2.2:8088',
      );
      expect(
        resolverApiUrl(definida: '', release: false, emuladorAndroid: false),
        'http://localhost:8088',
      );
    });

    test('API_URL definida vale em qualquer modo e perde a barra final', () {
      for (final release in [true, false]) {
        expect(
          resolverApiUrl(
            definida: ' http://192.168.0.10:8088/ ',
            release: release,
            emuladorAndroid: false,
          ),
          'http://192.168.0.10:8088',
        );
      }
    });
  });
}
