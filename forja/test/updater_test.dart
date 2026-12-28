import 'package:flutter_test/flutter_test.dart';
import 'package:forja/state/updater.dart';

void main() {
  test('compara versiones, también con el prefijo de las etiquetas', () {
    expect(Updater.isNewer('forja-v1.1.0', '1.0.1'), isTrue);
    expect(Updater.isNewer('1.0.10', '1.0.9'), isTrue);
    expect(Updater.isNewer('1.0.1', '1.0.1'), isFalse);
    expect(Updater.isNewer('v1.0.0', '1.0.1'), isFalse);
  });

  test('las notas se muestran sin Markdown', () {
    expect(Updater.plainNotes('**Nuevo:** algo\n- uno\n[enlace](https://x)'), 'Nuevo: algo\n• uno\nenlace');
  });
}
