# Статус проекта и план / Project status and roadmap

[Русский](#русский) · [English](#english) · [Главная / Home](README.md)

## Русский

Цель: два игрока в одной кампании Battle Brothers с отдельными отрядами. Целевая версия игры: **GOG 1.5.0.15, Windows x86**. Ниже я отделяю то, что проверено в игре, от прототипов и планов.

### Что уже добавлено и проверено

| Возможность | Что подтверждено |
| --- | --- |
| Локальный кооператив | Создание и поиск игры, общая карта, отдельные отряды и кошельки, совместный бой и восстановление после загрузки проверены на двух клиентах одного ПК. |
| Бой и управление | В ограниченных сценариях проверены раздельное управление бойцами, движение по клику, ожидание и завершение хода, зум карты. |
| Бой в руинах и личный контракт (v9) | Оба клиента завершили тот же бой. В контрольном прогоне после сдачи владелец получил 330 крон один раз без перезапуска. Кошелёк и отдельное задание напарника от выплаты не изменились. |
| Перепродажа (v9) | В разных прогонах продавали и хост, и гость. Второй игрок купил именно проданное изношенное копьё в том же городе; предмет не задвоился. Проверен один тип предмета, не весь ассортимент. |

### Локальная разработка после v9 Preview

Последний прогон: [боевые кнопки, отход и рассинхрон вражеского ИИ](docs/COOP_COMBAT_VALIDATION_2026-12-19.md).

Проверено на двух клиентах одного ПК. Эти изменения ещё не опубликованы в установщике.

- **Ctrl-атака на нейтралов.** Отказ не запускает бой; после согласия обеих сторон клиенты входят в один бой и подтверждают штатные ходы ИИ. Проверены возврат после бегства нейтралов и повторная атака на тот же выживший отряд. В отдельном тесте обработки победы хост удалил только побеждённый отряд, один раз. Исходы в этих проверках вызывались средствами теста: они не подтверждают естественное бегство от морали или расчёт трофеев в таком бою.
- **Отход гостя.** Трое бойцов гостя вышли через край поля и вернулись живыми на карту, без выплаты. Хост остался в том же бою и штатной командой передал ход следующему бойцу. Отдельный прогон подтвердил общий отход обеих компаний; окончание боя хостом после ухода гостя этим не проверялось.
- **PvP.** Ctrl-атака на второго игрока ещё не поддерживается.

### Что уже есть в коде, но ещё не готово для игры

- **Общие трофеи.** На двух локальных клиентах проверен контрольный бой: штатное окно открылось у обоих, каждый получил свой тестовый предмет и сохранил его после перезапуска без дублей. Обычные бои, больше типов предметов, повторные бои и разрыв связи ещё надо проверить.
- **Совместные контракты.** На тестовом стенде оба игрока могут явно подтвердить одно задание. Такой выбор не затрагивает личные контракты. На двух клиентах одного ПК один штатный общий контракт уже дал по одной выплате после обычной сдачи. Другие типы контрактов и начисление без окна сдачи ещё не проверены.

### Что дальше

1. Стабилизировать начатые сценарии: бои без зависаний, общий экран трофеев без дублей, личные и совместные задания с раздельными выплатами.
2. Расширить общий рынок: передавать больше типов предметов, обновлять список и сохранять сделки после перезапуска.
3. Пройти те же сценарии на двух физических ПК через LAN и Radmin VPN. Подготовить одинаковый Setup v9 для обоих игроков после проверок.
4. После стабилизации расширять кампанию до возможностей одиночной игры: больше контрактов и особых локаций, арена, путешествия, отдельные бои и подкрепления.

**Статус релиза:** [v9 Preview опубликован](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/releases/tag/v9-preview); стабильная v9 ещё не выпущена. Результаты на двух локальных клиентах не заменяют проверку на двух физических ПК.

[Исходники v9](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/tree/v9-development) · [Сценарии приёмки v9](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/blob/v9-development/V9_ACCEPTANCE.md)

## English

The goal is two players in one Battle Brothers campaign, each with a separate company. Target game version: **GOG 1.5.0.15, Windows x86**. The sections below distinguish in-game results from prototypes and planned work.

### Implemented and verified

| Feature | What was verified |
| --- | --- |
| Local co-op | Hosting and finding a game, a shared map, separate companies and funds, joint combat, and save recovery were tested with two clients on one PC. |
| Combat and controls | Separate ownership of fighters, click-to-move, wait/end turn, and map zoom were tested in limited scenarios. |
| Ruins battle and a personal contract (v9) | Both clients finished the same battle. In the focused test, the owner received 330 crowns once upon turn-in without restarting. The partner's wallet and separate quest were unaffected by the payment. |
| Resale (v9) | The host and guest each sold in a separate run. The other player bought the same worn spear in the same town, with no duplicate. One item type was tested, not the whole range. |

### Local development after v9 Preview

Latest run: [combat buttons, withdrawal, and the enemy AI desync](docs/COOP_COMBAT_VALIDATION_2026-12-19.md#english).

Verified with two clients on one PC. These changes are not in the published installer yet.

- **Ctrl-click attacks on neutrals.** Declining did not start a fight. After both players consented, they entered the same battle and confirmed stock AI turns. Returning after the neutrals fled and attacking the same surviving party again were tested. In a separate victory-settlement test, the host removed only the defeated party, once. The test harness triggered the outcomes; natural morale-driven flight and battle loot were not verified in these cases.
- **Guest withdrawal.** Three guest fighters left through the map edge and returned alive without a payout. The host stayed in the same battle and used the stock command to advance to the next fighter. A separate run confirmed joint withdrawal; it did not confirm the host finishing the fight after the guest leaves.
- **PvP.** Ctrl-click attacks on the other player are not supported yet.

### In source, not ready for players

- **Shared loot.** In a focused game test with two local clients, both opened the stock loot screen, received different fixture items, and retained exactly one each after restarting. Regular battles, broader item coverage, repeat encounters, and disconnects still need testing.
- **Joint contracts.** In standalone tests, both players can explicitly opt into the same contract without enrolling in each other's personal contracts. One stock shared contract paid each player once after normal turn-in on two clients on one PC. Other contract types and automatic payment without the turn-in screen remain unverified.

### Planned next

1. Stabilize the features already underway: battles without stalls, a common loot window without duplicates, and personal and joint quests with separate payouts.
2. Expand the shared market to more items, refresh listings, and preserve trades across restarts.
3. Repeat the checks on two physical PCs over LAN and Radmin VPN. Prepare one matching v9 installer for both players after verification.
4. Once the core is stable, work toward single-player parity: more contracts and special locations, the arena, travel, independent battles, and reinforcements.

**Release status:** [v9 Preview is published](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/releases/tag/v9-preview); stable v9 has not been released. Testing on two local clients is not a substitute for testing on two physical PCs.

[v9 source](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/tree/v9-development) · [v9 acceptance checklist](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/blob/v9-development/V9_ACCEPTANCE.md)
