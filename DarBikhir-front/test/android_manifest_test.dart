import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  // The Flutter template sets an empty taskAffinity. AppAuth then receives the
  // answer of Keycloak in another task, without the state of the request:
  // "No stored state - unable to handle response".
  test('the main activity shares its task with the sign-in activities', () {
    final manifest =
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync();

    expect(manifest, contains('android:name=".MainActivity"'));
    expect(manifest, isNot(contains('android:taskAffinity=')));
  });
}
