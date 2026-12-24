# Калькулятор монтажа — iOS-приложение (iPhone)

Тот же калькулятор, что и в Android-версии: `index.html` из `KalkulyatorMontazha` положен в `KalkulyatorMontazha/assets/index.html` **без изменений** (цены, логика, разметка — 1:1). iOS-часть — тонкая обёртка на SwiftUI + WKWebView, полностью офлайн, без интернет-разрешений.

- **Bundle ID:** `ru.montazh.calc` (тот же, что в Android)
- **Название на экране:** «Калькулятор монтажа»
- **Версия:** 1.0 (build 1)
- **Минимальная iOS:** 15.0, только iPhone, портретная ориентация
- **Зависимости:** нет (только системные SwiftUI, WebKit, UIKit)
- **Иконка:** `Assets.xcassets/AppIcon` (все размеры, нарисована по мотивам Android-иконки)

## Как это работает

`ContentView.swift` показывает локальный `assets/index.html` в `WKWebView`. Чтобы не менять HTML, в страницу на старте (`atDocumentStart`) инжектируется JS-мост с тем же именем, что в Android-версии:

```js
window.AndroidBridge = {
  saveCsv(name, content) -> window.webkit.messageHandlers.saveCsv.postMessage({name, content}),
  printPage()            -> window.webkit.messageHandlers.printPage.postMessage('')
}
```

Поэтому существующие в `index.html` проверки `window.AndroidBridge && window.AndroidBridge.saveCsv / printPage` работают без правок страницы:

| Кнопка в калькуляторе | Что происходит на iPhone |
|---|---|
| **Печать / PDF** | `UIPrintInteractionController` с `webView.viewPrintFormatter()` — системный диалог печати iOS: принтер AirPrint или «Сохранить в PDF» (файл можно отправить в «Файлы», почту, мессенджер) |
| **Скачать расчёт (CSV)** | CSV (`raschet_montazhnyh_rabot.csv`, UTF-8 с BOM, `;`) пишется во временную папку и открывается системный лист «Поделиться»: «Сохранить в Файлы», почта, Telegram/WhatsApp и т.д. |
| **Очистить расчёт** | работает как в браузере (штатный `confirm()` в WKWebView поддерживается) |
| Расчёт, цены, надбавка/скидка, поля КП | без изменений, автосохранение в `localStorage` |

## Сборка и установка

> Внимание: собрать и проверить IPA можно только на macOS (Xcode) — на Windows/Linux iOS-приложения не собираются. В этом чате я собрал проект и проверил HTML/структуру, но сам IPA не компилировал.

### Вариант А. Mac + Xcode (рекомендую, ~15 минут)

1. Нужен Mac с Xcode 15 или новее (бесплатно из App Store).
2. Открыть `KalkulyatorMontazha.xcodeproj` (двойной клик или `open KalkulyatorMontazha.xcodeproj`).
3. Слева выбрать проект **KalkulyatorMontazha → Tabs & Capabilities → Signing**:
   - включить **Automatically manage signing**;
   - **Team**: выбрать свой Apple ID (бесплатный «Personal Team» подходит: Xcode → Settings → Accounts → добавить Apple ID);
   - при необходимости сменить **Bundle Identifier** (например, `ru.montazh.calc` → `ru.вашеимя.calc`), если Xcode скажет, что идентификатор занят.
4. Подключить iPhone кабелем, разблокировать, на телефоне нажать «Доверять этому компьютеру». В Xcode сверху выбрать iPhone в списке устройств.
5. Нажать **▶ Run** (⌘R). На телефоне при первом запуске: Настройки → Основные → VPN и управление устройством → разработчик → «Доверять».
6. Приложение «Калькулятор монтажа» появится на домашнем экране.

Ограничения бесплатного Apple ID: приложение работает 7 дней, затем нужно снова запустить из Xcode (данные в приложении сохраняются). С платным Apple Developer Program ($99/год): 1 год, TestFlight, App Store.

### Вариант Б. GitHub Actions → готовая сборка `.ipa` (без Mac)

В проекте есть workflow `.github/workflows/build-ipa.yml`. Он собирает **неподписанный** `KalkulyatorMontazha-unsigned.ipa` на `macos-15`:

1. Создать репозиторий на github.com и загрузить **содержимое** папки `KalkulyatorMontazha-iOS` в корень (чтобы `KalkulyatorMontazha.xcodeproj` и `.github` были в корне).
2. Вкладка **Actions** → «Build iOS IPA (unsigned)» → дождаться зелёной галочки.
3. Открыть запуск → внизу **Artifacts** → скачать `kalkulyator-montazha-ipa` → распаковать → `KalkulyatorMontazha-unsigned.ipa`.

Неподписанный IPA нельзя просто «закинуть» на iPhone как APK на Android — iOS требует подписи. Варианты установки:
- **Sideloadly / AltStore / SideStore** (Windows/Mac) — переподписывают IPA вашим Apple ID (бесплатным или платным), устанавливают по кабелю или по Wi-Fi;
- либо собрать подписанную версию в Xcode (вариант А).

## Структура

```
KalkulyatorMontazha-iOS/
├─ KalkulyatorMontazha.xcodeproj/
│  ├─ project.pbxproj                     ← Xcode-проект (target KalkulyatorMontazha)
│  └─ xcshareddata/xcschemes/KalkulyatorMontazha.xcscheme
├─ KalkulyatorMontazha/
│  ├─ MontazhApp.swift                    ← @main SwiftUI App
│  ├─ ContentView.swift                   ← WKWebView + JS-мост (печать, CSV)
│  ├─ Info.plist                          ← имя, портрет, версия, scene manifest
│  ├─ assets/index.html                   ← калькулятор (1:1 из Android-версии)
│  └─ Assets.xcassets/AppIcon.appiconset/ ← иконки 20…1024 px + Contents.json
├─ .github/workflows/build-ipa.yml        ← сборка unsigned IPA на GitHub Actions
└─ README.md                              ← этот файл
```

## Как обновить цены или калькулятор

Заменить `KalkulyatorMontazha/assets/index.html` (например, скопировать из Android-проекта `app/src/main/assets/index.html`) и пересобрать. При изменении версии поднять `CURRENT_PROJECT_VERSION` (и `MARKETING_VERSION`) в `project.pbxproj` (target → build settings) или в Xcode.

## Отличия от Android-версии

- CSV вместо папки `Загрузки/Калькулятор/` сохраняется через системный лист «Поделиться» → «Сохранить в Файлы» (iOS не даёт приложению писать в общую папку загрузок без разрешения; это штатный способ для iOS).
- Печать — через системный диалог AirPrint / «Сохранить в PDF» (`UIPrintInteractionController`).
- Кнопка «Установить приложение» (PWA) в приложении не появляется: она показывается только по событию `beforeinstallprompt`, которое в WKWebView не возникает (как и в Android-версии).
- Иконка растровая (в iOS нет векторных иконок приложений) — сгенерирована по мотивам `ic_launcher.xml`.
