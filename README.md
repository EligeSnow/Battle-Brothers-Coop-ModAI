# Battle Brothers Co-op v10 — DEV Preview

[Русский](#русский) · [English](#english) · [Установка / Installation](SETUP.md) · [Карта готовности](#карта-готовности-по-функциям) · [Feature map](#feature-readiness-map) · [Дорожная карта / Roadmap](ROADMAP.md)

> Предварительная версия для тестирования / Experimental preview. Не стабильный релиз / Not a stable release.

**[Скачать V10 DEV pre-release / Download](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/releases/tag/v10.0.0-pre-release)** · [Установка и зависимости / Install & dependencies](SETUP.md)

## Русский

Battle Brothers Co-op — неофициальный мод для игры вдвоём в одной кампании с отдельными отрядами и кошельками. Целевая версия — лицензионная **Battle Brothers GOG 1.5.0.15 с 32-битным игровым EXE (Windows x64 для прилагаемых требований Node/PowerShell)**. Проект не распространяет игру, её оригинальный EXE, DLC или ресурсы. Мод и его сетевой компонент устанавливаются в отдельную проверяемую копию на основе ваших локальных файлов игры; оригинальная установка и сохранения не перезаписываются.

### Что подтверждено на V29

Проверки ниже выполнены в настоящей игре на двух изолированных локальных клиентах одного ПК, а не только на моделях.

- Оба клиента способны создавать игру и подключаться: проверены обе перестановки ролей, загрузка одного мира, штатный выход и возврат в главное меню.
- Обычный бой: гость начал сражение, хост присоединился позже. Оба управляли своими бойцами, завершили бой победой и вернулись на карту. Награда 60 крон разделилась по 30 каждому; каждый получил отдельный реальный трофей. Опыт шести участников и экипировка после штатного пополнения боеприпасов зафиксированы, оба файла парного сохранения записаны. После полного перезапуска точная пара была загружена; все шесть бойцов, их опыт и снаряжение совпали с послебоевым снимком.
- Арена: четыре совместных победы, три обычных боя в первый день, отказ в четвёртом в тот же день и новая победа после сброса лимита на следующий день. Обоим начислены выплаты, подтверждён выход на карту и из игровой сессии.

**Не путайте эти проверки с подтверждением работы на двух физических ПК.** Предусмотрен явно запускаемый пользователем экспериментальный маршрут Radmin VPN, который требует ровно один проверенный адаптер Radmin. Физическое соединение не проверено; произвольная LAN-сеть не гарантируется. Дополнительные перки и изменённый «Одинокий волк», полноценная ветка друида (призыв, боевые эффекты и арена), активные парные удары и смена оружия через соответствующий новый механизм недоступны: их производственные допуски выключены. Некоторые эффекты друида и лютни ранее проходили целевые проверки; это не полный цикл на V29. Полное оружейное покрытие, кризисы, контракты, спутники, события, биомы и варианты боевых исходов не заявляются проверенными. PvP не поддерживается.

### Карта готовности по функциям

✅ V29 = подтверждён конкретный сценарий в настоящей игре текущей сборки или установщике; 🟡 частично = проверялись отдельные варианты, в том числе в старых версиях; 🧪 разработка = исходники, модели или отключённый функционал; ⬜ впереди = запланировано или ещё не подтверждено; ⛔ не поддерживается. Ни одна строка не означает, что весь блок закрыт. Исторические результаты v9 сохранены в [предыдущей карте](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/blob/621788/README.md).

#### 1. Бой и управление

| Функция | Статус | Что сделано / чего не хватает |
| --- | --- | --- |
| Совместный пошаговый бой | ✅ V29 | V29: обычный бой до победы, каждый управлял своими бойцами. |
| Ходы вражеского ИИ | 🟡 Частично | Штатные ходы прошли в реальном бою V29; все ветки ИИ не покрыты. |
| Бой во вражеских локациях | 🟡 Частично | Руины проверялись в v9; полный повтор для лагерей, убежищ и иных локаций на V29 открыт. |
| Позднее вступление | ✅ V29 | V29: гость начинает, хост отказывается от общего старта и вступает позже; бой завершён. |
| Все направления вступления, одиночные и раздельные бои | 🟡 Частично | Ранее проверялись отдельные сценарии; нужны оба направления, далёкий союзник, отказ, NPC-нападения, NPC против NPC и независимые исходы. |
| Уведомления и размещение подкрепления | 🟡 Частично | Поздний вход V29 работает в проверенном сценарии; блокировка на загрузке, появление за союзником и все варианты нуждаются в проверке. |
| Хоткеи, движение, Wait Turn | 🟡 Частично | F, пробел, ожидание и клики проверялись ранее; V29 подтвердил отдельное управление; полная матрица открыта. |
| Отход, зона контроля, ответные удары, Footwork | 🟡 Частично | Ранее были локальные проверки отхода, Footwork и ударов; все исходы текущего билда требуют регрессии. |
| Оружие ближнего боя и щиты | 🟡 Частично | Ранее были прогоны разных семейств и Split через пустую клетку; полная матрица V29 не подтверждена. |
| Луки, арбалеты, метательное оружие, пращи | 🟡 Частично | Ранее проверялись выстрелы, перезарядка, праща и метательные атаки; все типы попаданий, щиты и дистанции открыты. |
| Инвентарь, обмен оружия, боеприпасы и расходники | 🟡 Частично | Точная экипировка после штатного пополнения подтверждена V29; все боевые обмены, гранаты, зелья и прочие расходники не покрыты. |
| Собаки и волки | 🟡 Частично | Призывы проверялись ранее; повтор полного цикла на V29 открыт. |
| Смертельный тик паучьего яда | 🟡 Частично | Два смертельных тика в прежнем нативном тесте; точный повтор V29 не подтверждён. |
| Все боевые биомы | 🟡 Частично | Лес, равнина, снег, пустыня и болото входят в матрицу; все варианты рельефа и погоды не закрыты. |
| PvP | ⛔ Не поддерживается | Не поддерживается, не входит в текущий кооператив. |

#### 2. Арена

| Функция | Статус | Что сделано / чего не хватает |
| --- | --- | --- |
| Обычная совместная арена | ✅ V29 | Четыре реальные победы V29 с выходом на карту и выплатами обоим. |
| Четыре бойца на двоих | ✅ V29 | V29: составы 1+3, 2+2, 3+1. |
| Три обычных боя в день | ✅ V29 | V29: три победы, четвёртая попытка отклонена, на следующий день новая победа. |
| Выплаты, ошейники и выбор бойцов | 🟡 Частично | Раздельные выплаты и составы проверены; все варианты UI, временных ошейников и отмены ещё нет. |
| Турниры, поражения, спутник-распорядитель | ⬜ Впереди | Полный цикл не подтверждён; лимит турниров менять не планируется. |
| Друид и призывы на арене | 🧪 Разработка | Полноценный режим выключен; призывы планируются сверх четырёх исходных бойцов. |

#### 3. Новые механики и перки

| Функция | Статус | Что сделано / чего не хватает |
| --- | --- | --- |
| Парное одноручное оружие | 🧪 Разработка | Исторические испытания пар; активные атаки и новый обмен основной руки выключены в V29. Все смешанные пары и удары одинаковыми оружиями в плане. |
| Отравитель | 🧪 Разработка | 50% шанс паучьего яда от кинжала, накопление; отдельные тесты были, допуск выключен. |
| Ошеломитель | 🧪 Разработка | 70% при успешном ударе по ранее отравленной цели; код и прежние проверки, допуск выключен. |
| Воровство статистик и прочие новые перки | 🧪 Разработка | Похищение 3% урона за попадание до конца боя; дополнительные перки и их иконки подготовлены, допуск выключен. |
| Одинокий волк | 🧪 Разработка | Изменённый радиус 2 и стоимость перемещения 1 при активном эффекте; допуск выключен. |
| Друид: найм, таланты и отдельное древо | 🧪 Разработка | Ветка и правила найма подготовлены; полноценная игровая интеграция не подтверждена и закрыта допуском. |
| Друид: ослепление, зов природы, лечение, роща, тернии, сеть, медитация | 🧪 Разработка | Ряд эффектов прошёл отдельные нативные тесты. Полноценная ветка выключена; нужны все умения, анимации, КД, ОД и усталость. |
| Лютня и песни | 🟡 Частично | Отдельные эффекты проверялись раньше; песни морали, восстановления выносливости и лечения на союзников требуют полного прогона V29. |
| Награды за 25 и 50 побед | ⬜ Впереди | В плане; полный цикл наград и иммунитетов не подтверждён. |

#### 4. Глобальная карта и кампания

| Функция | Статус | Что сделано / чего не хватает |
| --- | --- | --- |
| Два независимых отряда и кошелька | ✅ V29 | V29: отдельные отряды, управление, деньги и парные сохранения в проверенном цикле. |
| Движение, отображение напарника, плавность и зум | 🟡 Частично | Ранее проверялись клики, отображение, сглаживание и зум; повтор всех условий V29 открыт. |
| Синхронизация времени, x1/x2, пауза хоста | 🟡 Частично | Ранее проверялась пауза; абсолютный календарь, смена скорости и независимость глобальной карты при бое требуют проверок. |
| Гуляющие отряды и общая враждебность | 🟡 Частично | Враги, нейтралы, звери и враждебность проверялись ранее; нужны весь ассортимент, отсутствие дублей и лишних следов. |
| Ctrl-атака нейтралов, обычная атака врагов | 🟡 Частично | Ранее проверялись Ctrl-атаки гостя; общее изменение враждебности для обоих, личная репутация и обе роли требуют регрессии. |
| Баланс и составы отрядов врага | 🧪 Разработка | Есть предварительные сценарии; полный баланс кампании и различных размеров отрядов не подтверждён. |
| Кризисы орков/гоблинов и нежити | 🧪 Разработка | Модели и исходники подготовлены; полный нативный цикл, выбор кризиса и режим без кризиса требуют проверки. |
| Города, особые локации и корабли | 🟡 Частично | Ранее проверялись отдельные города и мгновенный рейс; все события и переходы не закрыты. |

#### 5. Экономика, контракты и прогресс

| Функция | Статус | Что сделано / чего не хватает |
| --- | --- | --- |
| Личные контракты | 🟡 Частично | В v9 один личный контракт дал владельцу 330 крон; остальные и V29 требуют проверки. |
| Общие контракты | 🟡 Частично | В v9 совместный штурм и выплата каждому проверены; остальные типы, автоматическая сдача и V29 открыты. |
| Общие трофеи и деньги 50/50 | ✅ V29 | V29: 60 крон поровну и разные реальные предметы у обоих после обычного боя; вся матрица добычи и обрывов ещё открыта. |
| Общий рынок и перепродажа | 🟡 Частично | В v9 покупка проданных друг другом вещей и сохранение проверены; полный ассортимент и V29 открыты. |
| Еда, жалование, инструменты, ремонт и ресурсы при входе в бой | 🟡 Частично | Требуется полная проверка заморозки расходов для вступающего/сражающегося и обычного расхода для остальных. |
| Опыт и экипировка | ✅ V29 | V29: у всех шести участников точный опыт и послебоевая экипировка сохранены и восстановлены. |
| Сохранение и продолжение | ✅ V29 | V29: оба файла парного сейва записаны, полный перезапуск, точная пара загружена; прочие варианты сохранения ещё проверяются. |
| Личная репутация | 🧪 Разработка | Правила раздельной деловой/моральной репутации и расчёт хостом в плане интеграции; весь цикл не подтверждён. |
| Цели отряда и клятвы | 🟡 Частично | Ранее нативно выбирались и возобновлялись обеими ролями; завершение, награды и сохранение не закрыты. |
| Спутники и их эффекты | 🧪 Разработка | Исходные модели и правила найма/слотов исследованы; полный нативный цикл не подтверждён. |

#### 6. Интерфейс и устойчивость

| Функция | Статус | Что сделано / чего не хватает |
| --- | --- | --- |
| Кнопка «Кооператив», Host/Guest и меню | ✅ V29 | V29 обе роли штатно входят в общий мир и возвращаются в главное меню. |
| Визуал, подсветка, анимации и сворачиваемая панель | 🟡 Частично | Нужны полные визуальные проверки кнопок, подсказок, доступа по ОД/усталости, чужих действий и служебных уведомлений. |
| Отказы, тайм-ауты и восстановление связи | 🟡 Частично | Есть отдельные защитные сценарии; потеря подтверждения, повторный вход, разрыв и все откаты требуют проверки. |
| Полная регрессия обычной кампании | ⬜ Впереди | Единая сборка опубликована как DEV; все связи и ранее реализованные механики ещё не прошли полный цикл. |

#### 7. Сеть и установка

| Функция | Статус | Что сделано / чего не хватает |
| --- | --- | --- |
| Создание и поиск игры без ручного IP | ✅ V29 | V29 проверен на одном ПК со сменой ролей. |
| Вход в общий мир и равноправие клиентов | ✅ V29 | Обе перестановки ролей прошли в настоящей игре V29. |
| Radmin VPN из игры | 🟡 Частично | Экспериментальный маршрут встроен; физическая связь не проверена. |
| Два физических ПК | ⬜ Впереди | Необходимо проверить Radmin с двумя отдельными компьютерами; произвольная LAN не гарантируется. |
| Setup v10 и ручная установка | ✅ V29 | Идентичный пакет; две изолированные установки, проверка 124 файлов, восстановление и удаление с сохранением профилей. |
| Стабильный релиз и совместимость | ⬜ Впереди | DEV pre-release опубликован; GUI Setup, иные версии и полная кампания ещё не подтверждены. |
| Расширение кооператива до 4–6 игроков | ⬜ Впереди | Долгосрочный план после стабилизации двух игроков. |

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

### Feature readiness map

✅ V29 = a specific real current-build gameplay or installer scenario verified; 🟡 partial = limited cases, including older versions; 🧪 development = source, models or gated-off features; ⬜ planned / unverified; ⛔ unsupported. No row implies a whole block is complete. Earlier v9 results are preserved in the [previous map](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/blob/621788/README.md#english).

#### 1. Combat and controls

| Feature | Status | What works / what remains |
| --- | --- | --- |
| Joint turn-based combat | ✅ V29 | V29: ordinary battle through victory, each player controlled their fighters. |
| Enemy AI turns | 🟡 Partial | Native turns completed in V29; exhaustive AI branches remain open. |
| Hostile location battles | 🟡 Partial | Ruins tested in v9; V29 revalidation of camps, hideouts and other sites is open. |
| Late joining | ✅ V29 | V29: guest starts, host declines initial join and enters later; battle completed. |
| All join directions, solo and separate battles | 🟡 Partial | Earlier focused tests; both directions, remote allies, declines, NPC attacks, NPC vs NPC and independent outcomes remain. |
| Reinforcement notices and deployment | 🟡 Partial | V29 late entry worked in the tested case; loading lock, behind-ally deployment and all variants need validation. |
| Hotkeys, movement, Wait Turn | 🟡 Partial | F, Space, wait and clicks tested earlier; V29 confirmed separate control; full matrix open. |
| Withdrawal, ZOC, opportunity strikes, Footwork | 🟡 Partial | Earlier local withdrawal, Footwork and strike tests; all outcomes need current-build regression. |
| Melee weapons and shields | 🟡 Partial | Earlier weapon-family and empty-tile Split tests; full V29 matrix not established. |
| Bows, crossbows, thrown weapons, slings | 🟡 Partial | Earlier shots, reloads, slings and throwing attacks tested; all hit, shield and range cases remain. |
| Inventory, weapon swapping, ammunition and consumables | 🟡 Partial | Exact gear after stock refill confirmed in V29; all tactical swaps, grenades, potions and other consumables remain. |
| Dogs and wolves | 🟡 Partial | Summons tested earlier; full V29 regression remains. |
| Lethal spider-poison tick | 🟡 Partial | Two lethal ticks in an earlier native test; exact V29 repetition unconfirmed. |
| All tactical biomes | 🟡 Partial | Forest, plains, snow, desert and swamp are in scope; full terrain and weather coverage remains. |
| PvP | ⛔ Unsupported | Unsupported and outside current co-op scope. |

#### 2. Arena

| Feature | Status | What works / what remains |
| --- | --- | --- |
| Regular cooperative Arena | ✅ V29 | Four real V29 wins with world return and payouts to both players. |
| Four fighters shared between players | ✅ V29 | V29: 1+3, 2+2 and 3+1 lineups. |
| Three regular bouts per day | ✅ V29 | V29: three wins, fourth attempt rejected, new win the following day. |
| Payouts, collars and fighter selection | 🟡 Partial | Split payouts and lineups verified; all UI, temporary collar and cancellation cases remain. |
| Tournaments, defeats, Arena follower | ⬜ Planned / unverified | Full lifecycle unverified; tournament limit is not intended to change. |
| Druid and summons in Arena | 🧪 Development | Full mode gated off; summons are intended to be additional to the four initial fighters. |

#### 3. New mechanics and perks

| Feature | Status | What works / what remains |
| --- | --- | --- |
| Dual one-handed weapons | 🧪 Development | Earlier pair tests; active attacks and new main-hand exchange gated off in V29. Mixed pairs and double use of identical weapon skills remain in scope. |
| Poisoner | 🧪 Development | 50% spider-poison chance from dagger hits, stacking; focused tests exist, gate off. |
| Poisoned Prey / Daze | 🧪 Development | 70% on a successful hit against an already-poisoned target; source and earlier tests, gate off. |
| Stat theft and other extra perks | 🧪 Development | 3% damage theft per hit until battle end; extra perks and icons prepared, gate off. |
| Lone Wolf | 🧪 Development | Changed radius of 2 and movement cost of 1 while active; gate off. |
| Druid recruitment, talents and perk tree | 🧪 Development | Branch and recruitment rules prepared; full gameplay integration unverified and gated off. |
| Druid: blindness, summoning, healing, grove, thorns, web, meditation | 🧪 Development | Some effects passed focused native tests. Full branch gated off; all abilities, animations, cooldowns, AP and fatigue need validation. |
| Lute and songs | 🟡 Partial | Some effects tested earlier; morale, fatigue-restoration and healing songs for allies need full V29 testing. |
| Rewards for 25 and 50 wins | ⬜ Planned / unverified | Planned; full reward and immunity lifecycle unverified. |

#### 4. World map and campaign

| Feature | Status | What works / what remains |
| --- | --- | --- |
| Independent companies and wallets | ✅ V29 | V29: separate companies, ownership, funds and paired saves in the tested cycle. |
| Movement, partner visibility, smoothing and zoom | 🟡 Partial | Clicks, visibility, smoothing and zoom tested earlier; full V29 revalidation open. |
| Clock sync, x1/x2, host pause | 🟡 Partial | Pause tested earlier; absolute calendar, speed changes and independent world progress during battles need testing. |
| Roaming parties and shared hostility | 🟡 Partial | Enemies, neutrals, beasts and hostility tested earlier; all party types, no duplicates or excess tracks need validation. |
| Ctrl-click neutrals, ordinary attacks on enemies | 🟡 Partial | Guest Ctrl attacks tested earlier; shared hostility, personal reputation and both roles need regression. |
| Enemy composition and scaling | 🧪 Development | Preliminary scenarios exist; full campaign and party-size balance unverified. |
| Greenskin and undead crises | 🧪 Development | Models and source prepared; full native lifecycle, crisis selection and crisis-free mode need testing. |
| Towns, special sites and ships | 🟡 Partial | Earlier town and instant-voyage tests; all events and transitions remain. |

#### 5. Economy, contracts and progression

| Feature | Status | What works / what remains |
| --- | --- | --- |
| Personal contracts | 🟡 Partial | In v9 one personal contract paid its owner 330 crowns; broader and V29 tests remain. |
| Joint contracts | 🟡 Partial | V9 joint siege and one payout each tested; other types, automatic completion and V29 remain. |
| Shared loot and 50/50 funds | ✅ V29 | V29: 60 crowns split equally and distinct real items after ordinary combat; full loot and disconnect matrix remains. |
| Shared market and resale | 🟡 Partial | V9 cross-player resale and persistence tested; full inventory and V29 open. |
| Food, wages, tools, repairs and battle-entry resources | 🟡 Partial | Full validation needed for suspended expenses while joining/fighting and normal expenses for others. |
| XP and equipment | ✅ V29 | V29: exact XP and post-battle equipment of all six fighters survived reload. |
| Save and resume | ✅ V29 | V29: both paired saves written, full restart, exact pair loaded; other save variants remain. |
| Personal reputation | 🧪 Development | Separate business/moral reputation and host authority are integration goals; full lifecycle unverified. |
| Ambitions and oaths | 🟡 Partial | Both roles selected and resumed in earlier native tests; completion, rewards and persistence remain. |
| Retinue and follower effects | 🧪 Development | Source models and hiring/slot rules researched; full native lifecycle unverified. |

#### 6. UI and resilience

| Feature | Status | What works / what remains |
| --- | --- | --- |
| Co-op button, Host/Guest and menus | ✅ V29 | V29 both role orientations enter the shared world and return to the stock menu. |
| Visuals, highlighting, animations and collapsible panel | 🟡 Partial | Full visual checks remain for buttons, tooltips, AP/fatigue availability, other-player controls and status notices. |
| Rejections, timeouts and reconnection | 🟡 Partial | Focused protections exist; lost acknowledgments, reentry, disconnects and all rollbacks need testing. |
| Full normal-campaign regression | ⬜ Planned / unverified | Unified build published as DEV; all cross-feature links and historical mechanics are not fully verified. |

#### 7. Networking and installation

| Feature | Status | What works / what remains |
| --- | --- | --- |
| Host and find games without manual IP | ✅ V29 | V29 verified on one PC with role reversal. |
| Shared world and interchangeable client roles | ✅ V29 | Both role orientations passed in real V29 gameplay. |
| In-game Radmin VPN | 🟡 Partial | Experimental route built in; physical connection unverified. |
| Two physical PCs | ⬜ Planned / unverified | Two separate PCs must test Radmin; arbitrary LAN is not guaranteed. |
| V10 Setup and manual install | ✅ V29 | Identical payload; two isolated installs, 124-file audit, repair and removal preserving profiles. |
| Stable release and compatibility | ⬜ Planned / unverified | DEV pre-release published; Setup GUI, other versions and full campaign remain unverified. |
| Expansion to 4–6 players | ⬜ Planned / unverified | Long-term goal after two-player stability. |

### Download and install

Use the [Releases page](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/releases), the matching Setup or authored-only ZIP, and its SHA256SUMS.txt. Setup's embedded package and manual ZIP match byte-for-byte; both isolated installed trees (44 authored and 80 locally sourced files, 124 each) passed installation audit, targeted repair and removal with profiles preserved. Setup's installation code was exercised without GUI; GUI launch and physical Radmin are not established. The automatically generated Source code (zip) is not an installer. Do not copy the inner mod ZIP into your original installation in isolation. Follow the [installation guide](SETUP.md) for both methods and exact destinations.

Dependencies from their official sources: [Modern Hooks 0.7.0](https://github.com/MSUTeam/Modern-Hooks/releases/tag/0.7.0), [Node.js 24.21.0 x64](https://nodejs.org/download/release/v24.21.0/), [PowerShell 7.7.0 x64](https://github.com/PowerShell/PowerShell/releases/tag/v7.7.0), and [Radmin VPN](https://www.radmin-vpn.com/) for the explicit experimental Radmin-only preview. The package does not download prerequisites or change Windows network settings.

When reporting bugs, include the exact versions, host/guest role, action, result and relevant logs from both clients. Do not post passwords, private network tokens, license files or personal data.

[Project roadmap](ROADMAP.md) · [Install guide](SETUP.md) · [Changelog](CHANGELOG.md)
