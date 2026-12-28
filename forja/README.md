# Forja

Mi Rutina como app de Android: rutina de gimnasio a tu medida, modo Entrenar con
pesos sugeridos, calorías y menús, y tu progreso (peso, medidas, fotos, récords).
Gratis, sin cuentas: los datos se quedan en el teléfono.

## Relación con la versión web

- La lógica (`lib/logic/`) es una traducción de `../js/logic.js`.
  `test/logic_parity_test.dart` comprueba que da **exactamente** lo mismo que la
  web en 400 perfiles (rutinas, nutrición, objetivo recomendado y menús).
- Los datos se guardan con la misma forma que la web (`mirutina_v1`), así que una
  copia de seguridad de Mi Rutina se restaura en Forja y al revés.
- Ejercicios, fotos y figuras animadas salen de la web. Después de cambiar
  `../js/exercises.js`, `../js/logic.js` o `../js/figures.js`:

  ```
  node tool/sync_web.js
  flutter test
  ```

## Comandos

```
flutter test                                   # lógica, almacenamiento y pantallas
flutter test tool/icon_test.dart               # vuelve a dibujar el icono
flutter test --update-goldens tool/shots_test.dart   # capturas en build/shots/
flutter build apk --release                    # build/app/outputs/flutter-apk/app-release.apk
```

La firma usa `android/key.properties` (fuera de git). Sin ese archivo el APK se
firma con la llave de pruebas.
