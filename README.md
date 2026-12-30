# Battle Brothers Co-op v10 — DEV Preview

[Русский](#русский) · [English](#english) · [Установка / Installation](SETUP.md) · [Дорожная карта / Roadmap](ROADMAP.md)

> Предварительная версия для тестирования / Experimental preview. Не стабильный релиз / Not a stable release.

## Русский

Battle Brothers Co-op — неофициальный мод для игры вдвоём в одной кампании с отдельными отрядами и кошельками. Целевая версия — лицензионная **Battle Brothers GOG 1.5.0.15 с 32-битным игровым EXE (Windows x64 для прилагаемых требований Node/PowerShell)**. Проект не распространяет игру, её оригинальный EXE, DLC или ресурсы. Мод и его сетевой компонент устанавливаются в отдельную проверяемую копию на основе ваших локальных файлов игры; оригинальная установка и сохранения не перезаписываются.

### Что подтверждено на V29

Проверки ниже выполнены в настоящей игре на двух изолированных локальных клиентах одного ПК, а не только на моделях.

- Оба клиента способны создавать игру и подключаться: проверены обе перестановки ролей, загрузка одного мира, штатный выход и возврат в главное меню.
- Обычный бой: гость начал сражение, хост присоединился позже. Оба управляли своими бойцами, завершили бой победой и вернулись на карту. Награда 60 крон разделилась по 30 каждому; каждый получил отдельный реальный трофей. Опыт шести участников и экипировка после штатного пополнения боеприпасов зафиксированы, оба файла парного сохранения записаны. После полного перезапуска точная пара была загружена; все шесть бойцов, их опыт и снаряжение совпали с послебоевым снимком.
- Арена: четыре совместных победы, три обычных боя в первый день, отказ в четвёртом в тот же день и новая победа после сброса лимита на следующий день. Обоим начислены выплаты, подтверждён выход на карту и из игровой сессии.

**Не путайте эти проверки с подтверждением работы на двух физических ПК.** Предусмотрен явно запускаемый пользователем экспериментальный маршрут Radmin VPN, который требует ровно один проверенный адаптер Radmin. Физическое соединение не проверено; произвольная LAN-сеть не гарантируется. Дополнительные перки и изменённый «Одинокий волк», полноценная ветка друида (призыв, боевые эффекты и арена), активные парные удары и смена оружия через соответствующий новый механизм недоступны: их производственные допуски выключены. Некоторые эффекты друида и лютни ранее проходили целевые проверки; это не полный цикл на V29. Полное оружейное покрытие, кризисы, контракты, спутники, события, биомы и варианты боевых исходов не заявляются проверенными. PvP не поддерживается.

### Скачать и установить

Используйте [раздел Releases](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/releases). Для одного выпуска предусмотрены два варианта с одинаковым модом:

- `Battle-Brothers-Coop-v10-DEV-Radmin-Setup.exe` — установщик (без цифровой подписи).
- `Battle-Brothers-Coop-v10-DEV-Radmin-authored-only.zip` — ZIP для ручной установки через прилагаемый сценарий.
- `SHA256SUMS.txt` — проверка скачанных файлов.

Встроенный пакет Setup и ручной ZIP идентичны; обе изолированные установки прошли проверку 124 файлов (44 файла мода, 80 из локальной игры), восстановление проверяемого файла и удаление с сохранением профилей. Код установки Setup проверен без графического интерфейса; запуск через графический Setup и физический Radmin ещё не подтверждены.

Автоматический архив GitHub «Source code (zip)» не является установщиком. НЕ копируйте один внутренний ZIP поверх своей оригинальной игры. Пошаговая [инструкция установки](SETUP.md) описывает обе процедуры и расположение файлов.

Отдельно потребуются официальные [Modern Hooks 0.7.0](https://github.com/MSUTeam/Modern-Hooks/releases/tag/0.7.0), [Node.js 24.21.0 x64](https://nodejs.org/download/release/v24.21.0/), [PowerShell 7.7.0 x64](https://github.com/PowerShell/PowerShell/releases/tag/v7.7.0) и для явной сетевой проверки [Radmin VPN](https://www.radmin-vpn.com/). Пакет не устанавливает их сам и не меняет сетевые настройки Windows.

### Отчёт об ошибке

Укажите точную версию игры и мода, режим Host/Guest, действие, результат, повторяемость и при возможности журналы обоих клиентов. Не отправляйте пароли VPN, закрытые сетевые токены, персональные данные или файлы лицензии.

## English

Battle Brothers Co-op is an unofficial two-player campaign add-on with independent companies and wallets. Target: legally owned **Battle Brothers GOG 1.5.0.15 with the 32-bit game executable (64-bit Windows for the pinned Node/PowerShell prerequisites)**. This is not a game distribution. No original executable, DLC, or game assets are bundled. Installation builds a separate verified copy from the user's local game, leaving original files and saves untouched.

### Verified in V29

These are real in-game tests on two isolated local clients on one PC, not merely model tests.

- Either installed client hosted or joined; both role orientations loaded the same world and returned to the stock main menu.
- Ordinary campaign battle: the guest initiated combat and the host joined later. Both controlled their own fighters, won and returned to the world map. A 60-crown pool was split 30/30 and each company obtained a distinct real item. The six fighters' XP and post-stock-refill equipment were recorded, and both paired save files were written. After both clients fully restarted, the exact pair was loaded and all six fighters' XP and equipment matched the post-battle snapshot.
- Arena: four joint wins, three on day one, rejection of a fourth same-day bout, and a new victory after the next-day quota reset. Both received payouts and returned to the map and menu.

**These checks do not prove physical two-PC Radmin connectivity.** The explicitly user-operated experimental Radmin VPN route requires exactly one verified Radmin adapter per PC; arbitrary LAN compatibility is not guaranteed. Extra perks and changed Lone Wolf, the full druid branch (summons, dependent combat effects and Arena), active dual-wield attacks and the associated new main-hand exchange are unavailable: their production gates are off. Some druid/lute effects were tested earlier, not a complete native V29 cycle. Full weapon coverage, crises, retinue, contracts, world events, biomes and every combat outcome are not claimed fully verified. PvP is not supported.

### Download and install

Use the [Releases page](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/releases), the matching Setup or authored-only ZIP, and its SHA256SUMS.txt. Setup's embedded package and manual ZIP match byte-for-byte; both isolated installed trees (44 authored and 80 locally sourced files, 124 each) passed installation audit, targeted repair and removal with profiles preserved. Setup's installation code was exercised without GUI; GUI launch and physical Radmin are not established. The automatically generated Source code (zip) is not an installer. Do not copy the inner mod ZIP into your original installation in isolation. Follow the [installation guide](SETUP.md) for both methods and exact destinations.

Dependencies from their official sources: [Modern Hooks 0.7.0](https://github.com/MSUTeam/Modern-Hooks/releases/tag/0.7.0), [Node.js 24.21.0 x64](https://nodejs.org/download/release/v24.21.0/), [PowerShell 7.7.0 x64](https://github.com/PowerShell/PowerShell/releases/tag/v7.7.0), and [Radmin VPN](https://www.radmin-vpn.com/) for the explicit experimental Radmin-only preview. The package does not download prerequisites or change Windows network settings.

When reporting bugs, include the exact versions, host/guest role, action, result and relevant logs from both clients. Do not post passwords, private network tokens, license files or personal data.

[Project roadmap](ROADMAP.md) · [Install guide](SETUP.md) · [Changelog](CHANGELOG.md)
