import 'dart:io';

import 'package:host/src/ledger.dart';
import 'package:host/src/profile_lock.dart';
import 'package:host/src/store/store.dart';
import 'package:test/test.dart';

void main() {
  test('unit removal becomes observable only after commit', () async {
    final directory = Directory.systemTemp.createTempSync('ledger-removal-');
    addTearDown(() => directory.deleteSync(recursive: true));
    final lock = (await ProfileLock.tryAcquire(directory))!;
    addTearDown(lock.release);
    final store = Store.open(directory, lock);
    addTearDown(store.close);
    final ledger = Ledger(store)
      ..openInstance(
        hostPid: pid,
        hostStartedAt: null,
        desktopPid: null,
        desktopStartedAt: null,
        os: Platform.operatingSystem,
      );
    ledger.insertPending(
      containmentId: 'u1-0000000000000000',
      kind: 'agent',
      targetPath: directory.path,
      targetIdentity: 'test-directory',
    );
    const id = 'u1-0000000000000000';
    final removed = <String>[];
    ledger.onUnitRemoved = (id) {
      expect(ledger.unit(id), isNull);
      removed.add(id);
    };
    expect(
      () => ledger.inTransaction(() {
        ledger.delete(id);
        expect(removed, isEmpty);
        throw StateError('abort');
      }),
      throwsStateError,
    );
    expect(ledger.unit(id), isNotNull);
    expect(removed, isEmpty);
    ledger.inTransaction(() {
      ledger.delete(id);
      expect(removed, isEmpty);
    });
    ledger.delete(id);
    expect(removed, [id]);
  });
}
