import 'package:web/web.dart' as web;

const _lastTickStorageKey = 'solaris.last_market_tick';

Future<String?> readLastTickTimestamp() async =>
    web.window.localStorage.getItem(_lastTickStorageKey);

Future<void> writeLastTickTimestamp(String value) async {
  web.window.localStorage.setItem(_lastTickStorageKey, value);
}
