# Установка / Installation — v10.0.1 DEV pre-release

> **Состояние загрузок / Download status (01.01.2027):** новый двуязычный Setup доступен после независимых проверок без обнаружений. Microsoft Security Intelligence показывает No malware detected (Cloud/Client 1.469.70.0), окончательное решение Pending. При предупреждении прекратите установку, обновите базы; не добавляйте исключения. Ручной ZIP и прежний Setup пока отозваны. / The new bilingual Setup is available following independent checks without detections. Microsoft Security Intelligence reports No malware detected (Cloud/Client 1.469.70.0), final determination Pending. If antivirus alerts, stop installation and update definitions; do not add exclusions. Manual ZIP and legacy Setup remain withdrawn.

> **Ограниченный DEV pre-release, не стабильная версия.** Проверенный целевой совместный сценарий Друид/Лютня подтверждает лечение и сохранение HP на Арене, но не полный набор умений: Fog в подходящей дальности, Last Bloom, лечение в обычном бою и его сохранение остаются непроверенными. Разрушение оружия внутри парной атаки пока безопасно отклоняется без мутации, это не рабочая синхронизация разрушения. Разрушение щитов/брони, восстанавливаемые выпавшие вещи, обычное разрушение/поражение и опыт Арены не подтверждены. Физический Radmin на двух компьютерах не проверен. Не используйте непроверенные сценарии в ценных сохранениях.
> **Scoped DEV pre-release, not stable.** Targeted native wounded Druid/Lute Arena support and HP persistence are verified, not the complete ability set: ranged-opportunity Fog, passive Last Bloom and ordinary wounded persistence remain unverified. A true paired-weapon break is fail-closed without mutation, not supported synchronization. Shield/armor destruction, recoverable drops, ordinary equipment destruction/defeat and Arena XP remain unproven. Physical two-PC Radmin remains unverified. Avoid unverified scenarios in valued saves.


**Экспериментальная версия, не стабильный релиз. Физические два ПК через Radmin VPN ещё требуют проверки.** Setup и ручной ZIP содержат одинаковый авторский мод и его сетевой runtime. Оригинальная игра в архив не входит и не изменяется.

## Требования

- Установленная Battle Brothers GOG 1.5.0.15 (32-битный EXE, Windows x64).
- Интернет для первой автоматической загрузки зависимостей (при их отсутствии).
- При использовании Setup предварительно устанавливать Modern Hooks, Node.js и PowerShell не нужно: он сам проверяет имеющиеся версии или получает точные официальные зависимости. Для ручной установки ссылки ниже.
- [Radmin VPN](https://www.radmin-vpn.com/): обоих игроков подключить к одной приватной сети. Не публикуйте пароль сети.
- Оставьте не менее 30 ГиБ свободного места после установки. Не смешивайте старую V29 и новую V30; сохраняйте отдельные профили.

## Простой вариант: Setup

1. Скачайте [Battle-Brothers-Coop-v10.0.1-Setup.exe](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/releases/download/v10.0.1-pre-release/Battle-Brothers-Coop-v10.0.1-Setup.exe). Закройте игру. Файл с суффиксом `DEV-Radmin-Setup.exe` — старый установщик с ручным выбором зависимостей; для новой установки он не нужен.
2. Запустите Setup. Внизу слева выберите RU или EN, нажмите «Установить» / Install и выберите только папку установленной игры (содержащую `win32` и `data`).
3. Setup автоматически проверит необходимые файлы, подготовит зависимости и отдельную копию игры. Вручную выбирать программы, папку установки или проверять SHA не нужно.
4. Нажмите «Запустить» / Launch (Radmin), затем в игре Co-op (DEV) → Host Game либо Join Game. Одинаковый пакет для обоих; отдельные сборки Host/Guest не нужны. Для сетевого подключения обоим требуется общая приватная сеть Radmin VPN. Radmin устанавливается и настраивается отдельно; Setup не меняет сетевые настройки Windows.

Новая ревизия Setup проверена на реальной изолированной установке: 125 файлов, проверка, восстановление отсутствующего файла, отказ при изменённых/неизвестных файлах и удаление с сохранением профиля. Игровая сборка v10.0.1 и ручной ZIP не изменены.

## Ручная установка

Для ручной установки используйте официальные [Modern Hooks 0.7.0](https://github.com/MSUTeam/Modern-Hooks/releases/tag/0.7.0), [Node.js 24.21.0 x64](https://nodejs.org/download/release/v24.21.0/) и [PowerShell 7.7.0 x64](https://github.com/PowerShell/PowerShell/releases/tag/v7.7.0).

1. Скачайте Battle-Brothers-Coop-v10.0.1-DEV-Radmin-authored-only.zip и распакуйте в отдельную папку, не в оригинальную игру.
2. В архиве: manifest.json, Install.ps1, README.md, payload/game/data/mod_bbcoop_v10.zip и payload/bin/. Не переносите только игровой ZIP: сетевой runtime обязателен.
3. Откройте PowerShell 7 в распакованной папке. В следующем блоке точный внутренний pin уже подставлен для выпуска; его не надо вычислять или скачивать отдельно. Замените только реальные пути к своим файлам.

```powershell
$parent = 'D:\BBCoop\v10.0.1'
$pin = 'C3C59C210F2A1864A1730A9FAA961FB8A310496EC7FAB1CA7A778F18D8EB8147'
New-Item -ItemType Directory -Force -Path $parent
.\Install.ps1 -Action Install -Parent $parent -ManifestSHA256 $pin -Game 'C:\Games\Battle Brothers' -Hooks 'C:\Downloads\mod_modern_hooks-0.7.0.zip' -NodePath 'C:\Program Files\nodejs\node.exe'
.\Install.ps1 -Action Audit -Parent $parent -ManifestSHA256 $pin
.\Install.ps1 -Action Launch -Parent $parent -ManifestSHA256 $pin
```

Установщик выбирает уникальный ID в отдельной копии. Файлы располагаются в <parent>\BBCoop-v10-dev-radmin\bbcoop-role-neutral-startup-test-<id>\game\data\mod_bbcoop_v10.zip и соседнем bin\. Профили и парные сохранения — в отдельном bbcoop-role-neutral-profile-<id>. Не копируйте их вручную поверх оригинальной игры. Repair восстанавливает отсутствующие проверенные файлы, не заменяя неизвестные; Uninstall удаляет только изолированную копию, сохраняя профиль и сейвы. Применяйте те же -Parent и -ManifestSHA256. Ручная сверка SHA256SUMS.txt необязательна.

### 5. Куда устанавливаются файлы

Путь `<base> = <parent>\BBCoop-v10-dev-radmin`. Идентификатор `<id>` создаёт установщик; самостоятельно его не придумывайте.

| Содержимое | Назначение после установки |
|---|---|
| `payload/game/data/mod_bbcoop_v10.zip` | `<base>\bbcoop-role-neutral-startup-test-<id>\game\data\mod_bbcoop_v10.zip` |
| `payload/bin/*.exe`, `payload/bin/bb-coop-bridge.dll`, `payload/bin/native-manifest.json` | `<base>\bbcoop-role-neutral-startup-test-<id>\bin\...` |
| `payload/bin/runtime/*`, `payload/bin/profile-template/*` | `bin\runtime\...`, `bin\profile-template\...` указанной отдельной копии |
| Modern Hooks ZIP и локальные файлы игры/DLC | Только из вашей существующей локальной установки в отдельную копию `game\...`; Hooks в `game\data\mod_modern_hooks-0.7.0.zip`. |
| Отдельный профиль и сохранения | `<base>\bbcoop-role-neutral-profile-<id>\profile\Documents\Battle Brothers\` |

### 6. Совместная игра

#### Рекомендуемые настройки первого запуска

- Происхождение (Origin): **«Новый отряд» / A New Company**, не обучающий сценарий Rebuilding a Company.
- Сложность боя (Combat): **Beginner / начальная**; экономика (Economic): **Beginner / начальная**.
- Поздний кризис: **Random / случайный**; Ironman: **выключен**.
- Хост создаёт и сохраняет кампанию первого дня. Гостю не нужно создавать отдельную кампанию или вручную вводить тот же seed: сохранение передаёт хост через меню кооператива.
- Проверка выполнялась на существующем сохранении с этими настройками первого дня; само наступление кризиса, выбор «Без кризиса»/Free Play и другие происхождения отдельно не подтверждены.

После установки обеих копий: Radmin → одна приватная сеть у обоих → **Launch DEV (Radmin)** → у хоста новая кампания и сохранение → главное меню → **Co-op (DEV) → Host Game**; у гостя **Co-op (DEV) → Join Game**; хост подтверждает гостя и выбирает **Send save**. Ручной ввод IP не нужен. Если подключение не проходит, не отключайте защиту Windows; сохраните сообщение и журналы обоих клиентов. Физические два ПК ещё не подтверждены.

На обоих ПК используйте одинаковый выпуск и зависимости. Запустите изолированную копию. Подключитесь к одной доверенной приватной сети Radmin, если проверяете физический DEV Radmin маршрут; на каждом ПК допускается ровно один проверенный адаптер Radmin. Это не универсальный LAN-режим.

Один игрок создаёт обычную кампанию и сохраняется в отдельном профиле, возвращается в главное меню и выбирает **Co-op (DEV) → Host Game**. Второй выбирает **Co-op (DEV) → Join Game**. Хост подтверждает известного игрока и выбирает **Send save**. Не передавайте вручную чужие пароли, токены или файлы маркеров. Роли не зашиты в установщик. Если обнаружение сети не работает, не отключайте защиту Windows и не отказывайтесь от проверки подлинности.

**Новые перки:** Отравитель (Poisoner, ряд 2) и Ошеломитель (Poisoned Prey, ряд 3) входят в v10.0.1. Они регистрируются в обычном древе после подключения обоих клиентов и готовности кооперативной сессии (READY). В первоначальной одиночной кампании до подключения они скрыты. После подключения откройте древо заново у обычного бойца (не друида).

### 7. Ремонт, удаление, сохранения

```powershell
& $pwsh -NoLogo -NoProfile -File "$pkg\Install.ps1" -Action Audit -Parent $parent -ManifestSHA256 $pin
& $pwsh -NoLogo -NoProfile -File "$pkg\Install.ps1" -Action Repair -Parent $parent -ManifestSHA256 $pin
& $pwsh -NoLogo -NoProfile -File "$pkg\Install.ps1" -Action Uninstall -Parent $parent -ManifestSHA256 $pin
```

Repair предназначен только для проверяемых файлов мода. Audit и Uninstall отказывают при неизвестных или изменённых файлах. Обычное удаление сохраняет отдельный профиль и сохранения. Перед удалением сделайте резервную копию нужных сейвов. Не удаляйте оригинальный каталог игры.

## English

**Recommended first-session settings:** choose the **A New Company** origin (not the tutorial), Combat and Economic difficulty **Beginner**, late-game crisis **Random**, and **Ironman off**. The host saves on day one and sends that save; the guest does not need to create a separate campaign or enter the same seed. These are the settings of the existing day-one save verified in local two-client tests; the late-game crisis itself, No Crisis/Free Play and other origins have not been verified. On both PCs use the same release and private Radmin network, choose Launch DEV (Radmin), then Host Game / Join Game, approve the known guest and Send save. No manual IP is required. Physical two-PC Radmin remains unverified.

**New perks:** Poisoner (tier 2) and Poisoned Prey (tier 3) are included in v10.0.1. They appear in the ordinary perk tree once the co-op session reaches READY, not in the initial solo campaign. Reopen the perk tree of a normal non-Druid mercenary after connecting.

**Experimental DEV pre-release, not stable; physical two-PC Radmin remains unverified.** Requires installed Battle Brothers GOG 1.5.0.15 (32-bit game EXE), Windows x64, Modern Hooks 0.7.0, Node.js 24.21.0, PowerShell 7.7.0 and Radmin VPN (official links above). No original game or DLC is bundled or overwritten. Leave a 30 GiB free-space reserve.

Setup is recommended: download `Battle-Brothers-Coop-v10.0.1-Setup.exe`, select EN or RU at the bottom-left, click Install and select only the installed Battle Brothers folder (containing `win32` and `data`). Setup automatically verifies or downloads pinned Modern Hooks, Node.js and PowerShell, prepares a separate managed copy and enables Launch; internet is required for the first download if prerequisites are missing. Radmin VPN and the private network are managed separately. Alternatively extract the authored-only ZIP into its own folder and follow the manual commands above in PowerShell 7, changing paths only. The internal pin is prefilled; manual checksum checking is optional. Installed mod ZIP: <parent>\BBCoop-v10-dev-radmin\bbcoop-role-neutral-startup-test-<id>\game\data\mod_bbcoop_v10.zip; the matching runtime is in bin\ and the profile is a separate sibling directory. The mod ZIP alone is insufficient for co-op. Host and Join are selected in-game from the same package, not role-specific installers. Audit, Repair and Uninstall use the same parent and pin; the isolated profile is preserved.
