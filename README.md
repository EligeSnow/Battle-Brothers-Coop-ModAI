# Battle Brothers Co-op ModAI

[Русский: статус по функциям](#русский) · [English: feature status](#english)

Кооператив на двух игроков / Two-player co-op for **Battle Brothers GOG 1.5.0.15 (Windows, x86)**.

## Русский

**[Скачать Setup v9 Preview](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/releases/tag/v9-preview).** «Локально» означает, что сценарий прошли два клиента **на одном ПК**. Это не подтверждение игры через Radmin на двух компьютерах. Строки со статусом «В разработке» ниже описывают локальную тестовую сборку; в опубликованный Setup v9 Preview эти изменения не вошли.

| Функция | Статус | Что сделано / чего не хватает |
| --- | --- | --- |
| Кнопка «Кооператив» | ✅ Локально | Появляется в главном меню тестовой копии при обычном запуске игры. |
| Создать и найти игру | ✅ Локально | Хост создаёт комнату, гость находит её без ручного ввода IP. Проверено на одном ПК. |
| Вход в общий мир | ✅ Локально | Проверена загрузка общего мира с двумя клиентами. |
| Два своих отряда | ✅ Локально | У каждого игрока свой отряд, кошелёк, состояние и экипировка. |
| Движение по глобальной карте | ✅ Локально | Проверено обычным кликом по земле. Напарник отображается на карте. |
| Плавность и зум | ✅ Локально | В v8 добавлено сглаживание движения отряда напарника. Колёсико меняет зум на карте и в бою. |
| Пауза только у хоста | ✅ Локально | Гость не может снять общую паузу в проверенном сценарии. |
| Совместный пошаговый бой | ✅ Локально | Оба клиента подтверждают один исход; игрок управляет своими бойцами. |
| Хоткеи и очередь хода | ✅ Локально | F завершает ход, пробел и Wait Turn откладывают его в проверенных сценариях. |
| Экипировка и арбалет | 🟡 Частично | Есть проверки смены оружия, выстрела и перезарядки. Не все действия с экипировкой покрыты. |
| Гуляющие отряды | 🟡 Частично | В тестовой v9 на карте гостя проверены движущиеся враги, нейтралы и чудовища. Не вся карта и не все типы. |
| Бой во вражеской локации | 🟡 Частично | На ветке v9 подтверждены общий бой в руинах, победа и удаление зачищенной цели. Не все локации. |
| Подкрепление и отдельные бои | 🟡 Частично | Есть локальные прогоны входа с края и двух боёв одновременно. Вход в любой момент не подтверждён. |
| Отступление и зона контроля | 🟡 Частично | Проверены ограниченные сценарии выхода с края и ответного удара при отходе. Нужны остальные варианты. |
| Ctrl-атака гостя на нейтральный отряд | 🧪 В разработке | После согласия обоих открывается один бой. Проверены штатные ходы ИИ, возврат на карту и повторная атака на тот же выживший отряд. Отказ не запускает бой. |
| Боевые кнопки хоста и гостя | 🧪 В разработке | В одном бою с пассивными целями совпали 24 из 166 проверок кнопок и две смены оружия. [Подробности](docs/COOP_COMBAT_VALIDATION_2026-12-19.md). |
| Синхронизация вражеского ИИ | 🧪 В разработке | В большом бою обнаружен рассинхрон. Перенос расчёта на хост ещё не проверен в игре. |
| Отход гостевого отряда | 🧪 В разработке | Трое бойцов гостя вышли через край поля и вернулись на карту без выплаты. У хоста остался тот же бой, и он передал ход следующему бойцу. Отдельным локальным прогоном подтверждён отход обеих компаний. |
| Ctrl-атака против второго игрока (PvP) | ⬜ Впереди | Не работает в текущей сборке; это отдельный сценарий, не то же самое, что атака на нейтралов. |
| Сохранение и продолжение | ✅ Локально | После общего боя оба загрузили свои сохранения. Позиции, здоровье и экипировка восстановились в проверенных сценариях. |
| Личные контракты | 🟡 Частично | В v9 разные задания не мешали друг другу. За один контракт владелец получил 330 крон один раз без перезапуска. |
| Общие контракты | 🟡 Частично | Два локальных клиента приняли один штатный контракт из обычного окна, прошли общий штурм и получили по одной выплате. Другие типы контрактов и тест на двух ПК остаются. |
| Общие трофеи | 🟡 Частично | В одном локальном прогоне после торговли и общего контракта каждый забрал свой тестовый трофей через штатное окно. После перезапуска оба трофея остались на месте без дублей. Другие предметы и разрывы связи ещё проверяются. |
| Общий рынок | 🟡 Частично | В штатном магазине хост и гость купили товары друг друга; после общего боя и перезапуска предметы сохранились у покупателей. В отдельном прогоне сохранился и непроданный лот. Ассортимент ограничен, два физических ПК ещё не проверены. |
| Арена и корабли | 🟡 Частично | Есть ограниченные локальные прогоны арены и мгновенного рейса; остальные особые локации и цепочки событий не проверены. |
| Два физических ПК | ⬜ Впереди | Нужен повтор полного цикла текущей v9 на двух ПК через обычную LAN и Radmin VPN. |
| Setup v9 | 🟡 Preview | Один EXE дал две одинаковые чистые установки на одном ПК. Для финальной версии ещё нужен тест на двух физических ПК. |
| Полная кампания | ⬜ Впереди | Проверить и перенести остальные механики одиночной игры после стабилизации текущих сценариев. |

[План подробнее](ROADMAP.md) · [Ветка v9](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/tree/v9-development) · [Журнал изменений](CHANGELOG.md) · [Сборка и тесты](docs/BUILD.md)

В этой ветке лежат исходники, а не файлы игры или личные сохранения. Для тестов используйте отдельную установку.

## English

**[Download the v9 Preview Setup](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/releases/tag/v9-preview).** “Local test” means the scenario passed with two clients **on one PC**, not two physical computers over Radmin. Rows marked “In development” describe a local test build; these changes are not in the published v9 Preview Setup.

| Feature | Status | What works / what remains |
| --- | --- | --- |
| Co-op menu button | ✅ Local test | Appears in the test copy's main menu when the game is launched normally. |
| Host and find a game | ✅ Local test | The host creates a room and the guest finds it without typing an IP. Verified on one PC. |
| Joining the same world | ✅ Local test | Both clients loaded the same world in a local test. |
| Separate companies | ✅ Local test | Each player has their own company, funds, condition, and equipment. |
| World map movement | ✅ Local test | Both companies moved with normal map clicks. The partner's company appears on the map. |
| Smoother movement and zoom | ✅ Local test | v8 added smoother remote-company movement. Mouse-wheel zoom works on the world and tactical maps. |
| Host-only pause | ✅ Local test | The guest cannot unpause in the tested scenario. |
| Joint turn-based combat | ✅ Local test | Both clients agree on the result; each player controls their own fighters. |
| Hotkeys and turn order | ✅ Local test | F ends the turn; Space and Wait Turn defer it in the tested scenarios. |
| Equipment and crossbows | 🟡 Partial | Weapon swaps, firing, and reloading have been tested. Not all equipment actions are covered. |
| Roaming parties | 🟡 Partial | The v9 test copy showed moving hostile, neutral, and beast parties to the guest. Full coverage is still open. |
| Hostile location battles | 🟡 Partial | v9 verified a joint ruins battle, victory, and the cleared location staying retired. Other locations are still open. |
| Reinforcements and separate battles | 🟡 Partial | Local trials covered edge deployment and two simultaneous battles. Joining at any point is unverified. |
| Retreat and zone of control | 🟡 Partial | Limited scenarios covered withdrawal at the edge and opportunity strikes. More cases remain. |
| Guest Ctrl-click attack on a neutral party | 🧪 In development | Both players consented and entered one battle. Stock AI turns, return to the map, and a second attack on the same surviving party were tested. Declining did not start a fight. |
| Host and guest combat buttons | 🧪 In development | One fight with passive targets confirmed 24 of 166 button cases and two weapon swaps. [Details](docs/COOP_COMBAT_VALIDATION_2026-12-19.md#english). |
| Enemy AI synchronization | 🧪 In development | A larger fight exposed a desync. Host-authoritative AI has not been tested in gameplay. |
| Guest company withdrawal | 🧪 In development | Three guest fighters exited at the map edge and returned to the world map without a payout. The host stayed in the same battle and advanced to the next fighter. A separate local run confirmed joint withdrawal. |
| Ctrl-click attack on the other player (PvP) | ⬜ Planned | Not supported in the current build. This is separate from attacks on neutral parties. |
| Save and resume | ✅ Local test | Both players reloaded their own saves after a joint battle. Positions, health, and equipment were restored in tested scenarios. |
| Personal contracts | 🟡 Partial | Different quests stayed independent in v9. One contract paid its owner 330 crowns once without restarting. |
| Joint contracts | 🟡 Partial | Two local clients accepted one stock contract from the ordinary screen, completed one shared siege and each received one payout. Other contract types and two-PC testing remain open. |
| Shared loot | 🟡 Partial | After trading and completing a joint contract in one local run, both players picked a different fixture item in the stock loot screen. Both items survived a restart without duplication. Other drops and disconnects still need testing. |
| Shared market | 🟡 Partial | Host and guest bought each other's goods through the stock shop. Both purchases survived the shared battle and a restart. An unsold listing survived a separate cold-restart test. Item coverage is limited, and two physical PCs remain untested. |
| Arena and ship travel | 🟡 Partial | Limited local tests covered the arena and instant ship travel. Other special locations and event chains remain unverified. |
| Two physical PCs | ⬜ Planned | Repeat the full current v9 flow on two physical PCs over LAN and Radmin VPN. |
| v9 installer | 🟡 Preview | The same executable produced two matching clean installations on one PC. A two-PC test is still required before a stable release. |
| Full campaign | ⬜ Planned | Verify and port the remaining single-player mechanics after the current scenarios are stable. |

[Detailed roadmap](ROADMAP.md#english) · [v9 branch](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/tree/v9-development) · [Changelog](CHANGELOG.md) · [Build and tests](docs/BUILD.md)

This branch contains source code, not game files or personal saves. Use a separate installation for testing.
