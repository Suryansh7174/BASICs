import 'dart:io';

import 'package:flutter/services.dart';

const MethodChannel _storageChannel = MethodChannel('com.kvs.basics/storage');

Future<String?> readPersistedJson() async {
  if (Platform.isAndroid) {
    try {
      return await _storageChannel.invokeMethod<String>('loadEncryptedState');
    } catch (_) {
      return null;
    }
  }
  final file = File(
    '${Directory.systemTemp.path}${Platform.pathSeparator}basics_mvp_state.json',
  );
  if (await file.exists()) {
    return file.readAsString();
  }
  return null;
}

Future<void> writePersistedJson(String contents) async {
  if (Platform.isAndroid) {
    try {
      await _storageChannel.invokeMethod<bool>(
        'saveEncryptedState',
        <String, dynamic>{'json': contents},
      );
      return;
    } catch (_) {
      return;
    }
  }
  final file = File(
    '${Directory.systemTemp.path}${Platform.pathSeparator}basics_mvp_state.json',
  );
  await file.writeAsString(contents, flush: true);
}

Future<void> deleteAllPersistedJson() async {
  if (Platform.isAndroid) {
    try {
      await _storageChannel.invokeMethod<bool>('deleteAllLocalData');
      return;
    } catch (_) {
      return;
    }
  }
  final file = File(
    '${Directory.systemTemp.path}${Platform.pathSeparator}basics_mvp_state.json',
  );
  if (await file.exists()) {
    await file.delete();
  }
}
