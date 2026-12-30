# Установка / Installation — v10 DEV Preview

[Русский](#русский) · [English](#english) · [Главная / Home](README.md)

## Русский

### 1. Требования на каждом ПК

- Лицензионная (или нет) Battle Brothers **GOG 1.5.0.15 с 32-битным игровым EXE (требуется Windows x64 для указанных x64-версий Node/PowerShell)** с совместимым комплектом локально установленных DLC. Для арены нужен соответствующий контент игры; мод не предоставляет DLC. Не используйте другую версию игры, если проверка совместимости её не принимает.
- [Modern Hooks 0.7.0](https://github.com/MSUTeam/Modern-Hooks/releases/tag/0.7.0): файл `mod_modern_hooks-0.7.0.zip`.
- [Node.js 24.21.0 x64](https://nodejs.org/download/release/v24.21.0/) и [PowerShell 7.7.0 x64](https://github.com/PowerShell/PowerShell/releases/tag/v7.7.0). Установщик проверяет точные проверенные версии/подписи/хэши. Не обходите проверки и не отключайте защиту Windows.
- Для явного экспериментального сетевого режима: [Radmin VPN](https://www.radmin-vpn.com/), одна доверенная приватная сеть, создаваемая пользователями на обоих ПК. Необходим ровно один проверенный Radmin-адаптер с подходящим маршрутом на каждом ПК. Физические два ПК ещё не подтверждены; произвольная LAN не поддерживается этой предварительной схемой.
- Оставьте минимум 30 ГиБ свободного пространства после установки.

Мод не содержит оригинальный EXE игры, DLC, игровые ресурсы или установщики зависимостей. Он создаёт отдельную проверяемую копию на основе локальных файлов вашей игры. Не редактирует исходную игру и не трогает её сохранения. Сам не устанавливает VPN, не меняет брандмауэр или IP и не скачивает зависимости.

### 2. Скачивание

С [Releases](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/releases) скачайте Setup (рекомендуемый вариант) **или** ручной authored-only ZIP. Автоматический Source code (zip) не подходит. Никаких ручных проверок SHA для обычной установки через Setup не требуется: установщик сам проверяет содержимое пакета и совместимость файлов. Setup без цифровой подписи; скачивайте его только из официального репозитория проекта.

При желании можно дополнительно сверить контрольную сумму скачанного файла с `SHA256SUMS.txt`. Это необязательная проверка; при несовпадении файл не запускайте.

Обе изолированные установки V29 прошли проверку 124 файлов, восстановление одного проверяемого файла и удаление с сохранением профилей. Для Setup проверялся код установки и встроенный архив без графических диалогов; запуск через GUI не подтверждён.

### 3. Вариант A: Setup

1. Запустите проверенный Setup вручную. Укажите путь к существующей оригинальной игре, ZIP Modern Hooks, официальный Node и пустой родительский каталог для отдельной установки (например, `D:\Games\BBCoop-v10`).
2. Выберите **Install DEV** и затем **Verify files**. При отказе сохраните точное сообщение; не исправляйте исходные файлы или служебные маркеры вручную.
3. После аудита закройте другие окна Battle Brothers и нажмите **Launch DEV (Radmin)**.

### 4. Вариант B: ручная установка без Setup.exe

1. Распакуйте authored-only ZIP в свежую папку, например `D:\Downloads\BBCoop-v10-manual`. В ней находятся `manifest.json`, `Install.ps1`, `README.md`, `payload\`.
2. Создайте отдельный пустой родительский каталог (например, `D:\Games\BBCoop-v10`). Он должен быть независим от исходной игры, Documents и распакованного архива.
3. В официальном PowerShell 7 от своего имени скопируйте готовые команды ниже и измените только **пути**. Значение `$pin` уже заполнено для этого выпуска; установщик использует его для автоматической проверки манифеста. Не заменяйте его произвольным значением.

```powershell
$pwsh = 'C:\Program Files\PowerShell\7\pwsh.exe'
$pkg = 'D:\Downloads\BBCoop-v10-manual'
$parent = 'D:\Games\BBCoop-v10'
$game = 'D:\Games\Battle Brothers'
$hooks = 'D:\Downloads\mod_modern_hooks-0.7.0.zip'
$node = 'C:\Program Files\nodejs\node.exe'
$pin = 'B965BF0DD13934969C8512D108EF75B8DCF79759C6A90EECB496EA37B4E79015'
& $pwsh -NoLogo -NoProfile -File "$pkg\Install.ps1" -Action Install -Parent $parent -ManifestSHA256 $pin -Game $game -Hooks $hooks -NodePath $node
& $pwsh -NoLogo -NoProfile -File "$pkg\Install.ps1" -Action Audit -Parent $parent -ManifestSHA256 $pin
& $pwsh -NoLogo -NoProfile -File "$pkg\Install.ps1" -Action Launch -Parent $parent -ManifestSHA256 $pin
```

Запускайте последовательно: Install, успешный Audit, затем Launch. **Не переносите только внутренний ZIP в оригинальную игру**: необходим сетевой компонент со всем проверяемым окружением.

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

На обоих ПК используйте одинаковый выпуск и зависимости. Запустите изолированную копию. Подключитесь к одной доверенной приватной сети Radmin, если проверяете физический DEV Radmin маршрут; на каждом ПК допускается ровно один проверенный адаптер Radmin. Это не универсальный LAN-режим.

Один игрок создаёт обычную кампанию и сохраняется в отдельном профиле, возвращается в главное меню и выбирает **Co-op (DEV) → Host Game**. Второй выбирает **Co-op (DEV) → Join Game**. Хост подтверждает известного игрока и выбирает **Send save**. Не передавайте вручную чужие пароли, токены или файлы маркеров. Роли не зашиты в установщик. Если обнаружение сети не работает, не отключайте защиту Windows и не отказывайтесь от проверки подлинности.

### 7. Ремонт, удаление, сохранения

```powershell
& $pwsh -NoLogo -NoProfile -File "$pkg\Install.ps1" -Action Audit -Parent $parent -ManifestSHA256 $pin
& $pwsh -NoLogo -NoProfile -File "$pkg\Install.ps1" -Action Repair -Parent $parent -ManifestSHA256 $pin
& $pwsh -NoLogo -NoProfile -File "$pkg\Install.ps1" -Action Uninstall -Parent $parent -ManifestSHA256 $pin
```

Repair предназначен только для проверяемых файлов мода. Audit и Uninstall отказывают при неизвестных или изменённых файлах. Обычное удаление сохраняет отдельный профиль и сохранения. Перед удалением сделайте резервную копию нужных сейвов. Не удаляйте оригинальный каталог игры.

## English

Both PCs require a legally owned GOG Battle Brothers 1.5.0.15 installation with its 32-bit executable (64-bit Windows for the pinned x64 Node/PowerShell tools) with matching locally owned DLC, [Modern Hooks 0.7.0](https://github.com/MSUTeam/Modern-Hooks/releases/tag/0.7.0), [Node.js 24.21.0 x64](https://nodejs.org/download/release/v24.21.0/), [PowerShell 7.7.0 x64](https://github.com/PowerShell/PowerShell/releases/tag/v7.7.0), and [Radmin VPN](https://www.radmin-vpn.com/) for the explicit experimental Radmin-only route. Each PC needs exactly one verified Radmin adapter. This does not imply generic LAN support. Keep at least 30 GiB free after installation. No game files/dependencies are bundled, no automatic downloads, no VPN or firewall modifications.

1. Choose Setup (recommended) OR the authored-only ZIP from the same [release](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/releases). No manual SHA check is required for normal Setup installation; it verifies package contents and file compatibility automatically. Download the unsigned Setup only from the official project repository. Optional download checksums are provided in SHA256SUMS.txt; do not run a file with a mismatching checksum. GitHub's automatic source archive is not the package.
Both V29 isolated installs passed exact 124-file audit, targeted repair and removal while preserving profiles. The Setup installation code and embedded package were exercised without GUI; GUI launch remains unverified.
2. **Setup:** run the verified unsigned Setup manually, select your original game, Modern Hooks ZIP, official Node executable, and a separate empty parent directory. Install DEV, Verify files, and then Launch DEV (Radmin).
3. **Manual:** extract the authored ZIP into a fresh package directory and create another separate empty parent directory. Copy the PowerShell commands above and change only your local paths. The manifest pin is already filled in for this release; the installer uses it automatically. Install, Audit, then Launch. Do not bypass verification and do not copy the inner mod ZIP alone into the original game.
4. File layout is in the destination table above. The installer copies the owned base game locally into an isolated copy, places the authored mod and network bridge there, and uses a separate Documents profile.
5. One player creates and saves an ordinary campaign in that separate profile, returns to the main menu, selects Co-op (DEV) → Host Game. The other chooses Join Game. Confirm the known peer and select Send save. Either client can host. Physical two-PC Radmin is unverified; generic LAN is not guaranteed.
6. Audit/Repair/Uninstall use the exact commands above. Unknown or modified files are refused; uninstall preserves the separate profile and saves. Do not disable Windows security. Report the exact refusal if it occurs.

[Home](README.md) · [Roadmap](ROADMAP.md)
