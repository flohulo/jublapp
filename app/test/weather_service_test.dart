import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jublapp/services/weather_service.dart';

import 'helpers.dart';

void main() {
  test('Wetter wird 10 Minuten zwischengespeichert, force lädt neu', () async {
    var calls = 0;
    final service = WeatherService(
      client: MockClient((request) async {
        calls++;
        return http.Response(jsonEncode(sampleWeather), 200);
      }),
    );

    await service.fetch();
    await service.fetch();
    expect(calls, 1);

    await service.fetch(force: true);
    expect(calls, 2);
  });

  test('Fehlgeschlagene Abfragen werden nicht zwischengespeichert', () async {
    var calls = 0;
    final service = WeatherService(
      client: MockClient((request) async {
        calls++;
        return calls == 1
            ? http.Response('nope', 500)
            : http.Response(jsonEncode(sampleWeather), 200);
      }),
    );

    await expectLater(service.fetch(), throwsA(anything));
    await service.fetch();
    expect(calls, 2);
  });
}
