# Статус проекта / Project roadmap

[Русский](#русский) · [English](#english) · [Главная / Home](README.md)

## Русский

[Полная карта из 59 функций на главной странице](README.md#карта-готовности-по-функциям) содержит предыдущие и новые требования; ниже — сводка по семи блокам. Историческая проверка не заменяет проверку V29.

Цель: совместная кампания Battle Brothers с двумя независимыми отрядами на общем игровом мире. V29 — предварительная версия, не гарантия всех механик.

| Блок | Подтверждённое состояние | Что ещё не доказано |
|---|---|---|
| 1. Бой, соединение и позднее вступление | Реальный обычный бой V29: гость начал, хост вошёл позже; команды обоих, победа, штатный выход и удаление побеждённого отряда. | Полный перечень вариантов оружия, лечения, смены предметов, отступления, всех биомов; одиночные исходы и восстановление после разрыва. |
| 2. Арена | V29: четыре реальные совместные победы с разделённой выплатой, три в первый день, отказ в четвёртом, сброс лимита на следующий день и возврат на карту. | Все турнирные варианты, поражения, отмены, спутник-распорядитель, призывы друида на арене. |
| 3. Дополнительные механики и перки | В v10.0.1 дополнительные перки, изменённый «Одинокий волк», друид и совместные призывы на арене включены. Парное оружие и смена основной руки доступны в поддерживаемых сценариях кампании; допуск всех вариантов остаётся ограниченным. V13d: реальные парные атаки без разрушения, целевой бой с поддержкой друида/лютни и сохранением HP. | Полный перечень навыков, перков, UI, пар оружия и вариантов исхода боя не подтверждён; разрушение оружия внутри пары пока безопасно отклоняется без изменения состояния. |
| 4. Кампания, мировые события и баланс | Существуют штатные и моделируемые сценарии синхронизации, включая кризисы. | Полный нативный цикл кризиса, составы и баланс в разных состояниях кампании, сложные вражеские маршруты. |
| 5. Экономика, контракты и личная прогрессия | V29: отдельный опыт шести участников, реальное разделение трофеев и денег, запись обоих парных сейвов и их холодная загрузка после полного перезапуска; сверены опыт и экипировка всех шести. | Все контракты и торговые предметы, личная репутация, цели отряда, спутники и их эффекты, долгосрочная кампания. |
| 6. Интерфейс и устойчивость | Проверены конкретные штатные маршруты боя, меню, возврата на карту и управления своими бойцами. | Полная матрица визуального поведения, потеря/возврат соединения, все ошибки, одновременные сценарии. |
| 7. Сетевой режим и установка | Обе роли V29 подтверждены на двух локальных клиентах одного ПК; мод-only Setup и ручной ZIP собраны из одной проверенной версии; обе отдельные установки (124 файла каждая), аудит, восстановление файла и удаление с сохранением профилей подтверждены. | Физические два ПК (экспериментальный Radmin-only, ровно один проверенный адаптер на каждом ПК), произвольная LAN, совместимость иных установок, цифровая подпись, запуск через графический Setup и дополнительные варианты восстановления. |

Холодная загрузка текущей пары после полного перезапуска, соответствие Setup и ручного ZIP, аудит установки, восстановление проверяемого файла и удаление с сохранением профилей подтверждены. Код Setup запускался без графического интерфейса; полные GUI-сценарии и физический Radmin не проверены. Публикация DEV Preview не равна стабильному выпуску.

### Далее

1. Контроль физического соединения по экспериментальному Radmin-маршруту на двух ПК и проверка обоих направлений хоста.
2. Дополнительные нативные сценарии позднего вступления, одиночного боя, отказа, поражения и разрыва.
3. Расширение регрессионной матрицы боевых эффектов, навыков, предметов и арены.
4. Полные циклы кампании, кризисы, долгосрочная экономика, репутация, цели и спутники.
5. Стабилизация установщика, интерфейса и документации перед стабильным релизом.

## English

[Full 59-feature readiness map on the home page](README.md#feature-readiness-map) retains earlier and new requirements; the seven-area summary follows. Historical tests do not substitute for V29 verification.

Target: two independent companies sharing a Battle Brothers campaign. V29 is a scoped development preview, not a feature-complete guarantee.

| Area | Verified scope | Remaining validation |
|---|---|---|
| 1. Combat, connection, late joining | Real V29 ordinary battle, guest starts, host joins later, both act, win, return to world and retire defeated party. | Full weapons/consumables/swap/retreat coverage, biomes, solo outcomes, disconnect recovery. |
| 2. Arena | Four real V29 co-op wins with split rewards, three on day one, same-day fourth request rejected, quota reset and day-two victory, world return. | All tournaments, failures, cancellations, Arena follower and druid summons. |
| 3. Extra abilities and perks | v10.0.1 enables extra perks, revised Lone Wolf, Druid and cooperative Arena summons. Dual wield and main-hand exchange are available in supported campaign scenarios; unrestricted release gates remain closed. V13d actual nonbreaking paired attacks and targeted Druid/Lute support with HP persistence. | Full ability, perk, UI, weapon-pair and outcome matrix remains unverified; paired-weapon destruction currently fails closed without mutation. |
| 4. Campaign events and balance | Stock and modeled synchronization scenarios, including crisis logic, exist. | Full native crisis lifecycle, scaling, diverse enemy routes and campaign states. |
| 5. Economy and personal progression | V29 six actors' individual XP, actual split loot/funds, both paired save files written and cold loaded after both clients restarted, exact six fighters' XP and equipment matched. | All contract/market paths, personal renown/ambitions, retinue and follower effects, long-term campaign. |
| 6. UI and resilience | Specific stock battle/menu/world-return and owned-fighter controls verified. | Full visual matrix, reconnection, all failure and concurrency paths. |
| 7. Networking and installation | V29 both role orientations verified on two clients on one PC; mod-only Setup and manual ZIP built from the same pinned version; both isolated installs (124 files each), audit, targeted repair and removal with profiles preserved passed. | Physical two-PC experimental Radmin-only route (one verified adapter per PC), generic LAN, alternative install versions, signature, Setup GUI launch and exhaustive recovery. |

Cold reload of the exact current paired save after complete restart, Setup/manual ZIP parity, isolated install/audit/targeted repair/removal with profiles preserved are confirmed. Setup's install code ran without GUI; full GUI scenarios and physical Radmin remain untested. A DEV Preview is not a stable release.

[Home](README.md) · [Installation](SETUP.md)

## v10.0.1 DEV: следующий этап / Next steps

- **Блоки 1–3, 7: частично подтверждены / scoped native evidence.** V13d current: ordinary reverse-role battle, paired save, lethal stock poison, fresh start both local roles, targeted wounded Arena support and targeted lute/bow break. Historical V9b: daily Arena quota/day reset and rank thresholds 25/50 (private seeded counters), full ordinary bilateral/cold evidence. These distinct manifests are not interchangeable.
- **Следом / next:** Fog against a real ranged opponent; passive Last Bloom; actual ordinary wounded HP persistence; shield and recoverable drop handling; true dual-weapon destruction (currently fail-closed); ordinary destruction/defeat, all biomes and weapon families; Arena XP persistence, all perk/role combinations, physical Radmin between two PCs. Preserve existing rows in the feature matrix and keep prior results/limitations separate. No PvP.
