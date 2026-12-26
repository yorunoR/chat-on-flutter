import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/features/auth/auth_controller.dart';

import '../../helpers/fake_auth_storage.dart';

void main() {
  ProviderContainer createContainer(FakeAuthStorage storage) {
    final container = ProviderContainer.test(
      overrides: [authStorageProvider.overrideWithValue(storage)],
    );
    return container;
  }

  test('保存済みの UID を読み込む', () async {
    final storage = FakeAuthStorage(userUid: 'saved-uid');
    final container = createContainer(storage);

    final state = await container.read(authControllerProvider.future);

    expect(state.userUid, 'saved-uid');
    expect(state.error, isNull);
  });

  test('login は UID を保存して状態に反映する', () async {
    final storage = FakeAuthStorage();
    final container = createContainer(storage);
    await container.read(authControllerProvider.future);

    await container.read(authControllerProvider.notifier).login('  new-uid  ');

    expect(storage.userUid, 'new-uid');
    expect(
      container.read(authControllerProvider).requireValue.userUid,
      'new-uid',
    );
  });

  test('空の UID ではログインしない', () async {
    final storage = FakeAuthStorage();
    final container = createContainer(storage);
    await container.read(authControllerProvider.future);

    await container.read(authControllerProvider.notifier).login('   ');

    expect(storage.userUid, isNull);
    expect(container.read(authControllerProvider).requireValue.userUid, isNull);
  });

  test('logout は UID を消してエラーを保持する', () async {
    final storage = FakeAuthStorage(userUid: 'saved-uid');
    final container = createContainer(storage);
    await container.read(authControllerProvider.future);

    await container
        .read(authControllerProvider.notifier)
        .logout(error: 'もう一度ログインしてください');

    expect(storage.userUid, isNull);
    final state = container.read(authControllerProvider).requireValue;
    expect(state.userUid, isNull);
    expect(state.error, 'もう一度ログインしてください');
  });

  test('login は前回のエラーを消す', () async {
    final storage = FakeAuthStorage();
    final container = createContainer(storage);
    await container.read(authControllerProvider.future);
    await container
        .read(authControllerProvider.notifier)
        .logout(error: 'もう一度ログインしてください');

    await container.read(authControllerProvider.notifier).login('new-uid');

    final state = container.read(authControllerProvider).requireValue;
    expect(state.userUid, 'new-uid');
    expect(state.error, isNull);
  });
}
