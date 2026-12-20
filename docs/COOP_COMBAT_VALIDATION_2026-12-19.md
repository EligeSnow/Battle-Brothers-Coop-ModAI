# Проверка кооперативного боя / Co-op combat validation — 2026-12-19

## Русский

Проверки в игре ниже сделаны **на одном ПК с двумя клиентами**, не на двух физических ПК.

| Сценарий | Результат |
| --- | --- |
| Нападение врага на гостя | Локально подтверждён вход в бой после нападения бандитов на гостя. |
| Вступление в бой и отход | В проверенных сценариях напарник вошёл с края поля; отдельный отход оставляет второй отряд в бою. Оба отряда возвращались на карту в отдельном прогоне. Это не охватывает все исходы. |
| Вмешательство в сражение NPC | Локально проверены вход и первый ход в ограниченном сценарии. Полный цикл до окончания не подтверждён. |
| Боевые кнопки | В одном сражении с 8 бойцами у каждой стороны игроков и 16 пассивными целями совпали 26 команд: по 12 кнопок и одной смене оружия за каждую роль. Это 24/166 проверок активных кнопок, не полное покрытие. |
| ИИ противника | В отдельном прогоне с активным ИИ хост и гость выбрали разные удары кинжалом. Бой остановился после расхождения. Подготовка протокола с расчётом на хосте прошла модельные тесты, но не подключена к живому бою. |
| Ctrl против второго игрока и два физических ПК | PvP не подтверждён. LAN/Radmin на двух ПК остаётся отдельной проверкой. |

Пассивные противники включены **только** в тесте кнопок. Перечень из 83 активных кнопок на роль (63 оружие/щиты, 13 предметы, 7 активные перки) — план покрытия, а не список уже пройденных действий. Ни этот перечень, ни модельные тесты не доказывают, что обычный ИИ синхронизируется.

## English

The gameplay checks below used **two clients on one PC**, not two physical PCs.

| Scenario | Result |
| --- | --- |
| Enemy attacks the guest | A local run confirmed battle entry after bandits attacked the guest. |
| Reinforcements and withdrawal | In the tested cases, an ally entered at the field edge, and one company could withdraw while the other stayed. A separate run returned both companies to the world map. This does not cover every outcome. |
| Entering an NPC battle | Entry and the first turn were observed in a limited local scenario. Full settlement was not confirmed. |
| Combat buttons | One fight with eight fighters per player and 16 passive targets produced 26 matching commands: 12 combat buttons and one weapon swap per role. That's 24 of 166 active-button cases, not full coverage. |
| Enemy AI | In a separate run with normal AI enabled, the clients chose different dagger attacks and combat stopped on divergence. A host-authoritative protocol passed model tests but is not connected to live combat yet. |
| Ctrl versus the other player and two physical PCs | PvP is not verified. LAN/Radmin on two PCs remains a separate acceptance test. |

Passive targets are **test-only**. The list of 83 active buttons per role (63 weapon/shield, 13 items, seven active perks) describes coverage targets, not verified gameplay. Neither the catalogue nor the model tests prove that normal enemy AI stays synchronized.
