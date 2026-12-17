<!--
SPDX-FileCopyrightText: 2019-Present Christian Kußowski
SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
SPDX-License-Identifier: AGPL-3.0-or-later
-->

# Сборка и сопровождение AURA

## Android

Используйте версию Flutter из `.fvmrc` (3.50.3 для текущего выпуска), Java 21, Android SDK (API 37.0) и Rust. Версии Dart-зависимостей закреплены в pubspec.lock.

```sh
git clone https://github.com/umar3767/AURA.git
cd AURA
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
flutter run
```

Для релизной сборки используйте существующий workflow [AURA Android test APK](../.github/workflows/aura-android.yml). Он настраивает закреплённый SDK, проверяет регистрацию и серверный bootstrap, собирает ARM64 и проверяет сертификат, application ID, нативные библиотеки и APK. Не меняйте пакет `im.aura.messenger` или ключ подписи. Секреты подписи хранятся в GitHub Actions, не в Git. При следующем выпуске увеличьте versionCode.

Локальная релизная сборка требует корректной собственной настройки подписания:

```sh
flutter build apk --release --target-platform android-arm64
```

## Организация исходников

- `lib/` — приложение Flutter, Matrix, Spatial, локализация.
- `assets/` — ресурсы и логотип.
- `android/` и остальные каталоги платформ — конфигурация сборки.
- `test/`, `integration_test/` — проверки и эталонные изображения.
- `server/` — конфигурация собственного Matrix-сервера; не удалять и не перезапускать без необходимости.
- `scripts/` — инструменты сборки, проверки подписи и генерации ресурсов.

Исходные проектные материалы сохранены в Git-истории. Для Web/desktop и интеграционных тестов используйте соответствующие scripts и [документацию upstream](https://github.com/krille-chan/fluffychat). Публичный APK текущего выпуска предназначен для Android ARM64; другие платформы отдельно не проверены.

## Сервер и безопасность

[Документация сервера](../server/README.md) · [Railway](../server/railway/README.md).

Не публикуйте ключи, токены приглашений, БД, переписки, пароли или резервные копии. Сохраните постоянный домен и том данных существующего сервера. Регистрация и функции MatrixRTC/push зависят от серверной конфигурации. Не включайте экспериментальные Live-сигналы без исправления и проверки безопасной передачи. 
