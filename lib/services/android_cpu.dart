// The standalone Dart CLI uses llamadart and has no Flutter plugin registry.
abstract class AndroidCpu {
  static bool get useForProcess => false;
  static Future<AndroidCpu> load(String path, int context, int threads) =>
      throw UnsupportedError('Android CPU plugin requires Flutter');
  Stream<String> reply(
    List<Map<String, dynamic>> turns,
    Map<String, dynamic> settings,
    int context,
    bool Function() stopped,
  );
  void stop();
  Future<void> dispose();
}
