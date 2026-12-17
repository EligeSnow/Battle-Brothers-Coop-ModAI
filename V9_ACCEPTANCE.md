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
