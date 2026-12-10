# Krispy — Apex Legends RP Tracker

Нативные приложения для iPhone и Android. Отдельной веб-версии нет. Krispy показывает текущий ранг и RP, цель следующего звания, локальный график RP и ротацию Apex Legends: рейтинг, пабы, джокер.

## iPhone 11, iOS 26.3.1

1. На **Mac** установи Xcode 26 с поддержкой iOS 26.3.1 и XcodeGen (`brew install xcodegen`).
2. Склонируй проект и открой его:

   ```sh
   git clone https://github.com/kinkyWonder/apex-ios.git
   cd apex-ios/ios
   xcodegen generate
   open Krispy.xcodeproj
   ```

3. В Xcode → **Settings → Accounts** добавь свой Apple Account. В **Signing & Capabilities** выбери одну и ту же команду разработчика для приложения и расширения виджетов. Нужна команда, которая может зарегистрировать **App Groups**: личная бесплатная Team может не предоставлять эту возможность. Если стандартные идентификаторы заняты, поменяй `KRISPY_BUNDLE_ID` и `KRISPY_APP_GROUP` в `project.yml` и перегенерируй проект. Зарегистрируй одну группу для приложения и `KrispyWidgets`; оба targets должны быть подписаны той же командой.
4. Подключи iPhone кабелем, разблокируй, подтверди доверие к Mac и выбери телефон в Xcode. Включи **Настройки → Конфиденциальность и безопасность → Режим разработчика**, если система попросит. Запусти схему **Krispy** кнопкой ▶.
5. В приложении введи числовой Apex UID и ключ Apex Legends Status. Не отправляй ключ в Issues и не добавляй в GitHub Secrets: приложение хранит его на телефоне. После первой загрузки зажми экран «Домой» → **Изменить → Добавить виджет → Krispy**. Добавь широкую карточку ранга и две маленькие: график RP и карту. Тему, язык, режим карты и желаемый интервал выбирай в приложении.

### Если у тебя только Windows

[GitHub Actions](https://github.com/kinkyWonder/apex-ios/actions) собирает iOS на облачном Mac. Артефакт без подписи **нельзя просто открыть на iPhone**.

- Вариант без платной команды: [AltStore Classic для Windows](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows). Импортируй распакованный `.ipa` в AltStore, не удаляй расширение виджетов и обновляй подпись раз в семь дней. Переподпись Krispy этим способом не проверена: если AltStore изменит App Group или общий Keychain, виджеты могут не увидеть сохранённый профиль.
- Для полноценного распространения можно настроить подпись приложения и расширения в GitHub Actions и отправить сборку в [TestFlight](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/). Нужна команда Apple Developer Program с App Groups.

Apple: [запуск на физическом устройстве](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices), [режим разработчика](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device), [App Groups](https://developer.apple.com/documentation/xcode/configuring-app-groups).

## Android

Скачай Android APK из последней успешной сборки в [Actions](https://github.com/kinkyWonder/apex-ios/actions). Распакуй скачанный ZIP, открой APK на телефоне и разреши Android установку для этого источника, если система попросит. Это тестовая сборка, не Google Play. Для локальной сборки открой папку `android` в актуальной Android Studio, установи SDK Platform 37, Build Tools 36.0.0 и JDK 17. Выходной файл Android Studio: `android/app/build/outputs/apk/debug/app-debug.apk`. На Linux можно также выполнить `bash android/build-debug-linux.sh`: этот скрипт собирает и проверяет подписанный APK, при отсутствии SDK загружает инструменты Google и проверяет SHA-256. Для обновления поверх старой установки нужно подписывать обе сборки одним ключом.

## Что зависит от платформы и источника данных

- Настройка частоты виджета задаёт желаемый интервал. iOS/Android управляют фоновым обновлением и могут вызвать обновление позже. Обратный отсчёт на iOS отображается системным таймером до известной границы карты.
- Прозрачный режим домашнего экрана iOS использует системное стекло. В этом режиме iOS может менять цвета; для полноцветных иконок и снимков выбери обычный вид.
- История RP строится по снимкам рейтинга, а не по матчам; начинается с первого обновления на устройстве. После смены сплита нельзя считать сброс обычной потерей RP.
- Дата конца сплита берётся из действующего окна `rankedSeasonMeta` от ALS. Если данных нет или дата изменилась, можно указать её вручную в настройках. Приложение не выводит точную дату из средней длительности сезона или по расписанию карт.
- Скриншоты карт загружаются с [официальной страницы EA](https://www.ea.com/games/apex-legends/apex-legends/maps-hub); иконки рангов — из [Apex Legends Status](https://apexlegendsstatus.com/game-stats/ranked-distribution) и поля `rankImg`. Исходные ассеты EA/Respawn не распространяются в репозитории.
- [Data provided by Apex Legends Status](https://apexlegendsstatus.com). Фанатский проект, не связан с EA/Respawn.
