# v9: критерии готовности / Release gates

Это список проверок, а не список уже работающих возможностей.  
This is an acceptance checklist, not a feature announcement.

| RU | EN |
| --- | --- |
| Обычный вход в логово с карты через клик. Ближайший напарник видит приглашение с названием места; отказ или отсутствие второго игрока не открывает одиночную копию боя. | Click a hostile site from the campaign map. The nearby partner gets an invitation naming that site. Declining or having no partner must not open a second solo encounter. |
| Одна привязка боя, одно поле, один состав и экипировка гарнизона; оба отряда управляют только своими бойцами. Проверить полный раунд с живым штатным ИИ, не только загрузку. | Match the encounter assignment, battlefield, garrison and equipment. Each company controls only its own fighters. Verify a full round with stock AI, not just spawning. |
| Победа подтверждается на двух клиентах. Владелец обычного контракта возвращается к работодателю; выплата ровно один раз, контракт другого игрока не меняется. После загрузки руины не оживают. | Both clients agree on victory. The ordinary contract holder returns to the employer for exactly one payment; the other contract is untouched. Reload must not resurrect the site. |
| Позднее подкрепление входит с проверенного края без перезапуска боя. Тот, кто в другом бою, не назначается одновременно в эти руины. | Late reinforcements enter at the validated edge without restarting combat. A company already in another fight cannot also be assigned here. |
| Отход из зоны контроля обычным кликом по клетке: проверять попадание, промах, урон щиту, остановку и гибель; результат одинаков на двух клиентах. | Leave enemy control with normal tile clicks. Verify a hit, miss, shield damage, interrupted movement and death on both clients. |
| Три вида маркеров движутся на обеих глобальных картах: враг, нейтральный отряд, чудовище. Маркер не раскрывает туман и не превращается в два объекта после перезагрузки. | Both campaign views show moving hostile, neutral and beast parties, without revealing fog or duplicating markers after reload. |
| Отдельно проверить обычные контракты с особыми условиями, бои вне руин, арену, корабли, события, инвентарь, прогрессию и сохранения. Тест на одном ПК не заменяет проверку двух ПК. | Test scripted contracts, roaming encounters, arena, ships, events, inventory, progression and saves separately. Two clients on one PC do not replace two-PC testing. |

Базовый тест прототипа руин проверяет совпадение структуры штатной карты,
состава, позиций, здоровья и оружия гарнизона. Это не заменяет тест
контрактного результата или входа из обычной кампании.

The initial ruins prototype checks the stock battlefield, garrison classes,
positions, health, and equipment on two clients. This does not substitute for
campaign entry or contract settlement verification.

## Что проверено / What has been verified

- RU: На двух клиентах одного ПК прошли приглашение с карты, бой в штатных бандитских руинах, согласованную победу и сохранение. После холодного запуска руины не вернулись, у игроков остались свои бойцы, экипировка и задания. В длинном прогоне проверки запас здоровья гарнизона был снижен только в тестовом сценарии.
- EN: Two clients on one PC tested the campaign invitation, a stock bandit ruin, an agreed victory, and the shared checkpoint. On cold restart the cleared ruin stayed gone, with separate fighters, gear, and contracts retained. Defender HP was lowered in the disposable end-to-end fixture only.

- RU: Две чистые установки тестового кандидата дали одинаковый отпечаток. В установленном кандидате гость увидел движение врагов, нейтралов и зверей. Эти отображения ещё не заменяют взаимодействие с отрядами.
- EN: Two clean candidate installs produced the same compatibility fingerprint. The installed guest saw visible hostile, neutral, and beast parties move. These map observations do not implement interactions with those parties.

- RU: Для одного проверенного бандита обычный клик вызвал штатную реакцию: попадание остановило отход, блок щитом позволил перейти на соседнюю клетку. Проверены два локальных клиента; остальные противники и сочетания не заявлены.
- EN: Normal tile clicks triggered stock reactions from one reviewed brigand: a hit stopped disengagement and a shield block allowed the adjacent move. This was verified on two local clients, not across all enemies and combinations.

- RU: После загрузки проверена штатная выплата хосту ровно один раз; задание и деньги гостя не изменились после выплаты. Без перезапуска выплата ещё не подтверждена.
- EN: After cold resume, the stock employer paid the host exactly once, with the guest's contract and balance unchanged by that payment. Turn-in without a restart has not been verified.

- RU: Это не релиз v9. Отдельно проверяются устойчивость ИИ, варианты боёв и игра на двух физических ПК; полный перенос одиночной кампании не завершён.
- EN: This is not a v9 release. AI stability, additional battle variants, and two physical PCs are separate checks; full single-player campaign parity is unfinished.

## Общие задания, добыча и рынок / Shared contracts, loot, and market

| Проверка | Acceptance check |
| --- | --- |
| Личные задания прогрессируют независимо. Если оба явно приняли один и тот же заказ, каждое подтверждённое завершение платит обоим по их условиям ровно один раз. Помощь в бою сама по себе не даёт контрактной выплаты. | Personal contracts advance independently. When both explicitly accept the exact same offer, the confirmed completion pays each owner once under their own terms. Helping in battle does not enroll a player. |
| Оба видят один список предметов. Два запроса на один предмет дают одну выдачу, а полный инвентарь не убирает предмет из доступных. Проверить переподключение при незавершённой выдаче. | Both players see one item list. Simultaneous claims yield one item; a full inventory leaves it available. Check reconnect during an unfinished claim. |
| Второй игрок видит и покупает именно предмет, проданный первым, на рынке того же города. После продажи и покупки проверить оба кошелька и отсутствие копии, включая обратные роли и переподключение. | The second player sees and buys the exact item sold by the first at the same town's market. Verify both wallets and no item duplication, including reversed roles and reconnect. |

RU: Правила общих заданий и выбора трофеев пока прошли только отдельные тесты без игрового интерфейса. [Рыночный QA-прототип](V9_MARKET_PROBE.md) прошёл один сценарий с копьём на двух локальных клиентах, но не включён в установщик.

EN: Shared-contract and loot-claim rules have passed standalone tests, without a game UI. The [market QA prototype](V9_MARKET_PROBE.md) passed one spear handoff on two local clients; it is not included in the installer.


### Сдача личного задания без перезапуска / Live personal contract turn-in

RU: Контрольный прогон без исправления подтвердил ошибку: оба клиента победили и записали парный чекпоинт, но контракт остался Running после удаления цели. С исправлением оба локальных клиента завершили отдельный бой в руинах, согласовали результат и записали второй чекпоинт; штатный контракт перешёл из Running в Return и при сдаче выдал владельцу 330 крон один раз. У гостя отдельная доставка и кошелёк не изменились после расчёта. Это один контрольный сценарий с пониженным здоровьем врагов только в QA, не проверка боя нормальной сложности, совместной выплаты, гостя как владельца задания или двух физических ПК. Установщик не менялся.

EN: The baseline reached victory and a paired checkpoint, but the contract remained Running after the target was retired. With the fix, two clients on one PC agreed on victory and wrote the second checkpoint; the ordinary contract advanced to Return and paid its owner 330 crowns once. The guest's separate courier contract and wallet were unchanged by payment. This focused case lowers enemy health in QA only. It does not certify normal combat balance, dual payout, guest ownership, or a two-PC run. No installer changes.
