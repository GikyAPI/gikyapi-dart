import 'package:gikyapi/gikyapi.dart';

Future<void> main() async {
  final client = GikyClient();
  final catalog = await client.listModels();
  print('Models loaded: ${(catalog['models'] as List?)?.length ?? 0}');
  client.close();
}
