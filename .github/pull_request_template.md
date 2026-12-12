## Qué cambia

<!-- Resumen breve del cambio y por qué. -->

## Cómo probarlo

```bash
git fetch origin
git switch <rama-del-pr>
flutter pub get
flutter analyze
flutter test
flutter run -d windows --dart-define-from-file=config/dev.json
# flutter run -d android --dart-define-from-file=config/dev.json
```

Pasos manuales en la app:

1. <!-- Qué abrir, qué tocar y qué debería verse. -->

## Plataformas verificadas

- [ ] `flutter analyze` y `flutter test` pasan
- [ ] Windows
- [ ] Android

## Notas

<!-- Riesgos, pendientes o decisiones que conviene revisar. -->
