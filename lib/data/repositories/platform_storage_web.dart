String? _memoryJson;

Future<String?> readPersistedJson() async => _memoryJson;

Future<void> writePersistedJson(String contents) async {
  _memoryJson = contents;
}

Future<void> deleteAllPersistedJson() async {
  _memoryJson = null;
}
