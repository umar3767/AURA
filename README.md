<!--
SPDX-FileCopyrightText: 2019-Present Christian Kußowski
SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
SPDX-License-Identifier: AGPL-3.0-or-later
-->

<div align="center">

<img src="assets/logo/img/logo_standalone.png" width="112" alt="AURA logo">

# A U R A

**Общение без лишнего шума.**

Мессенджер на открытом протоколе Matrix с минималистичным интерфейсом Spatial.

[![Android](https://img.shields.io/badge/Android-ARM64-315F9D?style=flat-square)](https://github.com/umar3767/AURA/releases/latest)
[![Version](https://img.shields.io/badge/Version-2.12.0%20%283586%29-526378?style=flat-square)](https://github.com/umar3767/AURA/releases/latest)
[![License](https://img.shields.io/badge/License-AGPL--3.0-526378?style=flat-square)](LICENSE)

### [Скачать AURA.apk](https://github.com/umar3767/AURA/releases/latest/download/AURA.apk)

[Все сведения о сборке](docs/RELEASE.md) · [Конфиденциальность](PRIVACY.md) · [Исходный код](lib/)

</div>

---

## AURA

Чистая типографика, мягкие полупрозрачные поверхности, спокойные цвета и естественные переходы. Интерфейс объединяет переписки, звонки, контакты и настройки, сохраняя привычные возможности Matrix.

### Интерфейс

<p align="center">
  <img src="test/metadata/en/images/phoneScreenshots/light_chat_list_page.png" alt="AURA — светлая тема" width="290">
  <img src="test/metadata/en/images/phoneScreenshots/dark_chat_list_page.png" alt="AURA — тёмная тема" width="290">
</p>

<p align="center"><sub>Светлая и тёмная темы · снимки Flutter с тестовыми данными.</sub></p>

<p align="center"><img src="docs/screenshots/activity.webp" alt="Live Activity: присутствие и набор текста" width="720"></p>

## Возможности

| Общение | Интерфейс и приватность |
| --- | --- |
| Личные переписки и группы | Светлая и тёмная темы Spatial |
| Фото, файлы и голосовые сообщения | Плавная навигация и микровзаимодействия |
| Аудио- и видеозвонки при поддержке сервера | Нативные статусы Matrix и индикатор набора |
| Уведомления при поддержке конфигурации | Сквозное шифрование поддерживаемых комнат |
| Совместимость с Matrix | Поддержка уменьшенного движения |

Функции звонков, уведомлений и присутствия зависят от клиента и выбранного сервера. Показ текста до отправки (Live Typing) и удалённый статус записи голосового пока отключены: безопасный способ передачи ещё не подтверждён. Обычный статус «печатает…» доступен.

## Установка

1. Откройте [последний выпуск](https://github.com/umar3767/AURA/releases/latest) и скачайте `AURA.apk`.
2. Установите APK на Android-устройство ARM64. При необходимости разрешите установку из выбранного источника.
3. Войдите в существующий аккаунт Matrix или используйте доступную регистрацию AURA по приглашению.

Если предыдущая установленная сборка имеет ту же подпись, обновляйте её поверх существующей, не удаляя данные. Перед сменой устройства сохраните ключ восстановления.

## Разработка

AURA написана на Flutter и использует Matrix SDK. Исходники, тесты, ресурсы платформ, конфигурация и серверные файлы сохранены. Инструкции: [сборка и сопровождение](docs/DEVELOPMENT.md).

## О проекте

AURA — независимая модификация [FluffyChat](https://github.com/krille-chan/fluffychat), распространяемая на условиях [AGPL-3.0-or-later](LICENSE). Благодарности Christian Kußowski, участникам FluffyChat, Fabiyamada, переводчикам, тестировщикам, MTRNord, Sorunome, Advocatux и Matrix Foundation. Авторские уведомления и лицензии сторонних компонентов сохранены. AURA не является официальным приложением Matrix или FluffyChat.

<div align="center">

**AURA** · Made for meaningful conversations.

</div>
