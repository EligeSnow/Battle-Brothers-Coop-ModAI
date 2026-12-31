# Журнал изменений / Changelog

## v10.0.1 DEV pre-release (Radmin) — V13d (2026-12-31)

**Экспериментальная версия, не стабильный релиз.** Одна интегрированная сборка для обеих ролей. В игру включены модули обычного боя, парного оружия, перков, арены, друида и лютни; сборка не вырезана до CORE. Подтверждены отдельные сценарии, а не все варианты механик.

## Что проверено
- Текущий V13d: обычный совместный бой с обратными ролями, позднее вступление, отдельные трофеи, награда 60 (30 каждому), опыт, экипировка/боеприпасы, парное сохранение, движение и скорость карты; оба выхода в меню. Два запуска новой кампании, хостом по очереди каждый клиент на одном ПК.
- Реальный смертельный тик паучьего яда: нулевой денежный/XP-кредит при штатной гибели, один реальный трофей, сохранение экипировки и парное сохранение. Начальное отравление тестовое.
- Реальный бой арены с раненными бойцами: оба применили травы, рощу и медитацию; три песни на обеих ролях, общий лимит лечения 3, четвёртая попытка отключена; итоговые HP четырёх бойцов совпали на карте после победы. Награда 690 (345 каждому), часть расходов возвращена отдельно. Раны и стартовые враги заданы в тестовом сценарии.
- Отдельная реальная победа арены с разрушением лютни и короткого лука; исходные разрушенные вещи отсутствуют, остальная экипировка и боеприпасы сохранены. 710 крон (355 каждому). Ускоренный тест использовал стартовую прочность 1, HP врагов 1–20, обнулённую надетую броню, усиленных выбранных бойцов. Щит остался целым; это не подтверждает разрушение щитов или обычный баланс.
- Более ранняя отдельная сборка V9b: четыре победы арены, 3 за день и отказ четвёртого боя, естественный переход дня, пороги 25/50 побед (от подготовленных счётчиков 24/49). Обычный бой обеих ролей, холодная загрузка шести бойцов, парные атаки и отдельные эффекты перков. Эти проверки не выдаются за новый полный прогон V13d.
- Синтаксис 546/546 и компиляция 605/605 в каждом из двух вариантов исходников; 16 постоянных VM-проверок, прежние 3 ошибки и 45 отсутствующих тестовых входов не скрыты. VM/компиляция — не реальная игровая проверка.

## Ограничения
Физическое подключение двух ПК через Radmin пока не проверено; испытания двух клиентов выполнялись на одном ПК. Fog в настоящем бою против дальнобойного врага, Last Bloom, лечение в обычном бою с восстановлением на карте, разрушение парного оружия, щитов, восстанавливаемые выпавшие вещи, разрушение предметов в обычном бою/поражение и сохранение опыта арены ещё не подтверждены. Полноценная синхронизация истинного разрушения парного оружия пока не поддержана (безопасный отказ). PvP не поддерживается. Не используйте ценные сохранения для непроверенных сценариев.

## Установка
Скачайте Setup **или** ручной архив (не оба одновременно). У каждого игрока одинаковая сборка; Host/Join выбирается в игре. Требуется установленная Battle Brothers GOG 1.5.0.15 (32-бит EXE), Windows x64, [Modern Hooks 0.7.0](https://github.com/MSUTeam/Modern-Hooks/releases/tag/0.7.0), [Radmin VPN](https://www.radmin-vpn.com/), [Node.js](https://nodejs.org/en/download/) и [PowerShell 7](https://github.com/PowerShell/PowerShell/releases). Полная инструкция: [SETUP.md](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/blob/main/SETUP.md). Оригинальные файлы игры, DLC и зависимые моды не распространяются. Ручная сверка SHA необязательна.

Проверка установки: обе отдельные установки Setup и ручного ZIP содержат 125 одинаковых файлов (45 авторских + 80 локальных оригинальных); ремонт одного отсутствующего файла, повторная проверка и удаление обеих тестовых копий пройдены, профили сохранены. Оригинальные файлы не распространяются.

---

**Experimental DEV pre-release, not stable.** One integrated build for either role, including ordinary combat, dual weapons, perks, Arena, Druid and Lute; not a stripped CORE-only package. The following specific scenarios were actually verified, not every mechanic or combination.

- Current V13d: ordinary reverse-role battle, late join, separate trophies, split reward 60 (30 each), XP/gear/ammo, paired save, world movement and clock, both stock menu exits. Fresh campaign startup in both local role orientations.
- Native lethal spider poison tick: zero XP/money credit for scheduled death, one authentic trophy, gear and paired save. Initial poison was primed privately.
- Native wounded Arena support: both owners used Herbs, Grove and Meditation, all three Lute songs on both roles, global three-heal cap and disabled fourth attempt. Four final tactical/strategic HP values matched after victory. Actual reward 690 (345 each), separate refund. Private wounded/enemy setup.
- Separate native paid victory with real lute and short-bow destruction: 710 crowns total, 355 each; original destroyed instances absent, remaining gear/ammo retained. Private accelerated setup included durability 1, enemy HP 1–20, zero equipped armor and boosted selected fighters. Shield stayed intact; no broad shield-break or organic balance claim.
- Separate historical V9b actual evidence: four paid Arena bouts, daily three-bout limit and denial, natural next-day reset, individual rank thresholds 25/50 from privately seeded 24/49, both ordinary role orientations and six-actor cold reload. Prior manifests are not relabeled as V13d runs.
- Both source lanes: 605/605 compile, 546/546 syntax, 16 permanent VM checks. Historical three failures and 45 missing inputs remain recorded. Models are not gameplay.

**Unverified:** physical Radmin between two PCs, Fog against a real ranged threat, Last Bloom, ordinary wound HP persistence, true paired-weapon break (fail-closed), shields/recoverable drops/ordinary break or defeat, Arena XP persistence and full combination coverage. PvP unsupported. Use disposable profiles for unverified scenarios.

Install **either** Setup or manual authored-only ZIP; both players use the same release and choose their role in-game. Requires installed Battle Brothers GOG 1.5.0.15 (32-bit game EXE), Windows x64, [Modern Hooks 0.7.0](https://github.com/MSUTeam/Modern-Hooks/releases/tag/0.7.0), [Radmin VPN](https://www.radmin-vpn.com/), [Node.js](https://nodejs.org/en/download/), [PowerShell 7](https://github.com/PowerShell/PowerShell/releases). See [SETUP.md](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/blob/main/SETUP.md). No original game, DLC or dependent mods are bundled. Manual SHA checking optional.

Installer verification: separate Setup and manual ZIP installs contain 125 identical files each (45 authored +80 local originals). Missing-file repair, post-repair audit and removal both passed; profiles preserved. No original game files bundled.

## v10 DEV Preview — V29 (2026-12-30)

> Scope: experimental integrated add-on, not a stable release. Game assets are not included. Native tests used two clients on one PC; physical Radmin is not established; generic LAN is not guaranteed.

### Русский

- Подключена штатная Rotation к существующей двусторонней синхронизации перемещения на арене: временно снятые с поля живые бойцы больше не считаются погибшими; обработка ждёт размещения обоих.
- Штатная проверка морали погибших/умирающих бойцов может завершаться штатным отказом без ошибочного ожидания участника среди живых.
- V29: отчёт по перемещению ждёт завершения штатного обработчика правильного бойца, клетки и хода; для ограниченного контекста арены подключена действующая сверка бегства из зоны контроля.
- Реальный тест арены подтвердил три победы в первый день, отказ четвёртой попытки, сброс квоты и победу на следующий день; четыре выплаты каждому (300, 330, 365 и 380 крон), возврат на карту и в меню.
- В обычной кампании V29 подтверждены обратное позднее вступление, победа, по 30 крон и отдельному трофею обоим, индивидуальный XP и состояние экипировки после штатного пополнения боеприпасов, запись парного сейва; после полного перезапуска его точная пара загружена, опыт и экипировка всех шести совпали.
- Оба направления локального входа (A хост / B хост) и штатного выхода подтвердились на точной V29.
- Исторический регресс: 580/580 компиляций; 270 PASS, 45 старых тестов без требуемых входных данных, 3 ранее рассмотренных расхождения старых тестов. Не выдаётся за полную игровую проверку.
- Холодная загрузка текущего сейва, совпадение Setup с ручным ZIP, две изолированные установки, проверка 124 файлов в каждой, восстановление одного файла и удаление с сохранением профилей подтверждены. Код Setup проверен без GUI; запуск через графический установщик не подтверждён. Полный цикл кризисов, спутников, контрактов и всех боевых ситуаций не подтверждён; дополнительные перки, изменённый «Одинокий волк», полноценный друид/арена, активное двойное оружие и соответствующая смена основной руки отключены производственными флагами.

### English

- Linked stock Arena Rotation to the existing bilateral movement path; temporary removal of living actors from tiles is not treated as a casualty, and completion awaits both actors' placement.
- Kept the stock early-return morale path for dead/dying actors without incorrectly requiring a live registry entry.
- V29 waits for the correct stock movement completion before the report; uses the existing native flee/zone-of-control consequence path in the narrowly scoped Arena context.
- Real Arena test: three victories on day one, same-day fourth request rejected, next-day quota reset and a fourth victory; equal per-company rewards of 300, 330, 365 and 380 crowns, world return and menu exit.
- Ordinary V29 battle: reverse late join, victory, 30 crowns and a distinct actual trophy per company, individual XP, post-stock-refill gear, and paired save files written. Cold reload after a full restart matched all six fighters' XP and gear.
- Both exact local host/guest orientations and stock exit confirmed on V29.
- Historical regression: 580/580 compiled; 270 PASS, 45 tests lacking required external inputs, 3 reviewed legacy-test discrepancies. Not claimed as full gameplay coverage.
- Exact cold paired-save reload and Setup/manual ZIP parity were confirmed. Both V29 isolated installs, 124-file audit per tree, targeted repair and removal with profiles preserved passed. Setup install code ran without GUI; graphical launch is not established. Full native crises, retinue, contracts and every combat outcome remain unverified; extra perks, modified Lone Wolf, full druid/Arena branch, active dual wield and associated main-hand exchange are production-gated off.


### Точные изменения / exact patches (V28 → V29)

В игровом архиве изменились четыре скрипта ниже. Это узкие исправления движения/морали арены; они не означают новую активацию других игровых блоков. / Four game-script files changed, narrowly scoped to Arena movement/morale, not a new activation of unrelated features.

| File | V29 SHA-256 |
| --- | --- |
| `scripts/coop_scoped_native_step.nut` | `0B7E52F1170119CE34246A66C4395A467E8EC75DC822C12D6BB1C46F6442AD50` |
| `scripts/coop_modern_v91_session.nut` | `0A3CCC8997161D019E901F7BCD0B885E818AC9137741396B15D8D758FE2EC02C` |
| `scripts/coop_campaign_flee_aoo.nut` | `52C48FA64E442A1B15C740B60E3C9955697109F61FC15778F22112AAA83C81AB` |
| `scripts/coop_scoped_ai_dagger_pilot.nut` | `CDAC46E2F41FF0E5F117558730BA4A2CA569B304B46EABCE4E9B6D572E744E08` |

### Артефакты и контрольные суммы / artifacts and checksums

- Setup: `171B0197B1A8C70E330922AA433F537E8F0FBC6AB15847A6D22541C7529D844E`
- Authored ZIP: `7B904BBF6E03D59E59C28710C23C91749749FEE94CC131D3A64A552DC3852FDA`
- `manifest.json` in ZIP: `B965BF0DD13934969C8512D108EF75B8DCF79759C6A90EECB496EA37B4E79015`

## Ход и глобальная карта v8 / v8 turn and map

- RU: Пробел и кнопка Wait Turn откладывают ход активного бойца, в том числе после движения. F завершает ход. Состояние после ожидания сверяется между клиентами.
- EN: Space and the Wait Turn button postpone the active fighter, including after movement. F ends the turn. Both peers verify the resulting state.
- RU: Колёсико меняет зум на глобальной карте и в бою, включая ход напарника. Отряд напарника отображается плавнее между соседними точками. Маршрут и скорость собственного отряда не меняются.
- EN: Mouse-wheel zoom works on the world and tactical maps, including during your partner's turn in combat. Nearby remote-company updates are interpolated without changing the local company's route or speed.
- RU: Вход во вражескую локацию временно блокируется вместо запуска отдельного боя. Совместное нападение на контрактные локации, подкрепления в таком бою и выход из зоны контроля с ответным ударом не входят в v8.
- EN: Hostile location entry is temporarily blocked rather than launching a separate battle. Shared contract location battles, reinforcements in those encounters, and disengagement with opportunity strikes are out of scope for v8.
- RU: Проверено на двух клиентах одного ПК; физические два ПК через Radmin не проверены.
- EN: Verified with two clients on one PC; not verified across two physical PCs over Radmin.

## Боевой ввод v7 / v7 combat input

- RU: Смена основного оружия между рукой и карманом передаётся обоим клиентам и сохраняется у владельца. Поддерживается вариант со свободной второй рукой; подбор с земли и остальные изменения боевого инвентаря отключены.
- EN: Main-hand-to-bag swaps replicate to both clients and persist for the owner. Requires an empty off hand; ground looting and other tactical inventory mutations are disabled.
- RU: Выстрел (включая промах) и перезарядка арбалета, F/пробел для завершения хода и R для пропуска оставшихся ходов своего отряда. Диалог рассинхрона теперь возвращает в меню без записи результата боя.
- EN: Crossbow fire (including misses), reloading, F/Space to end turn, and R to skip the remainder of your own company's round. The desync dialog now returns to the menu without saving the battle outcome.
- RU: На двух клиентах одного ПК подтверждены смена арбалета на нож у хоста, удар ножом и парная контрольная точка. Сетевые тесты проверили команды смены оружия и перезарядки гостя. Тест двух физических ПК с Radmin остаётся открытым.
- EN: Two clients on one PC verified the host's crossbow-to-knife swap, a knife strike and a paired checkpoint. Network tests cover the guest swap and reload commands. A two-PC Radmin test is still open.

## Проверка мышью / Mouse-input verification

- RU: На двух клиентах одного ПК принят обычный контракт Armed Courier. После выхода из города клик левой кнопкой по земле сдвинул каждый отряд, без тестовых команд движения. На обоих экранах у сблизившихся отрядов отображался напарник, скорость была ×1. В отдельном бою первый клик хоста построил путь на две клетки, второй запустил ход; оба клиента подтвердили одну клетку назначения, 5 ОД и 8 усталости. Через Radmin на двух физических ПК текущая сборка ещё не проверена.
- EN: A stock Armed Courier contract was accepted on two clients on one PC. After leaving town, a left click on the map moved each company with no injected movement command. Nearby partner markers were visible on both screens, at 1× speed. In a separate battle, the host’s first click drew a two-hex route and the second started movement; both clients agreed on the destination, 5 AP, and 8 fatigue. The current build is still unverified on two physical PCs over Radmin.

## Подход в бою / Tactical approach

- RU: Вместо ограничения одной клеткой кооп проверяет весь достижимый маршрут и расход очков действия. Через игровой обработчик хост прошёл две клетки и атаковал; оба клиента подтвердили одинаковую позицию, остаток очков действия и усталость. Уход из зоны контроля с ответным ударом в этот тест не входит.
- EN: Co-op validates a complete reachable route and its action-point cost instead of limiting commands to one hex. The host moved two hexes through the game handler and attacked; both clients agreed on position, remaining action points, and fatigue. Disengagement with a free strike was not part of this test.

## Карта после боя и перезапуск / Map after combat and restart

- RU: На двух клиентах одного ПК после общей победы оба игрока вошли в город и вышли из него, видели отряд напарника и снова смогли двигаться на общей скорости ×1. После перезапуска контрольной точки у гостя восстановились именно три выживших бойца. Взятие обычного контракта и два физических ПК не проверены.
- EN: After a shared victory, both clients on one PC entered and left a town, could see the other company, and resumed movement at the same 1× speed. Cold resume restored exactly the guest’s three survivors. Normal contract acceptance and two physical PCs remain unverified.

## Запасные порты для локальной игры / LAN fallback ports

- RU: Если Windows не даёт хосту занять штатные UDP-порты, лаунчер выбирает свободную пару и передаёт её гостю по защищённому соединению. Создание и продолжение проверены на двух локальных адресах одного ПК с занятым портом. Проверка на двух физических ПК остаётся открытой.
- EN: If Windows blocks the default UDP ports, the launcher selects an available pair and shares it over the pinned connection. Starting and resuming were checked on two loopback addresses on one PC with the default port unavailable. Two physical PCs are still unverified.

## Setup v6 Preview: бой и контрольная точка / Battle and checkpoint

- RU: Из точного установщика два клиента одного ПК прошли подготовленный бой с тремя одинаковыми противниками. После подтверждённого бегства врагов оба записали один исход и общую контрольную точку; отряд гостя потерял одного бойца, хост не потерял никого. Пробный противник закрывается на обеих картах, временные маркеры не попадают в сохранения. Обычная кампания и два физических ПК не проверены.
- EN: Two clients from the exact installer completed a prepared battle with the same three enemies on one computer. After the agreed rout, both wrote the same outcome and an aligned checkpoint; only the guest lost a fighter. The trial enemy is retired on both maps and temporary markers are not saved. Normal campaign play and two physical PCs are unverified.

## Потеря бойца и исход боя / Fallen fighter and shared outcome

- RU: Два локальных клиента подтвердили один исход боя с тремя врагами. Среди потерь оказался один боец гостя и ни одного бойца хоста; старые координаты погибшего больше не влияют на результат. Боевые итоги и согласованная точка записались без ошибки в последнем прогоне записи. Полный цикл установки и повторной загрузки проверяется отдельно.
- EN: Two local clients agreed on one result from a three-enemy battle. Only the guest lost a fighter, and the corpse's stale tile no longer affects settlement. Both clients wrote the result and their aligned checkpoint without errors in the latest save run. Installation and cold restart are validated separately.

## Отложенный конец хода / Deferred end turn

- RU: Если штатная игра откладывает подтверждённый конец хода, мод повторяет запрос, не обходя проверку анимации и не выдавая повторный ход. В прогоне на двух локальных клиентах первый вызов намеренно отложили; ход перешёл у обоих. Это проверенная правка исходников, не обновление Setup v5.
- EN: If the game defers a confirmed end-turn action, the mod retries without bypassing animation checks or granting a second turn. A two-client local test deliberately deferred the first attempt and both games advanced. This is a verified source fix, not an update to Setup v5.

## Подкрепление после первого движения / Reinforcement after an opening move

- RU: В локальном прогоне хост сделал настоящий шаг в бою до запроса гостя. Клиент гостя воспроизвёл шаг с теми же координатами, очками действия и усталостью, затем оба добавили четыре бойца на одинаковый край. Проверено одно действие, не произвольная история боя.
- EN: In a local playtest, the host made a native tactical move before the guest requested entry. The guest replayed the move to identical coordinates, action points and fatigue before both engines deployed the four reinforcements on the same edge. This verifies one action, not arbitrary battle history.

## Подкрепление у реального отряда на карте / Reinforcement at a native world party

- RU: На двух локальных клиентах хост начал бой с настоящим вражеским отрядом на карте. Гость остался на карте, выбрал того же противника, и все четыре его бойца с родной экипировкой вошли с края на одинаковые клетки. Текущий ход и состояние бойцов хоста не изменились. Проверена ранняя безопасная точка, не вход в произвольный момент боя; это не функция выпущенного Setup.
- EN: With two local clients, the host entered combat against a native hostile company. The guest stayed on the world map, selected that opponent, and all four guest fighters entered on matching edge tiles with their own equipment. The host's active turn and existing fighters were unchanged. This covers an early safe boundary, not arbitrary mid-battle join, and is not in the released Setup.

## Подсказка при смене хода / Clear stale targeting on turn handoff

- RU: Когда ход перестаёт принадлежать игроку, старая подсказка цели и указатель атаки сбрасываются. Оба локальных клиента прошли проверку состояния интерфейса; внешний вид вручную не проверялся.
- EN: When a turn is no longer locally owned, the previous targeting tooltip and attack cursor are cleared. Both local clients passed the UI-state check; no manual visual review was performed.

## Свой бой хоста / Host-only encounter admission

- RU: Сетевой слой выделяет новый номер отдельному бою хоста и не присоединяет гостя автоматически. Проверены отказ для неверного номера противника и запрет замены уже активного боя. Это сетевой тест; обычный вход хоста с карты ещё не подключён.
- EN: The network layer assigns a fresh identity to a host-only encounter without automatically enlisting the guest. It rejects invalid enemy IDs and replacement of an active encounter. This is a network test; normal host entry from the world map is not yet wired.

## Несколько ходов врагов подряд / Consecutive enemy turns

- RU: Бой больше не останавливается, когда после одного врага очередь переходит к другому. В подготовленном сценарии два локальных клиента подтвердили оба штатных хода, их результаты и передачу очереди бойцу гостя. Повторяющиеся номера врагов отклоняются. В выпущенный Setup v5 это изменение не входит.
- EN: Combat no longer stops on a handoff between two enemies. In a prepared scenario both local clients agreed on two consecutive native AI turns, their results, and return of control to a guest fighter. Duplicate enemy slots are rejected. The released Setup v5 does not contain this change.

## Подключение подкрепления по сети / Joining as reinforcement over the network

- RU: В подготовленном локальном бою гость отправляет подписанный запрос с карты. Хост принимает его только после начала боя; два бойца появляются на одинаковых свободных клетках западного края у обоих клиентов. Проверены сохранение текущего хода и отказ на повтор запроса. Идентификатор противника в этом прогоне тестовый; обычная кампания и Setup v5 не изменились.
- EN: In a prepared local battle the guest sends an authenticated request from the world map. The host admits it only after combat starts, and two fighters appear on the same free west-edge tiles on both clients. The active turn stays intact and replay is rejected. The opponent ID in this run is synthetic; normal campaign play and Setup v5 are unchanged.

## Два боя после отхода отряда / Two battles after company withdrawal

- RU: В прогоне на двух локальных клиентах гость вывел свой отряд, прошёл по карте и вошёл в отдельный бой с другим противником. Штатная атака гостя сняла здоровье врагу, а хост остался в первом бою. Это проверка подготовленного сценария, не часть Setup v5.
- EN: In a two-client local run, the guest withdrew its company, travelled on the world map, and entered a separate battle against a different enemy. The guest's native attack damaged that opponent while the host remained in the first battle. This is a prepared scenario test, not part of Setup v5.

## Сетевой допуск подкрепления / Reinforcement request transport

- RU: Хост может подтвердить запрос гостя на вход только в тот же действующий бой с тем же противником. Край входа выбирает хост после проверки; неверная цель и повторный запрос не меняют бой. Это сетевой этап, не полноценный вход в произвольный бой.
- EN: The host can admit a guest reinforcement request only into the matching active encounter and opponent. The host supplies the verified deployment edge, and incorrect or replayed requests do not change combat. This verifies transport, not arbitrary live late join.

## Выход отряда гостя без конца боя / Guest company leaves while combat continues

- RU: В отдельной проверке все четыре бойца гостя вышли с края, а гость вернулся на карту с тем же отрядом без добычи и прошёл на соседнюю клетку. Хост остался в бою, перевёл ход и увидел новое положение гостя. Эта проверка ещё не вошла в Setup v5.
- EN: All four guest fighters withdrew at the edge. The guest returned to the map with the same roster and no loot and moved one tile. The host advanced their active battle and received the guest's new world position. This fixture is not included in Setup v5.

## Setup v5 Preview: продолжение после боя / Resume after the preview battle

- RU: Хост и гость теперь подтверждают один контрольный снимок после боя и заново загружают каждый свой файл. На двух локальных клиентах проверены то же состояние боя, личное здоровье и экипировка, пауза только от хоста и движение гостя после продолжения. Это пробная версия, не подтверждение игры на двух физических ПК.
- EN: Host and guest now agree on one post-battle checkpoint and reload their distinct saves. Two local clients verified the same battle outcome, private health and gear, host-only pause and guest movement after resume. This is a preview, not physical two-PC verification.

## Сохранение бойца после отступления / Save a withdrawn survivor

- RU: После выхода бойца гостя оставшиеся выиграли бой. Боец остался жив в составе гостя, и оба локальных клиента подтвердили свои здоровье, снаряжение и добычу после полного перезапуска. Проверка касается одного вышедшего бойца, не отступления всей компании.
- EN: The remaining fighters won after a guest fighter withdrew. The survivor remained in the guest roster; both local clients reloaded their exact health, equipment and loot. This covers individual withdrawal, not a whole company.

## Setup v4 Preview: пробный бой из чистой установки / Clean-install battle preview

- RU: Добавлена отдельная сборка пробного режима v4 с проверкой совместимости. Две чистые установки совпали, а из точной установленной версии два локальных клиента вошли в бой, дождались команд, сыграли до победы и создали отдельные сохранения. Два физических ПК и продолжение через меню v4 ещё не проверены.
- EN: Added a separate v4 preview build and compatibility fingerprint. Two clean installs matched, and the exact installed version entered the shared battle on two local clients, waited for orders, won and wrote separate saves. Physical two-PC play and menu Resume are not verified.

## Отступление отдельного бойца / Individual fighter withdrawal

- RU: Гость довёл своего бойца до края и нажал Retreat. Боец остался жив, вышел с поля на обоих клиентах, а бой продолжился с бойцом хоста. Из середины поля и за чужого бойца запрос не проходит. Это выход одного бойца, не всего отряда.
- EN: The guest moved their fighter to the edge and pressed Retreat. Both native clients preserved the fighter alive off-map and continued combat with the host's next fighter. The command is refused away from the border or for an unowned unit. Whole-company retreat is not included.

## Сетевой допуск к отступлению / Scoped retreat transport

- RU: Сеть пропускает запрос гостя на отступление только в общем активном бою. Запрос от другого или уже закрытого боя отклоняется и сам по себе не завершает бой. Это сетевой шаг; кнопка пока не выполняет отступление.
- EN: The guest retreat lane accepts orders only for the current shared battle. Wrong or closed encounter orders are refused, and delivery alone does not finish combat. This transport stage does not yet activate the retreat button.

## Общий обработчик итогов боя / Shared battle outcome handler

- RU: Подтверждение победы и применение личных итогов вынесены в один модуль. Повторный двухклиентский прогон подтвердил путь от преследования до раздельных сохранений через этот модуль.
- EN: Victory confirmation and private settlement now share one reusable handler. A new native two-client run completed pursuit through separate saves through that handler.

## Полный тест боя и личных сохранений / Full combat and private-save test

- RU: В одном прогоне гость дошёл до врага, оба отряда действовали, штатный ИИ ответил, а гость завершил бой выстрелом. Ранение и износ применяются только к своим бойцам. После полного перезапуска оба клиента подтвердили подходящее состояние здоровья, экипировки и раздельную добычу. Старый односторонний выход через Retreat заблокирован и в этом режиме.
- EN: One local run covered pursuit, both players' actions, native enemy retaliation and a finishing bolt. Damage and wear apply only to owned fighters. After a full restart, both clients confirmed exact health, gear and their own share of loot. The unsafe single-client Retreat exit is blocked here too.

## Выстрел гостя из арбалета / Guest crossbow shot

- RU: После хода ИИ гость выстрелил из своего арбалета. Оба клиента подтвердили попадание, одинаковый урон, затрату 3 ОД и разряженное оружие; колчан не тратит болт до перезарядки. Пока это тест попадания, не всех случаев стрельбы и промаха.
- EN: After the enemy turn the guest fired their own crossbow. Both native clients confirmed the same impact, 3 AP cost and unloaded crossbow; the quiver count stays unchanged until reload. This is a bounded hit test, not general ranged combat or miss handling.

## Преследование сместившегося отряда / Pursuit after an enemy moves

- RU: В тесте вражеский отряд сместился уже после начала погони. Гость сохранил выбранную цель, проложил новый путь и вместе с хостом вошёл в бой по её новой позиции.
- EN: In a local run the selected enemy moved after pursuit started. The guest retained the same target, took a new route and entered the shared battle at the updated position.

## Обычное управление в проверочном бою / Native input in the scoped battle test

- RU: Общий боевой модуль теперь принимает стандартные игровые команды и сам не выбирает действия за игроков. На двух локальных клиентах проверены перемещение, удары, завершение хода и ответ штатного ИИ. Модуль пока не добавлен в установщик.
- EN: The shared battle driver now listens to normal game input and never selects an action for a player. Movement, attacks, turn transitions and native AI retaliation passed on two local clients. The driver is not yet part of the installer.

## Перемещение гостя через общую очередь / Guest movement through the common queue

- RU: После передачи хода гость передвинул своего бойца штатным способом. Хост и гость подтвердили одну клетку и одинаковую цену хода; чужая и повторная команды отклонены.
- EN: After turn handoff, the guest moved their own fighter. Both native clients confirmed the same destination and costs; unowned and duplicate inputs were rejected.

## Штатный ИИ в общем бою / Native AI in shared combat

- RU: После ходов хоста и гостя на обоих клиентах отработал штатный ИИ противника. Его атака нанесла одинаковый урон, затем ход получил следующий боец гостя. Совместная сцена теперь сохраняет обычное обновление камеры и тактической сцены. Проверено в подготовленном локальном бою.
- EN: After the host and guest turns, the enemy's native AI attacked for identical damage on both clients and passed the turn to the next guest fighter. The scoped scene retains normal camera and scene ticks. Verified in a prepared local battle.

## Единая очередь команд боя / One queue for tactical orders

- RU: Перемещение хоста, передача хода и удар гостя идут через одну подтверждаемую очередь. Следующая команда ждёт, пока оба клиента сверят итог предыдущей. Проверено в подготовленном локальном бою.
- EN: Host movement, end-turn and guest melee use one acknowledged action queue. The next action waits until both clients confirm the previous result. Verified in a prepared two-client local battle.

## Единое управление в бою / Unified tactical input

- RU: Один адаптер проверяет перемещение, передачу хода и удар. В одном прогоне хост передвинул своего бойца и передал ход, а гость атаковал своим. Оба клиента подтвердили одинаковые клетку, смену владельца хода и результат удара. Этот адаптер пока проверен в подготовленном бою.
- EN: One input adapter validates movement, end-turn and melee. In one prepared native battle the host moved and passed the turn, then the guest attacked with their fighter. Both clients agreed on the tile, active owner and strike outcome.

## Сохранение с сетевыми отметками / Saving with network markers

- RU: В одном прогоне гость дошёл до противника, оба сыграли бой, получили свою долю добычи и создали отдельные сохранения. Сетевые отметки удаляются перед сохранением; после него другие вражеские отряды снова видны, а побеждённый не появляется из старого снимка карты.
- EN: A single native run covered guest pursuit, shared combat, private loot and separate saves. Network markers are detached during save; surviving enemies reappear afterward, while stale map data cannot restore the defeated enemy.

## Удар гостя в совместном бою / Guest melee in shared combat

- RU: После передачи хода гость отдал команду удара своим бойцом; оба игровых клиента выполнили один и тот же удар и подтвердили одинаковую броню, здоровье и очки действий. Чужой боец и повтор команды отклонены. Это проверено на двух локальных клиентах, не в новом установщике.
- EN: After taking the turn, the guest issued a melee order for their own fighter. Both native clients executed it once and agreed on armor, health and action points. Unowned input and duplicate orders were rejected. Verified on two local clients, not in a new installer.

## Подход к выбранному отряду / Approaching the selected enemy

- RU: Гость выбрал цель с карты, не двигался на паузе, затем после команды хоста прошёл к противнику штатным маршрутом. Достаточная дистанция позволила обоим начать бой. Проверено на неподвижной тестовой цели; догонять движущийся отряд в обычной кампании пока нельзя.
- EN: The guest selected a world target, stayed put while paused, then followed a native path after the host resumed. With both companies close enough, both entered combat. Verified against a stationary fixture target; pursuing a moving army in the regular campaign is not enabled yet.

## Проверяемые удары ближнего боя / Validated melee intents

- RU: Сетевой протокол принимает ограниченный список обычных ударов, сохраняя проверку координат, очков действий и формата. Неизвестное умение и лишние поля отклоняются. Пять Release-тестов прошли; урон в движке проверяется отдельно.
- EN: The network protocol accepts a small, explicit set of melee attacks with coordinate, action point, and format checks. Unknown skills and extra fields are rejected. Five Release tests passed; native damage is tested separately.

## Живые отметки противников на карте / Live hostile map markers

- RU: Гость получил отметки двух настоящих вражеских отрядов хоста. После нового снимка одна отметка переместилась, другая осталась на месте и вела к нужному бою. Отметки не запускают лишний ИИ и не сохраняются как отдельные отряды. Пока это проверено в тестовой кампании.
- EN: The guest received two markers for the host's real hostile companies. A newer snapshot moved one marker while the other stayed in place and identified the right encounter. Markers do not run duplicate AI or serialize as armies. This is verified in a prepared campaign.

## Отдельный поток отметок противников / Separate hostile-marker channel

- RU: Видимые отметки противников получили собственный сетевой поток. Новый снимок заменяет устаревший, не подменяя составы или контракты и не задерживая сохранение. Проверены пять Release-тестов; игровые отметки проверяются отдельно.
- EN: Visible hostile markers have a separate network stream. A newer snapshot replaces stale positions without changing rosters or contracts or blocking saves. Five Release tests passed; native markers are tested separately.

## Выбор противника на карте / Selecting an opponent on the map

- RU: Изолированный прогон вызвал тот же обработчик, который используется при выборе отметки на карте. Собственный отряд отклоняется; после подтверждённого приближения гость отправляет запрос на правильного противника без ручного ввода. Обычная кампания пока не включает этот маршрут.
- EN: The isolated run exercised the same handler used when selecting a map marker. It refused the player's own company and sent an intent for the verified opponent after arrival without manual data entry. This route is not yet enabled in the regular campaign.

## Передача хода и движение гостя / Turn handoff and guest movement

- RU: В динамическом бою хост закончил свой ход, затем только гость смог передвинуть своего бойца. Оба клиента подтвердили одинаковую клетку и затраты. Перемещение через зоны контроля пока отклоняется, чтобы не рассинхронизировать ответные атаки.
- EN: In a scoped fight, the host ended its turn and only the guest could then move its own fighter. Both clients confirmed the same destination and costs. Crossing enemy control zones is refused until reactive attacks can be synchronized.

## Синхронный шаг своего бойца / Synchronized owned tactical step

- RU: В динамическом бою только владелец активного бойца смог подтвердить ход на соседнюю клетку. Оба игровых клиента получили одну и ту же клетку, остаток очков действий и усталость, а повтор команды отклонили. Дальние маршруты и полный обмен ходами пока не подключены.
- EN: In the scoped fight, only the opening fighter’s owner could confirm an adjacent move. Both clients agreed on destination, remaining action points, and fatigue. Duplicate orders were rejected. Longer paths and complete alternating turns are not yet connected.

## Одинаковые смешанные отряды противника / Matching mixed enemy rosters

- RU: В тесте два громилы и налётчик из одного настоящего отряда появились у обоих игроков с одинаковыми типами, клетками и здоровьем. Разновидности с одинаковым числовым типом различаются по записи локального каталога. Сценарий не покрывает всех противников кампании.
- EN: Two thugs and a raider from one native world company spawned with matching types, positions, and health on both clients. Local catalogue entries distinguish variants sharing a numeric type. The scenario does not cover every campaign enemy.

## Перезапуск после раздельной оплаты / Cold restart after separate payouts

- RU: Два свежих клиента открыли свои сохранения из динамического боя. У каждого сохранились деньги, количество бойцов и отметка о полученной награде. Повторная выплата после загрузки заблокирована.
- EN: Two fresh clients opened their own scoped battle saves. Private money, roster size, and the paid marker survived the restart. The same reward remains blocked after loading.

## Раздельная награда и сохранения / Private payouts and saves

- RU: В динамическом тесте каждый отряд получил свою долю денег и припасов, а повторное начисление было отклонено. Создались два отдельных сохранения. Повторное открытие этих конкретных сохранений проверяется отдельно.
- EN: In the scoped scenario, each company received its own share of money and supplies. Duplicate credit was rejected, and both clients created their own saves. Reloading these specific saves is verified separately.

## Победа и возврат из динамического боя / Victory and return from a scoped fight

- RU: Оба тестовых клиента повторили один согласованный удар, сверили результат только этого боя и вернулись на карту. Удалён именно побеждённый отряд. Повторный результат не принят. На этом этапе награды в этом маршруте ещё не начисляются.
- EN: Both test clients applied one agreed strike, verified that encounter’s result, and returned to the map. Only the defeated company was removed. A repeated result was rejected. This route does not pay rewards yet.

## Подтверждение победы отдельного боя / Confirmation of a scoped victory

- RU: Результат принимается от текущего ведущего нужного боя и сверяется с тем, что увидел хост. Результаты другого боя, изменённые данные и повтор отклоняются. Сетевой тест подтвердил, что соседний бой продолжается. Интеграция с игровой сценой проверяется отдельно.
- EN: The current tactical authority reports a result for its own encounter, and the host compares its local witness. Other encounters, altered data, and replayed results are rejected. The network test confirmed the other battle continues. Scene integration is tested separately.

## Вход в бой с фактическим противником / Scoped entry using the actual opponent

- RU: После запроса гостя оба тестовых клиента открыли сцену по настоящему отряду на карте, с выданным на ходу назначением и двумя приватными составами. Первая команда доступна только владельцу бойца. Завершение такого боя и обычный клик на карте пока не подключены к этому маршруту.
- EN: Following a guest request, both test clients opened a native tactical scene tied to the actual world company, a newly assigned scope, and both private rosters. Only the opening fighter’s owner could issue the first order. Finishing this scoped fight and entering through a regular map click are not wired into this route yet.

## Одноразовое решение хоста / One-time host approval

- RU: Хост может подтвердить только последний доставленный запрос и только на указанного в нём противника. Старое подтверждение, подмена цели, повторная выдача боя и подмена подкрепления новым боем отклоняются. Проверены четыре Release-теста.
- EN: The host can approve only the latest delivered request, for the opponent named in it. Stale approvals, target substitutions, duplicate admissions, and treating reinforcement as a new battle are rejected. Four Release tests passed.

## Запрос из мира до боя / In-engine request before combat

- RU: В подготовленной кампании гость отправил запрос к реальному отряду, пока игроки ещё были на карте. Хост получил его один раз, проверил противника и согласие, после чего оба прошли общий бой и сохранились. Обычный вход из кампании ещё не переключён на новый маршрут.
- EN: In a prepared campaign, the guest sent a request for a native world company while both players were still on the map. The host consumed it once, checked the opponent and consent, then both completed and saved the shared battle. The normal campaign entry route is not switched over yet.

## Сетевой запрос боя с карты / World encounter intent over the network

- RU: Гость может передать отдельный проверяемый запрос встречи или подкрепления с карты. Получение не запускает бой и не добавляет бойцов: решение остаётся за хостом. Сетевой тест проверил повтор, неверные координаты и отказ запроса из уже активного боя. Кнопки кампании не изменены.
- EN: A guest can send a distinct, validated intent to encounter or reinforce from the map. Delivery does not start combat or add fighters; the host still decides. Network tests covered retries, invalid coordinates, and refusal when already in battle. The campaign controls are unchanged.

## Проверка встречи с отрядом на карте / World encounter admission checks

- RU: На настоящем отряде противника проверены подход обоих игроков, согласие на совместный бой, совпадение противника и его позиции, запрет второго назначения и проверка подкрепления. Общий бой и сохранение прошли повторно. Проверка пока подключена только к подготовленному сценарию.
- EN: A live hostile company verified proximity, joint consent, opponent identity and position, duplicate-encounter refusal, and reinforcement eligibility. The shared battle and save passed again. The check is currently wired only into a prepared scenario.

## Разбор назначений боя в игровом движке / Encounter decoding in the game engine

- RU: Скрипт читает назначение любой роли и сохраняет большие идентификаторы без округления. Оба клиента отвергли повреждённые и противоречивые записи и снова завершили проверку раздельных боёв. Вход из обычной кампании не изменён.
- EN: The script reads either role’s assignment and preserves full-width identifiers. Both clients rejected malformed or contradictory records and reran the separate-battle scenario successfully. Regular campaign entry is unchanged.

## Пять бойцов на арене / Five-fighter arena lineup

- RU: В режиме проверки оба игровых клиента завершили один матч на штатной арене составом из пяти бойцов двух отрядов. Шестого и такой состав для обычной арены отклонили. Обычный матч из трёх человек повторно прошёл. Серия турнирных раундов и выплата наград не подключены.
- EN: Both game clients completed one match on the native arena with five fighters from two companies. The sixth fighter and the same lineup in standard mode were rejected. The three-fighter standard match passed again. Multi-round tournament progression and payouts are not wired.

## Обычная арена на двух клиентах / Standard arena on two clients

- RU: В тестовом матче трое бойцов из двух отрядов вышли на штатную арену. Оба клиента проверили настоящие ошейники, общий лимит трёх участников и запрет отступления, затем подтвердили победу и вернулись на карту. Турнир, контрактные награды и запуск из обычной кампании ещё не проверены.
- EN: In a prepared match, three fighters from two companies entered the native arena. Both clients verified real collars, the combined limit of three, and the retreat restriction, then confirmed victory and returned to the map. Tournament progression, contract payout, and regular campaign entry remain unverified.

## Подкрепление на краю поля / Reinforcements on the battlefield edge

- RU: В подготовленном бою оба игровых клиента разместили двух бойцов на согласованном краю, пропустив занятую клетку. Текущий ход и состояние остальных бойцов не изменились. Подключение к произвольному уже идущему бою в кампании пока не готово.
- EN: In a prepared battle, both game clients placed two reinforcements on the assigned edge and skipped an occupied tile. The active turn and existing combatants were unchanged. Joining an arbitrary battle already in progress in the campaign is not ready yet.

## Сетевое назначение подкрепления / Reinforcement assignment over the network

- RU: Гость получает согласованный край входа. После выхода ведущего управление боем остаётся у второго отряда, даже если прежний ведущий возвращается как подкрепление. Проверено сетевым тестом; появление бойцов на поле пока не подключено.
- EN: The guest receives the assigned entry edge. Withdrawing the lead transfers tactical authority to the remaining company; the old lead cannot regain it merely by reinforcing. Verified in a network test; spawning fighters on the field is not yet wired.

## Две тактические сцены одновременно / Two simultaneous tactical scenes

- RU: В изолированном тесте хост и гость вошли в разные бои. Хост победил своего противника реальной атакой и вернулся на карту; гость остался в бою, а здоровье его противника не изменилось. Отдельный сетевой тест подтвердил движение освободившегося отряда. Тестовый режим не входит в обычную сборку моста, запуск из обычной кампании ещё не подключён.
- EN: In an isolated test, the host and guest entered different battles. The host won with a real attack and returned to the map; the guest stayed in combat with unchanged enemy health. A separate network test confirmed the freed company could move. The test driver is excluded from the default bridge build, and regular campaign entry is not wired yet.

## Сетевое состояние раздельных боёв / Separate encounters in network snapshots

- RU: Подписанный снимок мира различает назначения отрядов. В локальном сетевом тесте гость получил два разных назначения, после завершения одного другое сохранилось. Запуск второго боя в игре пока не подключён.
- EN: Authenticated world snapshots carry each company’s encounter separately. In a local network test, the guest received two distinct assignments, and completing one preserved the other. The second battle is not yet wired into the game.

## Один противник, одна стычка / One opponent, one encounter

- RU: Один и тот же противник больше не может получить два назначения боя в модели хоста. Второй отряд входит в уже открытую стычку как подкрепление; разные противники по-прежнему допускают отдельные бои. Проверены три Release-теста.
- EN: One opponent cannot be assigned to two battles in the host model. A second company reinforces the existing encounter; different opponents still permit independent battles. Three Release tests passed.

## Контроль отдельных боёв у хоста / Host validation of separate encounters

- RU: На стороне хоста проверены два независимых назначения в бой: свободному отряду разрешено движение по карте, занятому нет. Завершение одного боя не закрывает другой. Игровое подключение второго боя пока не включено.
- EN: Host-side tests verified two separate encounter assignments: a free company can move on the map, an engaged company cannot, and finishing one encounter does not end the other. The second battle is not yet enabled in game.

## Движение на карте во время чужого боя / Map movement during the other company’s battle

- RU: В подготовленном двухклиентном тесте гость прошёл один участок карты после отступления. Хост получил новую позицию, оставаясь в бою. Свободное движение и запуск второго боя ещё не подключены в обычной кампании.
- EN: In a prepared two-client test, the withdrawn guest traveled one map leg. The host received the position while staying in combat. Regular free roaming and independent battle entry are not yet wired into the campaign.

## Возврат на карту без остановки чужого боя / Map return while the other company stays in battle

- RU: В подготовленном сетевом сценарии отступивший отряд гостя вернулся на карту без награды, а хост остался в бою с живым противником. Это проверка раздельных состояний, ещё не обычный путь кнопки Retreat в кампании.
- EN: A prepared two-client scenario returned the withdrawn guest company to the map without a reward while the host remained in combat against a living opponent. This verifies separate client states, not the regular campaign Retreat button.

## Состояние отступивших бойцов / Withdrawn company settlement

- RU: В отдельной сцене проверил применение подтверждённого здоровья отступивших к отряду гостя. Чужой состав, деньги и противник не меняются; неполный состав, изменённая квитанция и повтор отклоняются. Обычная кнопка и выход на карту не входят в этот тест.
- EN: An isolated game fixture applied verified survivor health to the withdrawing guest company only. The other roster, money, and opponent stayed unchanged; incomplete, altered, and replayed results were rejected. This test does not enable the normal button or world-map return.

## Выход одного бойца по сетевому подтверждению / Confirmed single-fighter retreat

- RU: В отдельной двухклиентной сцене боец гостя прошёл к краю с расходом очков действия. Хост подтвердил выход, боец сохранился живым, бой не завершился, ход перешёл к бойцу хоста на обоих клиентах. Кнопка обычной кампании и выход целого отряда пока не включены.
- EN: In an isolated two-client scene a guest fighter moved to the edge, paying action points. The host committed the withdrawal, the fighter survived, combat stayed active, and both clients advanced to the host fighter’s turn. The regular campaign button and whole-company withdrawal are not yet enabled.

## Ведущая роль отдельного боя / Per-encounter tactical authority

- RU: В модели у каждого боя свой ведущий отряд. Если он выходит, управление переходит остающемуся; вернувшееся подкрепление не забирает его обратно. Проверено отдельно от сцены боя и глобальной паузы.
- EN: Each encounter has its own tactical authority. A withdrawing leader hands it to the remaining company; returning as reinforcement does not reclaim it. This is verified in the assignment model, not yet in the campaign scene.

## Доставка команды отступления / Retreat request delivery

- RU: Добавил проверяемую доставку заявки гостя только в бою и только принимающему её обработчику. Повтор не создаёт вторую заявку; обычный обработчик атаки её не забирает. Сетевой набор Release прошёл. В интерфейсе игры заявка ещё не включена.
- EN: A guest retreat request is delivered only during battle to an opted-in retreat consumer. Retries do not create an extra request, and the ordinary action consumer cannot take it. The Release networking suite passed. This is not yet enabled in the game UI.

## Проверка допуска к отступлению / Retreat admission check

- RU: На двух локальных клиентах проверил запрет отступления из центра поля, за чужого бойца, не в свой ход, во время движения и на арене. На тестовой клетке края оба клиента рассчитали одинаковую отметку. Это проверка допуска; движение, выход и расчёт результата пока не включены.
- EN: Two local clients rejected an interior tile, the other company’s fighter, a mismatched turn, pending movement and arena retreat. Both produced the same receipt for a test edge tile. This validates admission; movement, withdrawal and settlement are not yet enabled.

## Единый Setup v3 / Single Setup v3

- RU: Один тестовый установщик для обоих ПК, отдельная папка v3. Две чистые установки совпали, а на установленной сборке проверены свежий мир, общий бой, сохранение и повторная загрузка. EXE и файлы игры не публикуются в репозитории.
- EN: One playtest installer for both PCs, in a separate v3 folder. Two clean installs matched, and the installed build passed fresh-world setup, combat, saving, and restart. The EXE and base game files are not posted to the repository.

## Мгновенная поездка из порта / Instant harbor transfer

- RU: После штатного мгновенного переезда другая сторона получает новую позицию. В подготовленной кампании с двумя тестовыми портами отдельно проверены хост и гость: без денег поездка не началась, при успехе платил только путешественник, у напарника обновился маркер. Реальный маршрут на двух ПК ещё не проверен.
- EN: A native instant harbor transfer publishes the new position. Host and guest were tested separately with two test ports: insufficient funds prevented travel, only the traveler paid, and the peer marker moved. A two-PC test on a natural route remains pending.

## Правила допуска на арену / Arena lineup rules

- RU: Проверил общие лимиты для двух отрядов: до трёх бойцов в обычном матче и до пяти в турнире. Бойцу нужен ошейник, дубли не допускаются. Вход в арену и проведение боя ещё не подключены.
- EN: Tested shared limits of three fighters in standard matches and five in tournaments. Each fighter needs an arena collar and duplicate fighters are rejected. Arena entry and combat are not yet integrated.

## Повторный запуск из отдельной установки / Restart from an isolated install

- RU: Тест повторной загрузки теперь работает из тестовой установки, а не только из дерева разработки. После полного закрытия обе роли восстановили свои файлы, позиции и экипировку; неверная сессия и сборка отклонены.
- EN: The cold restart test now runs from an isolated game installation. After restart, both roles restored their own saves, positions and gear; mismatched session and build identifiers were rejected.

## Подключение паузы в игре / In-game shared pause

- RU: Кнопка паузы и её клавиатурный обработчик используют одно правило хоста. В игровом тесте гость не смог продолжить мир через свои кнопки, затем хост продолжил и оба клиента прошли бой. Ускорение времени пока отключено в кооперативе.
- EN: The pause button and keyboard route use the same host authority. In the local game test, guest controls could not resume the world; the host resumed and both clients completed combat. Fast-forward is disabled in co-op until speed replication is supported.

## Модель участия в нескольких боях / Multi-encounter assignment model

- RU: Добавил и проверил модель, в которой отряды могут быть в разных боях, вступать вместе, приходить подкреплением с края и выходить из боя независимо. Модель ещё не подключена к игровым сценам и сетевой сессии.
- EN: Added a tested model for separate battles, joint entry, late reinforcement from a verified edge, and one company leaving without ending the other’s battle. It is not yet connected to game scenes or networking.

## Сетевая основа паузы / Network foundation for campaign pause

- RU: Только хост может менять общее состояние паузы. Напарник получает его вместе со снимком мира, не может снять паузу, а часы мира не идут. Проверено в Release на двух локальных сетевых клиентах. Кнопки паузы в игре ещё не подключены.
- EN: Only the host can set the shared pause state. The guest sees it in the snapshot, cannot resume the world, and clock advancement is rejected while paused. Verified with two local Release network clients. In-game input is not wired yet.

## Защита от одностороннего выхода / Prevent a unilateral retreat exit

- RU: Временная защита: локальный Retreat больше не должен запускать выход одного клиента из общего боя. Два локальных клиента остались в бою и завершили его. Согласованное отступление пока недоступно.
- EN: A temporary guard prevents the local flee path from exiting just one co-op client. Both local clients stayed in battle and completed it. Coordinated retreat is not yet available.

## Управление только своим отрядом / Only control your own company

- RU: На чужом ходу панель больше не отдаёт навыки союзника, курсор не предлагает прицеливание, а предыдущая подсветка снимается. Два локальных клиента подтвердили наличие своих навыков и отказ ввода за чужого бойца.
- EN: Remote fighters no longer expose action skills, targeting is neutral, and stale previews are cleared. Both local clients confirmed their own skills remained available and another company’s input was rejected.

## Сверка противников в бою / Compare battle opponents

- RU: Добавил проверку местности, противника, хода ИИ и урона на обеих сторонах. Тест общего разбойника прошёл; подмена урона штатно отклоняется.
- EN: Added a two-client check for terrain, the encounter opponent, its AI turn, and damage. The single-bandit fixture passed; a deliberate damage mismatch was rejected.

## Изоляция карты во время боя / Isolate the campaign map during battle

- RU: При входе в совместный бой глобальная карта скрывается штатным переходом. Локальный прогон на двух клиентах подтвердил переход в бой, возврат на карту и раздельное сохранение.
- EN: Co-op combat entry hides the campaign map through its normal state lifecycle. A two-client local run verified battle entry, return to the map, and separate saves.

## Единый Setup v2 / Single Setup v2

- RU: Все проверенные правки включены в один установщик. Он ставит кооператив в отдельную папку `Battle Brothers Co-op v2`, без файлов игры в самом EXE. Две независимые установки дали 182 побайтово одинаковых файла кооператива; запускатор и регрессионный тест работают в переносимой среде.
- EN: One installer now includes the verified fixes and installs into a separate `Battle Brothers Co-op v2` folder, without bundling the base game. Two independent installs yielded 182 byte-identical co-op files; the launcher and regression path work in the portable runtime.

## Последнее подтверждение передачи и журнал хоста / Final transfer acknowledgement and host diagnostics

- RU: Получатель сохраняет проверенный мир и ещё кратко отвечает на повторы подтверждения. Хост пишет безопасный код этапа даже до создания игровой папки. Локальная передача с поздним хостом и проверкой SHA-256 прошла; отказ хоста на двух ПК ещё диагностируется.
- EN: The receiver saves the verified world and briefly answers retransmissions. The host writes a safe stage code even before creating the game folder. The delayed-host loopback transfer passed with SHA-256 verification; the two-PC host failure is still being diagnosed.

## Запуск роли в переносимой среде / Role launch in the portable runtime

- RU: Запуск хоста и гостя больше не зависит от отсутствующего CimCmdlets. Для подтверждения изолированного клиента проверяются PID, путь к игре и загруженный мост кооператива. Проверка в чистой переносимой среде дошла до намеренной проверки рабочего стола, не запуская игру.
- EN: Host and guest launch no longer require the unavailable CimCmdlets module. The launcher checks the isolated client's PID, game path, and loaded co-op bridge. The clean portable-runtime check reached the intentional desktop guard without starting the game.

## Запуск после получения мира / Launch after receiving the world

- RU: Диагностика сохраняет признак подтверждённой передачи, который нужен запускатору гостя. Одновременно проверяются сообщение штатного приёмника, длина файла и SHA-256. Прогон дошёл до намеренной проверки окна, а тест с неверной длиной был отклонён.
- EN: Diagnostics now preserve the confirmed transfer proof required by the guest launcher. The receiver message, file length, and SHA-256 are checked together. The installed launcher reached the intentional desktop guard, and a bad length was refused.

## Гость ждёт позднего старта хоста / Bootstrap tolerates a late host

- RU: Если гость начинает передачу до готовности UDP-порта хоста, начальный запрос повторяется до рукопожатия в пределах штатного таймаута. После рукопожатия ошибки по-прежнему прерывают передачу. В локальном регрессионном тесте хост стартовал позже, и SHA-256 полученного мира совпал. Отпечаток сборки не поменялся.
- EN: A guest that starts before the host's UDP port is ready retries the initial request within the existing deadline. After the handshake, errors still stop the transfer. In the loopback regression, the host began late and the received world's SHA-256 matched. The build fingerprint is unchanged.

## Диагностика передачи мира / World transfer diagnostics

- RU: Ошибки получения мира больше не выдаются за несовпадение сборки. Лобби показывает код этапа; локальный журнал содержит только код и статус процесса. Протокол и проверка сборки не изменились.
- EN: World receiver errors are now reported separately from build mismatches. The lobby shows a phase code, and the local diagnostic records only the code and exit status. The network protocol and build checks are unchanged.

## Исправление запуска хоста из Setup / Fix hosting from Setup

- RU: Переносимый Setup включает проверенные библиотеки компиляции PowerShell. Без них сетевое лобби завершалось до подготовки мира. Repair добавляет только эти компоненты в среду, на которую указывает ярлык Setup, и не меняет игру, логику сети или сохранения.
- EN: The portable Setup now includes the verified PowerShell reference assemblies. Without them the lobby stopped before world preparation. Repair adds only those assemblies to the runtime targeted by the Setup shortcut and does not change the game, network protocol, or saves.
- RU/EN: Проверено на исправленной установке: подготовка мира запускается. Из нового EXE отдельно проверена компиляция сетевого компонента. / The repaired installation reached world preparation; the new EXE's runtime compiled the networking helper. Two-PC joining is not yet confirmed.

## Разные сборки при запуске со старого ярлыка / Build mismatch with an older shortcut

- RU: Уточнили, как открыть одну и ту же сборку из Setup. Обнаружение комнаты через Radmin на двух ПК наблюдалось; несовпадающий бинарник кооператива заблокировал вход. Первый запуск хоста из чистой копии Setup повторно прошёл на одном ПК.
- EN: Documented how to open the same installed Setup build on both PCs. Room discovery was observed across two PCs over Radmin; a mismatched co-op binary blocked joining. First-time hosting in a clean Setup copy passed again on one PC.

## Чек-лист теста на двух ПК / Two-PC playtest checklist

- RU: Исправлено отображение русской инструкции Setup. Добавлены шаги проверки входа, общего боя и продолжения на двух ПК, а также список безопасных данных для отчёта об ошибке. Проверка на двух ПК пока не заявлена.
- EN: Restored readable Russian Setup instructions. Added a checklist for joining, fighting, and resuming on two PCs, plus guidance on reporting errors without private data. This does not claim a two-PC pass.

## Переносимый Setup.exe / Portable Setup.exe

- RU: Один локальный EXE распаковывает собственную среду на базе проверенного PowerShell Microsoft. Проверены распаковка без ошибки длинного пути и установка по кнопке. Пакет мода не содержит Battle Brothers, сейвы, логи и ключи. Для установки требуется собственная GOG 1.5.0.15; прогон на двух ПК остаётся открытым.
- EN: One local EXE extracts its own verified Microsoft PowerShell runtime. The short-path extraction and the Install button passed. The mod package contains no Battle Brothers game files, saves, logs, or keys. An existing GOG 1.5.0.15 copy is required; two-PC testing remains open.

## Setup без Python / Setup without Python

- RU: Setup скачивает проверенный архив инструментов автора, сверяет хэши архива и обоих нужных файлов и восстанавливает 140 скриптов без Python. Автотест нажал «Установить» без заранее заданной папки инструментов и получил отдельную копию и ярлык.
- EN: Setup downloads the pinned upstream tool archive, verifies its hash and the hashes of both needed files, and reconstructs 140 scripts without Python. An automated Install click produced a separate copy and shortcut without an existing tools directory.

## Проверка содержимого патча / Patch content audit

- RU: Строки, совпадающие с оригиналом с точностью до отступов, теперь берутся из установленной копии. Все 140 файлов восстановились побайтово; дополнительная проверка не нашла в добавлениях трёх подряд содержательных строк из проверенных оригиналов. Публикуются только инструменты проверки, не созданный рецепт.
- EN: Lines matching stock code after whitespace normalization are read from the installed game. All 140 files matched byte-for-byte; the audit found no remaining three-line runs from the reviewed originals in the insertions. Only the tools are published, not the generated patch recipe.

## Проверка кнопки установки / Setup button verified

- RU: Автотест нажал «Установить» и проверил отдельную папку и ярлык. Добавлено описание Setup на русском и английском. Это исходники, не готовый дистрибутив.
- EN: An automated test pressed Install and verified the separate folder and shortcut. Added Russian and English Setup notes. This is source code, not a finished distribution.

## Локальная сборка Setup и исправление вылета / Local Setup staging and startup crash fix

- RU: Setup проверяет GOG 1.5.0.15, собирает отдельную папку из установленной копии и создаёт ярлык кооператива. Прогон проверил 91 игровой файл, 140 восстановленных локальных скриптов и запуск лобби. Файлы игры, сгенерированный рецепт и готовые бинарники не публикуются.
- EN: Setup validates GOG 1.5.0.15, assembles a separate copy from an existing installation, and creates a co-op shortcut. A local run verified 91 game files, 140 locally reproduced scripts, and lobby startup. Game assets, the generated recipe, and binaries are not published.
- RU: Сборка больше не зависит от пути разработчика. Исправлен вылет обеих ролей при загрузке мода: библиотека мода не полагается на старую C++-библиотеку игры. Оба клиента в папке Setup создали мир, сохранились и загрузились; защищённая передача мира прошла. Прогон на двух ПК остаётся открытым.
- EN: The build no longer depends on the developer's install path. The mod DLL avoids the game's older C++ runtime, fixing the startup crash in both roles. Both clients in the Setup folder created, saved, and reloaded a world; the protected world handoff passed. Two-PC testing remains open.

## Первый запуск хоста и проверка комплекта / First host startup and playtest staging

- RU: Первый хост автоматически готовит мир без заранее созданного сохранения. Лобби передаёт своё окно лаунчеру, не требуя открытого ChatGPT. На одном ПК повторно проверены общий бой, раздельные сейвы, отказ повреждённой копии и продолжение после перезапуска.
- EN: A first-time host prepares a world without a pre-existing save. The lobby supplies its own launcher window and does not require ChatGPT. The one-PC regression verified the shared battle, distinct saves, rejection of a damaged copy, and cold resume.
- RU: Проверено создание локального комплекта из 146 файлов. Действующая сборка не перезаписывается. Два физических ПК пока не проверены.
- EN: Local staging verified 146 files and refused to replace an active build. Two physical PCs have not yet been tested.

## Воспроизведение тестовых скриптов / Reproduce the local QA overlays

- RU: Инструмент создаёт локальный рецепт из проверенной копии. Он восстановил 140 скриптов побайтово и сверил SHA-256 исходных и новых файлов. В репозитории только инструмент, не рецепт и не файлы игры.
- EN: A tool creates a local reconstruction recipe from the reviewed copy. It reproduced 140 scripts byte-for-byte and verified input and output SHA-256 hashes. The repository includes only the tool, not the recipe or any game files.

## Продолжение после защищённого обмена / Resume after the protected handoff

- RU: Один локальный тест провёл защищённую сверку сохранений и затем запустил обе роли отдельно с согласованным ключом. У обоих восстановлены свои позиции, экипировка и завершённый патруль.
- EN: One local test linked the protected checkpoint negotiation to two independently launched roles using the agreed key. Both restored their own positions, equipment and completed patrol state.

## Продолжить из лобби / Resume from the lobby

- RU: «Продолжить» появляется, когда найдено подходящее сохранение хоста. Гость сверяет свою точку и версию перед запуском. Защищённое согласование проверено локально; отдельный запуск обеих ролей из согласованной пары прошёл. Полный сценарий продолжения из лобби на двух физических ПК ещё не проверен.
- EN: “Resume” appears when a matching host save exists. The guest checks their checkpoint and version before launch. The protected handshake was tested locally, and both roles restored the agreed pair independently. Full lobby-to-resume play on two physical PCs is not yet verified.

## Раздельное продолжение / Separate role resume

- RU: Два клиента могут загрузить сохранения одной сессии из раздельных запусков. На одном ПК проверены восстановление позиции, экипировки и патруля для каждого, а также отказ от устаревшей точки в протоколе.
- EN: Two separately launched clients can restore saves from one session. Position, equipment and patrol state were verified on one PC, and the resume protocol rejected an out-of-date snapshot.

## Продолжение только той же сессии / Resume only the same session

- RU: Сохранения хоста и гостя помечаются общей сессией и версией. Тест отверг поиск чужой сессии и другой сборки, после чего оба клиента загрузили свою часть последней согласованной пары.
- EN: Host and guest saves carry their shared session and build IDs. The test rejected lookups for the wrong session and build, then both clients restored their own latest agreed save.

## Видимый этап подключения / Show connection progress

- RU: Лобби различает объявление игры, подключение напарника, получение мира и запуск. При ошибке можно понять, где остановилась попытка, без открытия служебных логов.
- EN: The lobby distinguishes listing a game, accepting a peer, receiving the world and launching. If something fails, players can see where it stopped without opening debug logs.

## Проверка входа, боя, сохранения и перезапуска / Join, battle, save and restart regression

- RU: Один локальный тест соединяет защищённый вход, общий бой, перенос отдельного файла гостя и повторную загрузку обеих копий. Изменённый файл отклонён. После перезапуска у обоих восстановились свои отряды, позиции и экипировка. Это регрессия на одном ПК.
- EN: One local test covers protected entry, a shared battle, transfer of the guest's separate save, and a cold restart of both clients. A modified save was rejected. Both clients restored their own rosters, positions and equipment. This is a single-PC regression.

## Сквозной прогон входа, боя и сохранения / End-to-end join, battle and save

- RU: На одном ПК один тест провёл защищённый обмен, передачу реального тестового мира и два отдельных запуска. Оба клиента прошли общий патруль и бой, получили раздельные результаты и записали согласованную пару. Проверка не открывала внешних портов и не доказывает игру на двух ПК.
- EN: A single-PC integration test linked the protected handoff, transfer of a real QA world and separately launched clients. Both completed a shared patrol and battle, earned separate results and wrote an agreed pair of saves. The test did not expose external ports or demonstrate two-PC play.

## Проверенная сборка для второго ПК / Verified native build for a second PC

- RU: Один скрипт собирает файлы мода в Release x86, запускает пять тестов и сверяет SHA-256 подготовленных файлов. Проверен на Windows. Он не меняет текущую установку и не упаковывает игровые файлы.
- EN: One script builds the Release x86 mod binaries, runs five tests and verifies the hashes of the staged files. Verified on Windows. It does not modify the active installation or package game assets.

## Одно окно лобби / One lobby window

- RU: Повторное открытие Co-op возвращает к уже открытому лобби, а не запускает второй поиск на том же порту. Сигнал активации и блокировка второго экземпляра проверены в Windows.
- EN: Reopening Co-op returns to the current lobby instead of starting another search on the same port. Windows single-instance locking and activation signaling were tested.

## Одинаковая версия моста из разных папок / Reproducible bridge build

- RU: Две сборки Release в разных каталогах дали побайтово одинаковый мост при одинаковых исходниках и компиляторе. Путь к папке сборки больше не меняет отпечаток в этом проверенном варианте.
- EN: Two Release builds in different folders produced identical bridge binaries from the same source and toolchain. The build directory no longer changes the fingerprint in the verified setup.

## Видимость несовместимых игр / Show incompatible games

- RU: Игра с другим отпечатком видна в LAN-списке, но подключиться к ней нельзя. Панель объясняет, что надо обновить обе копии, вместо того чтобы бесконечно искать сервер.
- EN: A game with a different build fingerprint is visible but cannot be joined. The lobby explains that both copies must be updated instead of searching indefinitely.

## Поиск игр в LAN и через Radmin / LAN and Radmin game discovery

- RU: Host ждёт напарника, Join показывает игры подходящей версии. Адреса, порты и ключи вводить не нужно: адреса определяются локально, ключи не попадают в объявление и передаются по защищённому соединению. Проверены локальное обнаружение, передача с проверкой удостоверения и выбор установленного адаптера Radmin. Сквозная игра на двух физических ПК пока не проверена.
- EN: Host waits for a guest and Join lists compatible games. No manual IP address, port or key entry is needed: addresses are selected locally and keys are sent over a protected connection, not in discovery announcements. Local discovery, pinned handoff and the installed Radmin adapter were verified. End-to-end play on two physical PCs remains unverified.

## Остановка маршрута при обрыве / Stop movement when the peer disconnects

- RU: В тесте общей карты закрытие окна гостя остановило хозяина. Следующий запрос движения отклонён, существующие сохранения не изменились.
- EN: In the shared-map test, closing the guest client stopped the host. A later movement request was rejected and existing saves were untouched.

## Самостоятельный маршрут на карте / Independent route choice

- RU: Добавлен отдельный QA-режим выбора клетки на небольшом проверенном участке. Оба клиента приняли по два запроса через общий обработчик маршрута, дошли до разных клеток и увидели напарника. Проверены ограничения на границы, неизвестные клетки и состояния. Штатные встречи в этом режиме не включены, ручные клики и два физических ПК не проверены.
- EN: A separate QA mode accepts tile choices within a small reviewed area. Each client used the shared route handler twice, arrived at different tiles, and saw its partner. Bounds, undiscovered tiles and busy states are checked. Normal encounters are not enabled in this mode; manual input and two physical PCs remain untested.

## Выбор локального IPv4 / Local IPv4 selection

- RU: Панель предлагает только подходящие частные IPv4, уже назначенные этому ПК. При единственном варианте подставляет его. Проверка не открывает соединение и не отправляет адреса.
- EN: The panel now offers eligible private IPv4 addresses already assigned to this PC and autofills a single candidate. This check does not connect or send addresses.

## Создать или подключиться из меню / Host and Join actions from the menu

- RU: В окне Co-op появились кнопки Host и Join. Разрешённая привязка текущего профиля Windows направляет только два фиксированных действия в панель, ничего не подключая автоматически. Проверены обе роли в тестах и открытие окна гостя через Windows. Привязка удаляется отдельно.
- EN: The Co-op dialog now has Host and Join buttons. The optional current-user Windows handler forwards only two fixed actions to the panel, without auto-connecting. Both roles passed tests and the Join route opened its panel through Windows. The handler is separately removable.

## Кнопка Co-op для обычного меню / Co-op button for the standard menu

- RU: Добавлен локальный сборщик UI-мода из собственной копии игры. Кнопка «Co-op» использует стандартную рамку меню и открывает окно подготовки с тёмным фоном и читаемым текстом. Архив не запускает сеть и не устанавливает нативный мост. Исходная кнопка подтверждена в игре; исправленный стиль и архив проверены отдельно.
- EN: A local builder produces a UI mod from the player's own game. The “Co-op” button uses the standard menu frame and opens a dark, readable setup dialog. The archive does not start networking or install the native bridge. The initial button was confirmed in-game; the revised styling and archive were tested separately.

## Запуск двух меню на одном ПК / Open both menus on one PC

- RU: Один сценарий запускает две изолированные копии с меню LAN без настройки адресов и ключей пользователем. Автоматический прогон прошёл от меню до общего боя и согласованной записи пары сохранений.
- EN: One script starts the two isolated LAN-menu copies without manual address or key setup. Its automated regression completed the menu, shared battle, and agreed save writes.

## Параллельный прогон тестов / Parallel regression tests

- RU: Пять независимых тестов можно запускать одновременно через CTest. В релизе теперь выполняются те же проверки, что и в отладочной сборке. Все пять прошли на Windows в режиме Release.
- EN: Five independent tests can run together through CTest. Release builds now exercise the same checks as Debug. All five passed on Windows in Release mode.

## Кнопка локальной игры в тестовом меню / LAN button in the test menu

- RU: В подготовленной тестовой копии появилась кнопка «LAN Co-op (test)». Без нажатия обе копии остаются в меню. Отдельно запущенные хост и гость прошли от автоматической проверки обработчика кнопки до боя и согласованной записи сохранений на одном ПК. Два физических ПК и Radmin VPN ещё не проверены.
- EN: The prepared test copy now shows a “LAN Co-op (test)” button. Both clients stay in the menu without an action. Separately launched host and guest roles passed the automated button-handler test through battle and agreed save writes on one PC. Two physical PCs and Radmin VPN have not been tested.

## Панель закрытого теста / Private playtest panel

- RU: Добавлено отдельное Windows-окно с кнопками создания и подключения к тестовой игре. Обе роли прошли проверку параметров из панели без сети и без запуска игры. Это не кнопка в главном меню Battle Brothers; подключение на двух ПК пока не проверено.
- EN: Added a separate Windows panel with host and join controls. Both roles passed the panel's validation without using the network or starting the game. This does not add a Battle Brothers main-menu button; two-PC connectivity remains unverified.

## Проверка нанимателя внутри игры / In-game employer check

- RU: В тестовом сценарии оба клиента увидели одинаковый результат проверки нанимателя. Когда точное поселение для предложения не определено, штатный диалог не открывается и задание не принимается. Такой отказ проверен на двух клиентах одного ПК.
- EN: In the test scenario, both clients received the same employer check result. If no exact settlement can be identified for the offer, the normal dialog stays closed and no quest is accepted. This refusal was verified on two clients on one PC.

## Условия открытия переговоров / Negotiation prerequisites

- RU: Добавлены отдельные правила для будущего открытия штатных переговоров. Нужны два свежих согласия на одно предложение, доступное задание и открытое меню поселения нанимателя. Случаи отказа проверены отдельно от игры; штатный диалог ещё не подключён.
- EN: Added prerequisites for a future vanilla negotiation dialog: two fresh votes for the same open offer and the employer's settlement menu. Refusal cases were verified outside the game; the vanilla dialog is not wired up yet.

## Совместный выбор предложения / Shared contract choice

- RU: Гость может предложить хосту обсудить настоящее задание из списка. Оба голосуют за одно предложение; проверены согласие, отказ хоста и отказ гостя. Отказ гостя не открывает окно хоста. Голосование не принимает задание.
- EN: The guest can ask the host to discuss a real offer from the catalog. Both vote on the same offer. Agreement, host refusal and guest refusal were verified; guest refusal does not open a host prompt. The vote does not accept a quest.

## Проверка одинаковой сборки при соединении / Build match at connection time

- RU: В закрытом режиме ключи передачи мира и игры теперь привязаны к отпечатку сборки. Два локальных процесса с одним временным ключом и одинаковым отпечатком соединились; с разными отпечатками соединение не установилось. Для закрытого теста обновиться нужно обоим игрокам.
- EN: Private mode now binds the world-transfer and game keys to the build fingerprint. Two local processes with the same temporary key and fingerprint connected; different fingerprints prevented the connection. Both players must update for a private playtest.

## Проверка сохранения при раздельном запуске / Standalone checkpoint scenario

- RU: Добавлен `-JourneyAgreementDemo` для раздельного запуска хоста и гостя. Два локальных адреса успешно прошли сценарий; проверка запуска без сети приняла обе роли и отклонила отпечаток другого режима. Два физических ПК пока не проверены.
- EN: Added `-JourneyAgreementDemo` for separately launched host and guest roles. The scenario passed with two loopback addresses; the no-network preflight accepted both roles and rejected the fingerprint of a different mode. Two physical PCs are not yet tested.

## Согласование сетевого состояния в игре / In-game network-state agreement

- RU: Перед следующим сохранением тестовые клиенты сверяют также список бойцов гостя и версии доставленных сетевых данных. На одном ПК проверены запись и перезагрузка после передачи файла гостя, отказ при изменённой копии и возврат к предыдущей паре при несовпадении состояния. Сетевой тест дополнительно подтвердил, что в бою согласие на сохранение не принимается.
- EN: Before the next save, the QA clients also compare the guest roster and delivered data versions. Single-PC tests verified saving and reloading following guest-save transfer, rejection of a modified copy, and recovery of the previous pair after a disagreement. A network test also verified that consent is not accepted during battle.

## Сетевое состояние перед сохранением / Network state before saving

- RU: Сетевая часть мода теперь может сверить версию карты, список бойцов гостя и доставленные сетевые данные. Локальный тест проверил отказ при неподтверждённых данных и совпадение после доставки. Это проверка транспорта, ещё не проверка записи на диск.
- EN: The network layer can compare the map snapshot, guest roster and delivered data versions. The local test verified that unacknowledged data blocks the check and both roles match after delivery. This verifies transport state, not disk writes.

## Защита от запоздалого подтверждения / Late-consent protection

- RU: Контроллер сохранений не повторяет номер отменённой попытки в той же сессии. Тест на искусственных сохранениях проверяет, что старое подтверждение не проходит, а новое принимается. Защита проверена в контроллере, не в игре на двух ПК.
- EN: The save coordinator does not reuse an abandoned attempt number in the same session. A synthetic-save test rejects delayed consent and accepts fresh consent. This verifies the coordinator, not gameplay on two PCs.

## Согласование точки сохранения / Checkpoint agreement

- RU: В локальном QA-сценарии оба клиента подтверждают одну и ту же версию состояния карты до записи следующего сохранения. Совпадающая пара загрузилась после перезапуска; при несовпадении обе копии отказались писать новое сохранение, а предыдущая пара загрузилась. Сохранение на двух ПК и сбой диска в момент записи ещё не проверены.
- EN: In local QA, both clients confirm the same world snapshot before writing the next saves. The matching pair reloaded after a restart; a mismatch prevented both writes and the previous pair remained loadable. Two-PC saves and disk failure during writes are not yet tested.

## Проверка с неверным временным ключом / Wrong-key probe test

- RU: При разных временных ключах обе роли завершили проверку отказом. Неверный ключ не выдаётся за рабочее соединение.
- EN: With mismatched temporary keys, both roles rejected the probe. An invalid key is not reported as a successful connection.

## Проверка связи без игры / Connectivity check without the game

- RU: Добавлена проверка двусторонней связи короткими тестовыми сообщениями. Она не запускает игру и не читает сохранения. Проверены два локальных адреса, отказ от публичного адреса и предварительная проверка обеих частных ролей.
- EN: A two-way connectivity check exchanges short synthetic messages without starting the game or reading saves. Two loopback addresses, rejection of a public address, and both private-role preflights were verified.

## Проверка локального адреса / Local network address check

- RU: Перед сетевым запуском проверяется, принадлежит ли указанный частный адрес этому компьютеру. Проверка не открывает соединение. Реальный адрес тестовой машины принят, неназначенный и публичный адреса отклонены.
- EN: Before connecting, the launcher checks that the specified private address belongs to the current PC. The check opens no connection. It accepted the assigned test address and rejected both unassigned and non-private addresses.

## Единое имя при восстановлении / One checkpoint name for staging and loading

- RU: Запуск и игровое меню теперь получают имя из одного проверенного источника. Проверены три варианта имени до запуска и повторная загрузка второй точки на обоих клиентах.
- EN: The launcher and game menu now share one validated checkpoint name. All three supported names were checked before launch, and both clients reloaded the second checkpoint again.

## Восстановление после разрыва на карте / Recovery after a map disconnect

- RU: В локальном тесте гость вышел после сохранения второй точки. Хост обнаружил разрыв, обе пары остались неизменны. После полного перезапуска оба игрока загрузили последнюю пару с правильными позициями и отрядами. Это восстановление через перезапуск, не переподключение без выхода.
- EN: In the local test, the guest exited after the second checkpoint. The host detected the disconnect, and neither pair changed. After a full restart, both players restored the latest pair with the right positions and rosters. This is restart-based recovery, not an in-place reconnect.

## Автоматический выбор последней точки / Automatic latest checkpoint selection

- RU: Тест выбирает последнюю опубликованную пару и проверяет её до запуска. Повреждённая новая точка не вызывает молчаливого отката. На целой паре оба клиента автоматически восстановили второе поколение.
- EN: The test selects the latest published pair and verifies it before launch. A corrupt newest generation does not trigger a silent rollback. With an intact pair, both clients automatically restored the second generation.

## Сетевая копия второй точки / Network copy of the second checkpoint

- RU: Во втором архиве теперь можно использовать сохранение гостя, переданное по локальному шифрованному каналу. Изменённый байт отклоняется до записи архива. Оба клиента загрузили вторую пару, первая осталась нетронутой.
- EN: The second archive can use the guest's save delivered over the encrypted local connection. A one-byte modification is rejected before publication. Both clients restored the second pair while the first remained intact.

## Вторая точка сохранения / Second checkpoint

- RU: Поздняя пара после продолжения пути хранится отдельно от пары после боя. Исправлен тестовый запуск: при выборе второй точки меню теперь запрашивает правильные файлы. Оба клиента восстановили новые позиции, отряды и припасы; первая пара по-прежнему проходит проверку.
- EN: A later pair after further travel is stored separately from the post-battle pair. Fixed the test launcher so the menu requests the correct files when selecting the second checkpoint. Both clients restored the new positions, rosters, and resources; the first pair still verifies.

## Продолжение пути после патруля / Travel after the patrol

- RU: После сохранения боя оба отряда снова увидели друг друга на карте и продолжили путь в той же сессии. Поздний несохранённый шаг не переписал сохранение; холодный запуск восстановил предыдущую согласованную точку.
- EN: After saving the battle result, both companies saw one another on the map again and continued travelling in the same session. The later unsaved move did not replace the save; a cold restart restored the previous agreed checkpoint.

## Патруль в отдельных запусках / Patrol in separately launched roles

- RU: Хост и гость запустились независимо на двух локальных адресах и завершили один патруль. Для ручного варианта проверено совпадение сборки обеих ролей без сети.
- EN: Host and guest started independently on two loopback addresses and completed the same patrol. The manual variant passed matching-build preflight for both roles without opening a network connection.

## Пробное совместное задание: патруль / Trial co-op objective: patrol

- RU: Оба игрока приняли один пробный патруль, провели общий бой и после перезапуска восстановили выполненное задание. Отказ гостя отменяет патруль у обоих. Это отдельное задание мода: обычные контракты игры пока не принимаются совместно, дополнительной награды за патруль нет.
- EN: Both players accepted one trial patrol, fought together, and restored its completed state after restarting. The guest declining canceled the patrol for both players. This is a separate mod objective, not shared acceptance of vanilla contracts, and it grants no extra payout.

## Карточка предложения хоста / Host offer details

- RU: После выбора гость видит имя, номер и фракцию предложения из ответа хоста. Экран открывается после закрытия предыдущего окна. Проверены открытие, закрытие и последующий общий бой.
- EN: After selection, the guest sees the offer name, ID, and faction from the host response. The view waits for the previous window to close. Opening, closing, and the subsequent shared battle were verified.

## Выбор карточки на экране / Select an offer on screen

- RU: В автоматическом тесте вторая кнопка гостевого экрана запросила именно второе предложение. Хост вернул соответствующую карточку, затем оба клиента прошли бой. Это просмотр, не принятие контракта.
- EN: In the automated test, the second button on the guest screen requested the second offer. The host returned its matching data and both clients completed a battle. This is a preview, not acceptance.

## Запрос просмотра контракта / Contract preview request

- RU: На карте гость запросил конкретное предложение. Хост отклонил запрос старой версии и вернул точную карточку для актуальной. Запрос не принимает контракт и недоступен во время боя. Автоматический тест завершился общим боем.
- EN: On the campaign map, the guest requested a specific offer. The host refused the stale revision and returned the exact offer data for the current one. This request cannot accept a contract and is unavailable during combat. The automated test then finished a shared battle.

## Актуальный список на экране / Current offers on screen

- RU: Экран гостя открылся после получения новой версии и сразу показал 22 актуальных предложения. Снятое предложение не появилось снова. После закрытия экрана оба клиента завершили тестовый бой.
- EN: The guest screen opened after the new revision arrived and immediately showed 22 current offers. The withdrawn offer did not return. Both clients then finished the test battle.

## Чистый набор скриптов для запуска / Clean runtime script set

- RU: Каждый клиент получает только рабочие скрипты из каталога `scripts`, без резервных копий и промежуточных файлов. Оба клиента завершили локальный прогон. Предварительная проверка ручной сборки на двух ролях прошла без подключения к сети.
- EN: Each client stages only runtime scripts under `scripts`, excluding backups and intermediate build files. Both clients completed the local test. Both manual-test roles passed compatibility preflight without opening a network connection.

## Обновление каталога / Contract catalog refresh

- RU: В сетевом тесте гость принял новую версию списка с 22 предложениями вместо 23. Снятое предложение исчезло из сетевой копии, остальные совпали, повтор старой версии отклонён. Штатные контракты не менялись.
- EN: In the network test, the guest accepted a new catalog of 22 offers instead of 23. The withdrawn item disappeared from the replica, the remaining offers matched, and replaying the old revision was rejected. Native contracts were not modified.

## Гостевой экран предложений / Guest contract catalog screen

- RU: В тестовом сценарии гость увидел 23 предложения в десяти категориях на отдельном экране и закрыл его штатной кнопкой. После закрытия оба клиента прошли общий бой. Принятие контрактов ещё не подключено.
- EN: In the test scenario, the guest opened a dedicated read-only screen listing 23 offers in ten categories and closed it with the native button. Both clients then finished a shared battle. Contract acceptance is not implemented.

## Список контрактов только для чтения / Read-only contract offer catalog

- RU: Гость получил 23 текущих предложения хоста. Список сверяется и хранится отдельно, не изменяя контракты в его игре. Интерфейс и совместное принятие заданий пока не подключены.
- EN: The guest received all 23 current offers from the host. The catalog is validated and cached separately without changing the guest's own contracts. A player-facing UI and co-op contract acceptance are not wired up yet.

## Промежуточные позиции на карте / Intermediate map positions

- RU: На расширенном тестовом маршруте оба клиента увидели один и тот же маркер напарника на стартовой, промежуточной и конечной клетках. Затем прошли общий бой. Холодная загрузка восстановила разные конечные позиции, отряды и припасы.
- EN: On the extended test route, each client tracked its partner's marker through the starting, intermediate, and final tiles. A shared battle followed. A cold restart restored each company's distinct final position, roster, and supplies.

## 2026-12-16 · Экспериментальный прототип / Experimental prototype

| Что проверено (RU) | What was verified (EN) |
| --- | --- |
| Два раздельных клиента на одном ПК подключаются с одинаковым исходным миром; образы сравниваются по SHA-256 после зашифрованной передачи. | Two separate clients on one PC connect with the same starting world; save images are checked with SHA-256 after encrypted transfer. |
| У обоих игроков свой отряд. На тестовом маршруте маркер напарника появляется до движения и обновляется по новым координатам. | Each player has their own company. On the test route, the partner marker appears before movement and updates to the new coordinates. |
| Оба могут согласиться на встречу или отклонить её. Отказ не запускает бой и не выдаёт добычу. | Both can accept or decline an encounter. Declining prevents combat and grants no loot. |
| Прошли два последовательных боя в одной сессии, а также отдельные проверки отрядов 3+4 и 4+4. Проверены ходы обоих игроков, штатный ИИ и отдельные доли добычи. | Two consecutive battles in one session passed, as did separate 3+4 and 4+4 roster tests. Both players' turns, native AI, and individual loot shares were verified. |
| Гость нанял бойца и купил тестовый товар штатными обработчиками игры. Деньги хоста не списались; новичок и товар сохранились у гостя. | The guest hired a fighter and bought a test commodity using native game handlers. The host was not charged; the recruit and goods persisted in the guest save. |
| При расхождении состояния после боя оба клиента отказались выдавать добычу и сохранять результат. Потеря связи в бою останавливает прогон. | A post-battle state mismatch prevented loot and a result save on both clients. Loss of the peer during combat stops the run. |
| Сетевую копию сохранения гостя приняли в архив пары; копию с изменённым байтом отклонили. После перезапуска у игроков восстановились свои позиции, здоровье, экипировка и ресурсы. | A network-delivered guest save was accepted into the pair archive; a copy with one altered byte was rejected. Fresh clients restored their own positions, health, gear, and resources. |

Проверка на двух физических компьютерах, свободная кампания и сохранение в любой момент сессии не подтверждены. Это локальные автоматизированные тесты, а не релиз.

Two physical computers, unrestricted campaign play, and saving at arbitrary points in a session are not verified. These are local automated tests, not a release.
