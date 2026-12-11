import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Configuração de segurança (firestore.rules) — Issue #89', () {
    late String rules;

    setUpAll(() {
      final file = File('firestore.rules');
      expect(file.existsSync(), isTrue, reason: 'firestore.rules deve existir');
      rules = file.readAsStringSync();
    });

    test('usa rules_version 2 e política Default Deny', () {
      expect(rules, contains("rules_version = '2';"));
      expect(rules, contains('match /{document=**}'));
      expect(rules, contains('allow read, write: if false;'));
    });

    test('define controle granular para papéis idoso, personal e admin', () {
      expect(rules, contains("['personal', 'trainer']"));
      expect(rules, contains("['user', 'idoso']"));
      expect(rules, contains("hasProfileRole(['admin'])"));
      expect(rules, contains('function isPersonal()'));
      expect(rules, contains('function canManageCatalog()'));
    });

    test('protege coleções Exercicios, TreinosSugeridos, Pessoas e RegistrosAtivDia', () {
      expect(rules, contains('match /Exercicios/{exercicioId}'));
      expect(rules, contains('match /TreinosSugeridos/{treinoId}'));
      expect(rules, contains('match /Pessoas/{userId}'));
      expect(rules, contains('match /RegistrosAtivDia/{registroId}'));
    });
  });

  group('Identificador oficial de release Android e iOS — Issue #89', () {
    const officialId = 'br.ufrn.labican.ativamente';

    test('Android build.gradle.kts, Manifest e MainActivity usam $officialId', () {
      final gradle = File('android/app/build.gradle.kts').readAsStringSync();
      expect(gradle, contains('namespace = "$officialId"'));
      expect(gradle, contains('applicationId = "$officialId"'));
      expect(gradle, isNot(contains('com.example.app_academia')));

      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest, contains('android:label="AtivaMente"'));
      expect(manifest, contains('android.permission.INTERNET'));

      final mainActivity = File(
        'android/app/src/main/kotlin/br/ufrn/labican/ativamente/MainActivity.kt',
      );
      expect(mainActivity.existsSync(), isTrue);
      expect(mainActivity.readAsStringSync(), contains('package $officialId'));

      final legacyMainActivity = File(
        'android/app/src/main/kotlin/com/example/app_academia/MainActivity.kt',
      );
      expect(legacyMainActivity.existsSync(), isFalse);
    });

    test('iOS project.pbxproj e Info.plist usam $officialId', () {
      final pbxproj =
          File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
      expect(pbxproj, contains('PRODUCT_BUNDLE_IDENTIFIER = $officialId;'));
      expect(
        pbxproj,
        contains('PRODUCT_BUNDLE_IDENTIFIER = $officialId.RunnerTests;'),
      );
      expect(pbxproj, isNot(contains('com.example.appAcademia')));

      final infoPlist = File('ios/Runner/Info.plist').readAsStringSync();
      expect(infoPlist, contains('<string>AtivaMente</string>'));
    });
  });
}

