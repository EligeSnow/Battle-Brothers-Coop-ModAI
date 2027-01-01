> **Обновление безопасности / Security update (01.01.2027):** точный новый Setup повторно опубликован после нескольких независимых проверок без обнаружений. Microsoft Security Intelligence для сетевого DLL сейчас показывает No malware detected (Cloud и Client, база 1.469.70.0), итоговое решение Pending. При предупреждении Defender прекратите установку, обновите базы; не добавляйте исключения и не отключайте защиту. Ручной ZIP и прежний Setup пока недоступны. / The exact new Setup has been restored after multiple independent checks without detections. Microsoft Security Intelligence currently reports No malware detected (Cloud and Client, definition 1.469.70.0), final determination Pending. If Defender alerts, stop installation and update definitions; do not disable protection or add exclusions. Manual ZIP and legacy Setup remain unavailable.

# Battle Brothers Co-op ModAI v10.0.1 — DEV pre-release (Radmin)

[Русский](#русский) · [English](#english) · [Установка / Installation](SETUP.md) · [Карта готовности](#карта-готовности-по-функциям) · [Feature map](#feature-readiness-map) · [Дорожная карта / Roadmap](ROADMAP.md)

> Предварительная версия для тестирования / Experimental preview. Не стабильный релиз / Not a stable release.

**[Скачать v10.0.1 DEV pre-release / Download](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/releases/tag/v10.0.1-pre-release)** · [Установка и зависимости / Install & dependencies](SETUP.md)

## Русский

Battle Brothers Co-op — неофициальный мод для игры вдвоём в одной кампании с отдельными отрядами и кошельками. Требуется установленная **Battle Brothers GOG 1.5.0.15 с 32-битным игровым EXE (Windows x64 для прилагаемых требований Node/PowerShell)**. Проект не распространяет игру, её оригинальный EXE, DLC или ресурсы. Мод и его сетевой компонент устанавливаются в отдельную проверяемую копию на основе ваших локальных файлов игры; оригинальная установка и сохранения не перезаписываются.

### Исторические результаты V29 (предыдущий выпуск)

Эти проверки выполнены на предыдущей V29 в настоящей игре на двух изолированных локальных клиентах одного ПК, не только на моделях.

- Оба клиента способны создавать игру и подключаться: проверены обе перестановки ролей, загрузка одного мира, штатный выход и возврат в главное меню.
- Обычный бой: гость начал сражение, хост присоединился позже. Оба управляли своими бойцами, завершили бой победой и вернулись на карту. Награда 60 крон разделилась по 30 каждому; каждый получил отдельный реальный трофей. Опыт шести участников и экипировка после штатного пополнения боеприпасов зафиксированы, оба файла парного сохранения записаны. После полного перезапуска точная пара была загружена; все шесть бойцов, их опыт и снаряжение совпали с послебоевым снимком.
- Арена: четыре совместных победы, три обычных боя в первый день, отказ в четвёртом в тот же день и новая победа после сброса лимита на следующий день. Обоим начислены выплаты, подтверждён выход на карту и из игровой сессии.

**Эти исторические проверки не подтверждают физический Radmin между двумя ПК.** В новой версии предусмотрен явно запускаемый пользователем экспериментальный маршрут Radmin VPN; произвольная LAN-сеть не гарантируется. V29 имела отключённые производственные гейты части перков, друида и парного оружия. В v10.0.1 соответствующие модули включены в общую сборку, но проверены лишь указанные ниже сценарии; полное покрытие оружия, кризисов, свиты, контрактов, мировых событий, биомов и вариантов исхода боя не подтверждено. PvP не поддерживается.

### Подтверждённые сценарии v10.0.1 и история проверок

V29 — предыдущий выпуск; V9b, V10 и V12k — отдельные проверенные сборки, их результаты не выдаются за новый прогон. Текущая v10.0.1 основана на V13d: совместный обычный бой с обратными ролями, позднее вступление, отдельные трофеи, награда 60 (30 каждому), опыт, экипировка и парное сохранение; оба запуска новой кампании с перестановкой ролей; смертельный тик паучьего яда без лишнего кредита; два целевых боя арены — поддержка друида и лютни с сохранением HP (690/345), разрушение лютни и короткого лука с сохранением остальной экипировки (710/355). Это конкретные реальные сценарии, часть со специальными начальными условиями, не все комбинации. Fog, Last Bloom, обычное лечение ран с переносом HP, разрушение щитов и парного оружия, восстанавливаемые выпавшие вещи, поражение/разрушение экипировки в обычном бою, опыт арены и физический Radmin остаются неподтверждёнными.

**Установка v10.0.1:** Setup и ручной ZIP проверены на двух отдельных установках: по 125 одинаковых файлов (45 авторских и 80 файлов локальной оригинальной игры), восстановление удалённого файла, проверка после ремонта и удаление тестовых установок с сохранением профилей. Физические два ПК/Radmin всё ещё не проверены. Оригинальные файлы не входят в пакет.

### Карта готовности по функциям

✅ V13d / v10.0.1 = конкретный сценарий подтверждён в текущей сборке или в проверке текущей установки; ✅ V29 (история) = конкретный сценарий подтверждён раньше, не новый прогон; 🟡 частично = ограниченные варианты; 🧪 разработка = исходники, модели или неполный функционал; ⬜ впереди = запланировано или ещё не подтверждено; ⛔ не поддерживается. Ни одна строка не означает, что весь блок закрыт. Исторические результаты v9 сохранены в [предыдущей карте](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/blob/621788/README.md).

#### 1. Бой и управление

| Функция | Статус | Что сделано / чего не хватает |
| --- | --- | --- |
| Совместный пошаговый бой | ✅ V13d | V29: обычный бой до победы, каждый управлял своими бойцами. V9b: оба направления позднего вступления и полный бой. V10: отдельный текущий реальный бой; не весь набор кампании. V12k: отдельно реальный обычный бой с обратными ролями, штатный результат/выход. V13d текущий обычный бой также подтверждён. V13d: отдельный текущий реальный обычный бой с обратными ролями, все штатные результаты и выход. |
| Ходы вражеского ИИ | 🟡 Частично | Штатные ходы прошли в реальном бою V29; все ветки ИИ не покрыты. V9b/V10: реальные ходы и конечные события в проверенных боях; не все противники. V13d: реальные ходы и 16 согласованных движений AP/FAT, 12 морали в целевом обычном бою. |
| Бой во вражеских локациях | 🟡 Частично | Руины проверялись в v9; полный повтор для лагерей, убежищ и иных локаций на V29 открыт. |
| Позднее вступление | ✅ V13d | V29: гость начинает, хост отказывается от общего старта и вступает позже; бой завершён. V9b: обе физические ориентации на одном ПК; V10: представительный обратный бой. V12k отдельно реальный обратный бой подтвердил позднее вступление. V13d: текущее реальное позднее вступление в обратной физической ориентации на одном ПК. |
| Все направления вступления, одиночные и раздельные бои | 🟡 Частично | Ранее проверялись отдельные сценарии; нужны оба направления, далёкий союзник, отказ, NPC-нападения, NPC против NPC и независимые исходы. |
| Уведомления и размещение подкрепления | 🟡 Частично | Поздний вход V29 работает в проверенном сценарии; блокировка на загрузке, появление за союзником и все варианты нуждаются в проверке. |
| Хоткеи, движение, Wait Turn | 🟡 Частично | F, пробел, ожидание и клики проверялись ранее; V29 подтвердил отдельное управление; полная матрица открыта. |
| Отход, зона контроля, ответные удары, Footwork | 🟡 Частично | Ранее были локальные проверки отхода, Footwork и ударов; все исходы текущего билда требуют регрессии. |
| Оружие ближнего боя и щиты | 🟡 Частично | Ранее были прогоны разных семейств и Split через пустую клетку; полная матрица V29 не подтверждена. V10: парные кинжалы и смешанная пара в обычном бою. Выявлен риск разрушения предмета и отказа расчёта боя; V12k подтверждён только целевой случай, см. ниже. V12k: реальный целевой бой на Арене с разрушением лютни хоста и короткого лука гостя, обе вещи удалены при возврате, остальные сохранены. Щит остался цел; его разрушение не проверено. |
| Луки, арбалеты, метательное оружие, пращи | 🟡 Частично | Ранее проверялись выстрелы, перезарядка, праща и метательные атаки; все типы попаданий, щиты и дистанции открыты. V12k: штатное разрушение короткого лука гостя 1→0, оставшиеся стрелы 10→9 сохранены при расчёте победы; остальные типы разрушения не доказаны. |
| Инвентарь, обмен оружия, боеприпасы и расходники | 🟡 Частично | Точная экипировка после штатного пополнения подтверждена V29; все боевые обмены, гранаты, зелья и прочие расходники не покрыты. V9b: штатное восстановление экипировки/боеприпасов и холодная загрузка шести бойцов; V10: текущие экипировка/опыт/парное сохранение. Разрушение предметов не закрыто. V12k: целевое нативное разрушение двух конкретных предметов на Арене и возврат; оригинальные экземпляры отсутствуют, остальное сохранено. Выброшенные восстанавливаемые предметы, обычный бой/поражение и броня не проверены. |
| Собаки и волки | 🟡 Частично | Призывы проверялись ранее; повтор полного цикла на V29 открыт. |
| Смертельный тик паучьего яда | 🟡 Частично | Два смертельных тика в прежнем нативном тесте; точный повтор V29 не подтверждён. V9b и V10: подлинный финальный тик штатного паучьего яда, 0 дополнительных денег/опыта, один трофей, парное сохранение, выход. Тест с заранее наложенным ядом; не органический перк. V13d: текущий отдельный реальный смертельный тик e11, 0 дополнительных денег/опыта, один трофей, экипировка/боеприпасы 6 бойцов, парное сохранение и штатный выход. Накладывание яда подготовлено частным сценарием, не органический перк. |
| Все боевые биомы | 🟡 Частично | Лес, равнина, снег, пустыня и болото входят в матрицу; все варианты рельефа и погоды не закрыты. |
| PvP | ⛔ Не поддерживается | Не поддерживается, не входит в текущий кооператив. |

#### 2. Арена

| Функция | Статус | Что сделано / чего не хватает |
| --- | --- | --- |
| Обычная совместная арена | ✅ V13d | Четыре реальные победы V29 с выходом на карту и выплатами обоим. V9b: четыре выплаченные победы, три в первый день, отказ четвёртого и естественный следующий день. V10 полный Друид/Лютня отказал при расчёте; V12k проверена только отдельным целевым прогоном. V12k: один целевой победный бой с разрушением лютни и лука, 680 крон разделены 340/340, штатный возврат обоих. Тестовые начальные HP врагов ≤45 и прочность двух предметов 1 выставлены заранее; победа, разрушение, сохранение прочего и выплата штатные. Не новый полный суточный цикл. V13d: отдельная реальная победа раненых бойцов с поддержкой друида/лютни, выплата 690 разделена 345/345, оба штатно вернулись. Это не новый полный суточный цикл. V13d: отдельная победа с реальным разрушением лютни и короткого лука; ровно 710 крон, 355 каждому, исходные разрушенные вещи отсутствуют, остальная экипировка и боеприпасы сохранены. Для быстрого сценария заданы HP врагов 1–20, обнулена надетая броня (врождённая не менялась), усилены четыре бойца и выставлена прочность оружия 1. Не проверены естественный баланс, щиты и разрушение парного оружия. |
| Четыре бойца на двоих | ✅ V29 (история) | V29: составы 1+3, 2+2, 3+1. V9b: реальные 1+3/2+2/3+1, общий выход/выплаты. V13d: целевой бой с четырьмя бойцами, 2+2; остальные распределения проверены ранее. |
| Три обычных боя в день | ✅ V29 (история) | V29: три победы, четвёртая попытка отклонена, на следующий день новая победа. V9b: реальный третий бой, отказ четвёртого, сброс в новый день. |
| Выплаты, ошейники и выбор бойцов | 🟡 Частично | Раздельные выплаты и составы проверены; все варианты UI, временных ошейников и отмены ещё нет. V9b: реальные 4 выплаты, отдельные компании, ограничение 4. Не полный баланс, не сохранение опыта Арены. V12k: одна нативная выплата 680 (340 каждому), оба вышли на глобальную карту. V13d: отдельная победа с реальным разрушением лютни и короткого лука; ровно 710 крон, 355 каждому, исходные разрушенные вещи отсутствуют, остальная экипировка и боеприпасы сохранены. Для быстрого сценария заданы HP врагов 1–20, обнулена надетая броня (врождённая не менялась), усилены четыре бойца и выставлена прочность оружия 1. Не проверены естественный баланс, щиты и разрушение парного оружия. |
| Турниры, поражения, спутник-распорядитель | ⬜ Впереди | Полный цикл не подтверждён; лимит турниров менять не планируется. |
| Друид и призывы на арене | 🟡 Частично | Допуск призывов в совместной арене включён в v10.0.1; призывы идут сверх четырёх исходных бойцов. V9b: призывы остались после гибели друида и удалены после результата, выплата. V10: полный совместный сценарий отказал при разрушении снаряжения. V13d: реальные призванные союзники добили двух врагов (e15/e21), завершение/выплата. Это не полный набор всех умений и не органическое прохождение. |

#### 3. Новые механики и перки

| Функция | Статус | Что сделано / чего не хватает |
| --- | --- | --- |
| Парное одноручное оружие | 🟡 Частично | В v10.0.1 включены создание пары, смена основной руки и боевые действия в поддерживаемых сценариях обычной кампании и арены. Общий допуск всех вариантов остаётся закрытым. V9b/V10: одинаковые кинжалы, кинжал/короткий меч, обе фазы, смертельный пропуск второй. V12h: при разрушении оружия в парной атаке команда безопасно отклоняется без мутации, это не рабочая синхронизация разрушения. V12k и V13d: реальные парные атаки без разрушения в обычном бою. Не все пары, одиночные исходы и разрушение внутри пары подтверждены. |
| Отравитель | 🟡 Частично | В v10.0.1 включён во втором ряду древа после подключения кооператива (READY), в одиночной подготовительной кампании скрыт; обрабатывается в поддерживаемых боях. 50% шанс паучьего яда от кинжала, накопление. V9b/V10: отдельные фактические применения; не каждый тип оружия и не все комбинации проверены в текущем выпуске. V13d: в реальном обычном бою на обоих клиентах подтверждён паучий яд после успешного Stab. |
| Ошеломитель | 🟡 Частично | В v10.0.1 включён в третьем ряду после подключения кооператива (READY); английское название Poisoned Prey. 70% при успешном ударе по ранее отравленной цели. Ранее реально подтверждены срабатывание 70 и отказ на 98; V9b/V10 наблюдаемый эффект на ранее отравленной цели. Полное покрытие комбинаций текущего выпуска не подтверждено. V13d: на обоих клиентах фактически подтверждены срабатывание при броске 21 и отказ при 98. |
| Воровство статистик и прочие новые перки | 🟡 Частично | В v10.0.1 подключены дополнительные перки и их иконки. Похищение 3% урона за попадание до конца боя; V9b/V10: 3% консервация урона в наблюдаемых действиях. Не все остальные эффекты и комбинации нативно доказаны в текущем выпуске. V13d: при родных действиях обоих клиентов подтверждены равные прибавки и потери урона в журнале; не проверяет все дополнительные перки. |
| Одинокий волк | 🟡 Частично | Изменение включено в v10.0.1: радиус 2 и стоимость перемещения 1 при активном эффекте. Полная реальная проверка активации и всех типов местности в текущем выпуске не завершена. |
| Друид: найм, таланты и отдельное древо | 🟡 Частично | Допуск друида включён в v10.0.1, отдельное древо и правила найма подключены. Полное естественное прохождение найма, развития, всех талантов и случаев сохранения не подтверждено. V13d: фактический платный найм друида обоими игроками и 10 реальных изучений перков на каждом; очки заранее подготовлены для ускоренного сценария. |
| Друид: ослепление, зов природы, лечение, роща, тернии, сеть, медитация | 🧪 Разработка | Ряд эффектов прошёл отдельные нативные тесты. В V29 полноценная ветка была выключена; нужны все умения, анимации, КД, ОД и усталость. V10: 17 оплаченных парных команд в частичном сценарии; полный набор 8+3 каждого и итоговая выплата не подтверждены. Сетевой допуск двух ранее отсутствовавших умений исправлен. V13d: оба владельца реально применили лечение травами, рощу и медитацию; четыре конечных HP в тактике и на карте совпали после штатной победы. Не подтверждены Fog в соответствующей дальности, Last Bloom, обычный бой с лечением и полный набор всех умений. Последний полевой тест остановился до боя на подготовке персонажа; эффект тумана не доказан. |
| Лютня и песни | 🟡 Частично | Отдельные эффекты проверялись раньше; песни морали, восстановления выносливости и лечения на союзников требуют полного прогона V29. V10: часть песен реально выполнена; полный тест отказал при разрушении снаряжения и расчёте результата; лимит 3 и все эффекты не подтверждены вместе. V12k: реально разрушена лютня хоста 1→0, штатный расчёт/возврат, оригинал удалён. Полный совместный набор умений и песен не закрыт этим сценарием. V13d: все три песни у обоих владельцев, общий лимит 3 лечебные песни с фактическим отказом четвёртой, подлинные платные действия, 690/345×2 и восстановление четырёх HP на карте. Раны/HP врагов были подготовлены частным сценарием; органический прогон не доказан. |
| Награды за 25 и 50 побед | ⬜ Впереди | В плане; полный цикл наград и иммунитетов не подтверждён. V9b: настоящее завершение боя и переход 24→25, 49→50 у обоих владельцев. Счётчики заранее выставлены, противники ослаблены; это не органические 50 побед. |

#### 4. Глобальная карта и кампания

| Функция | Статус | Что сделано / чего не хватает |
| --- | --- | --- |
| Два независимых отряда и кошелька | ✅ V13d | V29: отдельные отряды, управление, деньги и парные сохранения в проверенном цикле. V13d: независимые отряды и кошельки в обычном бою, отдельные трофеи и парное сохранение. |
| Движение, отображение напарника, плавность и зум | 🟡 Частично | Ранее проверялись клики, отображение, сглаживание и зум; повтор всех условий V29 открыт. V9b/V10: реальные маршруты обеих компаний после боя; не полный визуальный/полевой тест. |
| Синхронизация времени, x1/x2, пауза хоста | 🟡 Частично | Ранее проверялась пауза; абсолютный календарь, смена скорости и независимость глобальной карты при бое требуют проверок. V9b/V10: реальные переключения x1/пауза/x2 и маршруты; не синхронизация каждого кадра. V12k отдельный обычный бой подтвердил обе карты/маршруты и x1/пауза/x2. V13d текущий обычный бой: реальные переключения часов, оба маршрута, штатный выход. |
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
| Общие трофеи и деньги 50/50 | ✅ V13d | V29: 60 крон поровну и разные реальные предметы у обоих после обычного боя; вся матрица добычи и обрывов ещё открыта. V9b/V10: 60 разделены 30/30, разные трофеи; DOT 0 кредит/один реальный трофей. V12k отдельный обычный бой подтвердил настоящие трофеи и деление выплаты. V13d текущий обычный бой: реальные разные трофеи и штатное деление выплаты. V13d отдельный DOT: дополнительная награда 0, один реальный трофей, нет дублирования. |
| Общий рынок и перепродажа | 🟡 Частично | В v9 покупка проданных друг другом вещей и сохранение проверены; полный ассортимент и V29 открыты. |
| Еда, жалование, инструменты, ремонт и ресурсы при входе в бой | 🟡 Частично | Требуется полная проверка заморозки расходов для вступающего/сражающегося и обычного расхода для остальных. |
| Опыт и экипировка | ✅ V13d | V29: у всех шести участников точный опыт и послебоевая экипировка сохранены и восстановлены. V9b/V10: обычный бой, опыт и экипировка после результата; V9b холодная загрузка шести. Опыт Арены и разрушенные предметы не закрыты. V12k: целевой бой с лютней/луком и сохранённым остальным снаряжением. Не полная проверка разрушения/поражения или опыта Арены. V13d: четыре раненых стратегических HP после Арены восстановлены точно по тактическому состоянию. Опыт Арены, обычные раненые и разрушение парного оружия не считать закрытыми. V12k: отдельный обычный бой подтвердил опыт/экипировку, парное сохранение. V13d текущий обычный бой: опыт и экипировка подтверждены; отдельный сценарий раненых на Арене не доказывает обычное лечение. |
| Сохранение и продолжение | ✅ V29 (история) | V29: оба файла парного сейва записаны, полный перезапуск, точная пара загружена; прочие варианты сохранения ещё проверяются. V9b: холодная перезагрузка парного сохранения с обратными ролями; V10: актуальные пары обычного боя и DOT. Не все типы сохранений. V12k отдельное парное сохранение обычного боя; холодной загрузки этой пары не заявляем. V13d текущий парный сейв обычного боя bd3d3424eae4ef5a46af9593; холодную загрузку не заявляем. V13d отдельный смертельный DOT: точное парное сохранение; холодный DOT не доказан. Текущая запись пары V13d подтверждена; холодное продолжение отдельно доказано на V9b, не на V13d. |
| Личная репутация | 🧪 Разработка | Правила раздельной деловой/моральной репутации и расчёт хостом в плане интеграции; весь цикл не подтверждён. |
| Цели отряда и клятвы | 🟡 Частично | Ранее нативно выбирались и возобновлялись обеими ролями; завершение, награды и сохранение не закрыты. |
| Спутники и их эффекты | 🧪 Разработка | Исходные модели и правила найма/слотов исследованы; полный нативный цикл не подтверждён. |

#### 6. Интерфейс и устойчивость

| Функция | Статус | Что сделано / чего не хватает |
| --- | --- | --- |
| Кнопка «Кооператив», Host/Guest и меню | ✅ V13d | V29 обе роли штатно входят в общий мир и возвращаются в главное меню. V13d: обе локальные ориентации Host/Guest, общий мир и штатный выход; физическое соединение не проверено. |
| Визуал, подсветка, анимации и сворачиваемая панель | 🟡 Частично | Нужны полные визуальные проверки кнопок, подсказок, доступа по ОД/усталости, чужих действий и служебных уведомлений. |
| Отказы, тайм-ауты и восстановление связи | 🟡 Частично | Есть отдельные защитные сценарии; потеря подтверждения, повторный вход, разрыв и все откаты требуют проверки. |
| Полная регрессия обычной кампании | ⬜ Впереди | Единая сборка опубликована как DEV; все связи и ранее реализованные механики ещё не прошли полный цикл. V9b 605 компиляций/546 синтаксиса/14 VM; проверенные нативные сценарии ограничены. V10 отдельные нативные прогоны, V12k отдельная нативная проверка, не полный кампанийный релиз. V12k: 605/605 компиляций и 546/546 синтаксиса на ветку; 15/15 постоянных VM-проверок, исторические 45 отсутствующих входов и 3 отказа не скрыты. Отдельно нативный целевой бой разрушения предметов PASS, не полный кампанийный прогон. V13d: 605/605 компиляций, 546/546 синтаксиса на ветку, 16/16 постоянных VM (с новой проверкой лечения), исторические 45 отсутствующих входов и 3 отказа сохранены. Отдельно нативный сценарий раненых Арены, не полная кампания. |

#### 7. Сеть и установка

| Функция | Статус | Что сделано / чего не хватает |
| --- | --- | --- |
| Создание и поиск игры без ручного IP | ✅ V13d | V29 проверен на одном ПК со сменой ролей. V10 обе роли в нативном свежем FSI на одном ПК. Две физические машины не проверены. V13d: текущие нативные FSI A/B, обе роли создания/входа на одном ПК, общий мир и чистый выход. |
| Вход в общий мир и равноправие клиентов | ✅ V13d | Обе перестановки ролей прошли в настоящей игре V29. V10 обе физические ориентации FSI на одном ПК, общий мир и штатный выход. V12k отдельно FSI обе физические ориентации на одном ПК, чистый выход; V13d текущие доказательства отдельны. V13d: текущие FSI A/B подтверждены на одном ПК, штатное восстановление меню. |
| Radmin VPN из игры | 🟡 Частично | Экспериментальный маршрут встроен; физическая связь не проверена. V10 совместная role-neutral DEV интеграция; реальное соединение через Radmin двух ПК не проверено. V13d: текущая роль-нейтральная проверка обеих ориентаций на одном ПК; физическая связь через Radmin двух ПК не проверена. |
| Два физических ПК | ⬜ Впереди | Необходимо проверить Radmin с двумя отдельными компьютерами; произвольная LAN не гарантируется. |
| Setup v10.0.1 и ручная установка | ✅ v10.0.1 | V29 ранее проверен; текущие Setup и ZIP прошли две отдельные установки, одинаковые 125 файлов каждая (45 авторских и 80 из локальной игры), восстановление и удаление с сохранением профилей. Проверен код установки без GUI, не ручной графический запуск или физический Radmin. |
| Стабильный релиз и совместимость | ⬜ Впереди | DEV pre-release опубликован; GUI Setup, иные версии и полная кампания ещё не подтверждены. |
| Расширение кооператива до 4–6 игроков | ⬜ Впереди | Долгосрочный план после стабилизации двух игроков. |

### Скачать и установить

**Первый совместный запуск:** на обоих ПК установите одинаковый выпуск и подключитесь к одной приватной сети Radmin. В Setup нажмите **Launch DEV (Radmin)**. Хост создаёт обычную кампанию **«Новый отряд» (A New Company)**: обе сложности — начальные (Beginner), кризис — случайный (Random), Ironman выключен. Сохраните кампанию первого дня, вернитесь в главное меню, выберите **Co-op (DEV) → Host Game**. Гость выбирает **Co-op (DEV) → Join Game**, хост подтверждает гостя и нажимает **Send save**. Это настройки проверенного сохранения первого дня; сам кризис и все другие сценарии не проверены. [Подробные шаги](SETUP.md).

Используйте [раздел Releases](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/releases). Для одного выпуска предусмотрены два варианта с одинаковым модом:

- [Battle-Brothers-Coop-v10.0.1-Setup.exe](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/releases/download/v10.0.1-pre-release/Battle-Brothers-Coop-v10.0.1-Setup.exe) — рекомендуемый простой установщик: один выбор папки игры, зависимости автоматически, интерфейс RU/EN.
- `Battle-Brothers-Coop-v10.0.1-DEV-Radmin-authored-only.zip` — ZIP для ручной установки через прилагаемый сценарий.

Встроенный пакет Setup и ручной ZIP v10.0.1 идентичны; обе изолированные установки прошли проверку 125 файлов (45 авторских, 80 из локальной игры), восстановление проверяемого файла и удаление с сохранением профилей. Код установки Setup проверен без графического интерфейса; запуск через графический Setup и физический Radmin ещё не подтверждены.

Автоматический архив GitHub «Source code (zip)» не является установщиком. НЕ копируйте один внутренний ZIP поверх своей оригинальной игры. Пошаговая [инструкция установки](SETUP.md) описывает обе процедуры и расположение файлов.

Простой Setup автоматически проверяет или загружает [Modern Hooks 0.7.0](https://github.com/MSUTeam/Modern-Hooks/releases/tag/0.7.0), [Node.js 24.21.0 x64](https://nodejs.org/download/release/v24.21.0/) и [PowerShell 7.7.0 x64](https://github.com/PowerShell/PowerShell/releases/tag/v7.7.0). Для ручной установки эти зависимости доступны отдельно; для сетевой проверки нужен [Radmin VPN](https://www.radmin-vpn.com/) и общая приватная сеть. Setup не меняет сетевые настройки Windows. Новая ревизия установщика не меняет игровую сборку: проверены автоматические зависимости, отдельная установка 125 файлов, проверка, восстановление отсутствующего файла и удаление с сохранением профиля.

### Отчёт об ошибке

Укажите точную версию игры и мода, режим Host/Guest, действие, результат, повторяемость и при возможности журналы обоих клиентов. Не отправляйте пароли VPN, закрытые сетевые токены, персональные данные или приватные файлы.

## English

Battle Brothers Co-op is an unofficial two-player campaign add-on with independent companies and wallets. Target: installed **Battle Brothers GOG 1.5.0.15 with the 32-bit game executable (64-bit Windows for the pinned Node/PowerShell prerequisites)**. This is not a game distribution. No original executable, DLC, or game assets are bundled. Installation builds a separate verified copy from the user's local game, leaving original files and saves untouched.

### Historical V29 evidence (previous release)

These historical tests ran on V29 in the real game on two isolated local clients on one PC, not merely models.

- Either installed client hosted or joined; both role orientations loaded the same world and returned to the stock main menu.
- Ordinary campaign battle: the guest initiated combat and the host joined later. Both controlled their own fighters, won and returned to the world map. A 60-crown pool was split 30/30 and each company obtained a distinct real item. The six fighters' XP and post-stock-refill equipment were recorded, and both paired save files were written. After both clients fully restarted, the exact pair was loaded and all six fighters' XP and equipment matched the post-battle snapshot.
- Arena: four joint wins, three on day one, rejection of a fourth same-day bout, and a new victory after the next-day quota reset. Both received payouts and returned to the map and menu.

**These historical checks do not prove physical two-PC Radmin connectivity.** The current user-operated Radmin VPN route is experimental; arbitrary LAN compatibility is not guaranteed. V29 gated parts of the perks, Druid and dual-weapon functionality. v10.0.1 includes those authored modules in one build, with the limited actual scopes below, not full coverage of weapons, crises, retinue, contracts, world events, biomes or all combat outcomes. PvP is unsupported.

### v10.0.1 verified scopes and earlier evidence

V29 is the previous release; V9b, V10 and V12k are distinct historical builds, not relabeled current tests. Current v10.0.1 is based on V13d: ordinary reverse-role battle, late join, separate trophies, split 60/30 each, XP, gear and paired save; fresh campaign startup in both local role orientations; native lethal spider tick with zero extra credit; two targeted Arena victories, wounded Druid/Lute support with HP persistence (690/345 each) and lute/short-bow destruction with other gear retained (710/355 each). These are specific native scenarios, some with private starting conditions, not every combination. Fog, Last Bloom, ordinary wounded persistence, shield/paired weapon destruction, recoverable drops, ordinary defeat/gear destruction, Arena XP persistence and physical two-PC Radmin remain unverified.

**v10.0.1 installation:** Setup and manual ZIP were tested in two separate installs: 125 identical files each (45 authored, 80 from a local installed game), missing-file repair, post-repair audit and removal preserving profiles. Physical two-PC Radmin remains unverified. No original game file is bundled.

### Feature readiness map

✅ V13d / v10.0.1 = a specific native current-build or current installer scope verified; ✅ V29 (historical) = a specific earlier scenario, not a new run; 🟡 partial = limited cases; 🧪 development = source, models or incomplete functionality; ⬜ planned / unverified; ⛔ unsupported. No row implies a whole block is complete. Earlier v9 results are preserved in the [previous map](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/blob/621788/README.md#english).

#### 1. Combat and controls

| Feature | Status | What works / what remains |
| --- | --- | --- |
| Joint turn-based combat | ✅ V13d | V29: ordinary battle through victory, each player controlled their fighters. V9b: both late-join orientations and full native battle. V10: separate current representative battle; not the whole campaign. V12k separately actual reversed ordinary battle with stock settlement/return. V13d current ordinary battle separately confirmed. V13d separate current actual reversed ordinary battle, stock settlement and return. |
| Enemy AI turns | 🟡 Partial | Native turns completed in V29; exhaustive AI branches remain open. V9b/V10: actual enemy turns and terminal events in sampled fights; not every enemy. V13d sampled current ordinary battle: actual native turns, 16 matched AP/FAT movements and 12 morale. |
| Hostile location battles | 🟡 Partial | Ruins tested in v9; V29 revalidation of camps, hideouts and other sites is open. |
| Late joining | ✅ V13d | V29: guest starts, host declines initial join and enters later; battle completed. V9b: both physical role orientations on one PC; V10: current representative reverse battle. V12k separate actual reversed ordinary battle accepted late join. V13d current actual reverse-role late join on one PC. |
| All join directions, solo and separate battles | 🟡 Partial | Earlier focused tests; both directions, remote allies, declines, NPC attacks, NPC vs NPC and independent outcomes remain. |
| Reinforcement notices and deployment | 🟡 Partial | V29 late entry worked in the tested case; loading lock, behind-ally deployment and all variants need validation. |
| Hotkeys, movement, Wait Turn | 🟡 Partial | F, Space, wait and clicks tested earlier; V29 confirmed separate control; full matrix open. |
| Withdrawal, ZOC, opportunity strikes, Footwork | 🟡 Partial | Earlier local withdrawal, Footwork and strike tests; all outcomes need current-build regression. |
| Melee weapons and shields | 🟡 Partial | Earlier weapon-family and empty-tile Split tests; full V29 matrix not established. V10: paired daggers and mixed pair in ordinary combat. Equipment destruction may refuse settlement; V12k targeted native scope only, see below. V12k targeted native Arena: host lute and guest short bow destroyed, exact originals absent on return; other items preserved. Shield remained intact, shield destruction unproven. |
| Bows, crossbows, thrown weapons, slings | 🟡 Partial | Earlier shots, reloads, slings and throwing attacks tested; all hit, shield and range cases remain. V12k guest short bow stock destruction 1→0 and retained arrows 10→9 through victory settlement; other weapon destruction types unproven. |
| Inventory, weapon swapping, ammunition and consumables | 🟡 Partial | Exact gear after stock refill confirmed in V29; all tactical swaps, grenades, potions and other consumables remain. V9b: native gear/refill and cold restore of six fighters; V10: current native gear/XP/pair. Equipment destruction remains open. V12k targeted native destruction of two exact items and paid Arena return; originals removed, other gear retained. Recoverable drops, ordinary battle/defeat and armor destruction not proven. |
| Dogs and wolves | 🟡 Partial | Summons tested earlier; full V29 regression remains. |
| Lethal spider-poison tick | 🟡 Partial | Two lethal ticks in an earlier native test; exact V29 repetition unconfirmed. V9b and V10: actual final stock spider tick, zero additional money/XP, one real trophy, paired save, return. Private priming, not organic perk proof. V13d separate current real final e11 scheduled spider tick, zero additional money/XP, one real trophy, six actors gear/ammo, paired save and stock return. Private initial poisoning, not organic perk proof. |
| All tactical biomes | 🟡 Partial | Forest, plains, snow, desert and swamp are in scope; full terrain and weather coverage remains. |
| PvP | ⛔ Unsupported | Unsupported and outside current co-op scope. |

#### 2. Arena

| Feature | Status | What works / what remains |
| --- | --- | --- |
| Regular cooperative Arena | ✅ V13d | Four real V29 wins with world return and payouts to both players. V9b: four paid victories, three on day one, fourth blocked, natural day-two reset. V10 combined Druid/Lute refused settlement; V12k targeted native run only. V12k one targeted real victory with lute/bow destruction, 680 split340/340, both native return. Private initial enemy HP≤45 and both item durability1 were seeded; actual break, victory, retained gear and payout are native. Not a current full daily cycle. V13d: separate actual wounded Druid/Lute support victory, 690 split345/345, both native return. Not a new full daily cycle. V13d: separate paid native victory with actual lute and short-bow destruction, 710 crowns total (355 each); both original destroyed items absent, remaining gear and ammo retained. Private accelerated setup: enemy HP 1–20, equipped armor zero (innate armor unchanged), four selected fighters boosted and weapon durability 1. Not organic balance, shield or paired-weapon destruction. |
| Four fighters shared between players | ✅ V29 (historical) | V29: 1+3, 2+2 and 3+1 lineups. V9b: actual 1+3/2+2/3+1, paid return. V13d: targeted four-seat 2+2 bout; other lineups verified earlier. |
| Three regular bouts per day | ✅ V29 (historical) | V29: three wins, fourth attempt rejected, new win the following day. V9b: actual third, blocked fourth, natural day reset. |
| Payouts, collars and fighter selection | 🟡 Partial | Split payouts and lineups verified; all UI, temporary collar and cancellation cases remain. V9b: four actual payouts, separate companies, cap4. Not full balance or Arena XP persistence. V12k one actual 680 payout (340 each) and both stock world return. |
| Tournaments, defeats, Arena follower | ⬜ Planned / unverified | Full lifecycle unverified; tournament limit is not intended to change. |
| Druid and summons in Arena | 🟡 Partial | Joint Arena summons are enabled in v10.0.1, additional to the four initial fighters. V9b: summons survived Druid death then retired and payout. V10 combined refused settlement after equipment destruction. V13d actual allied summons delivered the final two kills (e15/e21), paid return. Full ability/organic history remains unproven. |

#### 3. New mechanics and perks

| Feature | Status | What works / what remains |
| --- | --- | --- |
| Dual one-handed weapons | 🟡 Partial | Pair creation, main-hand exchange and tactical actions are enabled in supported ordinary campaign and Arena scenarios in v10.0.1; unrestricted release gates remain closed. V9b/V10: same daggers and dagger/shortsword, both phases and lethal second-phase skip. V12h: a true paired-weapon break is fail-closed without mutation, not supported synchronization. V12k and V13d actually confirmed nonbreaking dual attacks in ordinary battle. Not every pair, solo outcome or paired-weapon destruction is verified. V13d: separate paid native victory with actual lute and short-bow destruction, 710 crowns total (355 each); both original destroyed items absent, remaining gear and ammo retained. Private accelerated setup: enemy HP 1–20, equipped armor zero (innate armor unchanged), four selected fighters boosted and weapon durability 1. Not organic balance, shield or paired-weapon destruction. |
| Poisoner | 🟡 Partial | Enabled in tier 2 after co-op reaches READY (hidden in the initial solo campaign), and in supported battle scopes in v10.0.1. 50% spider-poison chance from dagger hits, stacking; V9b/V10 actual sampled effects. Not every weapon and combination has current-release native proof. V13d: actual spider poison after a successful Stab confirmed on both clients in ordinary combat. |
| Poisoned Prey / Daze | 🟡 Partial | Enabled in tier 3 after co-op reaches READY in v10.0.1. 70% on a successful hit against an already-poisoned target. Earlier actual threshold roll70 and refusal roll98; V9b/V10 observed effect on previously poisoned target. Full current-release combination coverage remains unproven. V13d: actual roll21 applied and roll98 refused on both clients. |
| Stat theft and other extra perks | 🟡 Partial | Extra perks and icons enabled in v10.0.1. 3% damage theft per hit until battle end; V9b/V10 observed 3% damage conservation. Not every extra perk or combination is native-proven in this release. V13d: matching damage gains and losses observed on both clients; not full extra-perk coverage. |
| Lone Wolf | 🟡 Partial | Enabled in v10.0.1: changed radius of 2 and movement cost of 1 while active. Full actual activation and terrain coverage in this release remains unverified. |
| Druid recruitment, talents and perk tree | 🟡 Partial | Druid capability, separate perk tree and recruitment rules are enabled in v10.0.1. Full organic hiring, progression, talents and persistence coverage is not yet established. V13d verified actual paid Druid recruitment by both players and ten stock perk-learning callbacks per owner, using private accelerated preparation of perk points. |
| Druid: blindness, summoning, healing, grove, thorns, web, meditation | 🧪 Development | Some effects passed focused native tests. Full branch was gated off in V29; all abilities, animations, cooldowns, AP and fatigue need validation. V10: 17 paid paired actions in incomplete scenario; full 8+3 per owner and terminal payout unproven. Two missing typed guest actions repaired. V13d both owners actually used Herbs, Grove and Meditation; four final tactical/strategic HP matched after stock victory. Fog range opportunity, passive Last Bloom, ordinary wound healing and full ability set remain unproven. Latest field test stopped before combat at character staging; Fog effect unverified. |
| Lute and songs | 🟡 Partial | Some effects tested earlier; morale, fatigue-restoration and healing songs for allies need full V29 testing. V10 some native songs observed; full combined scenario refused with destroyed equipment; global cap3 and all partner effects not complete. V12k actual host lute destruction 1→0, paid world return, exact original absent. The full combined ability/song set remains unproven by this scenario. V13d all three songs from both owners, global three healing-song cap and actual fourth refusal, paid actions, 690 split345/345 and four restored HP on world return. Private wounded/enemy HP setup; not organic playthrough. V13d: separate paid native victory with actual lute and short-bow destruction, 710 crowns total (355 each); both original destroyed items absent, remaining gear and ammo retained. Private accelerated setup: enemy HP 1–20, equipped armor zero (innate armor unchanged), four selected fighters boosted and weapon durability 1. Not organic balance, shield or paired-weapon destruction. |
| Rewards for 25 and 50 wins | ⬜ Planned / unverified | Planned; full reward and immunity lifecycle unverified. V9b actual battle and rank transitions 24→25 and 49→50 for both owners, from seeded prior counters and weakened enemies; not organic 50-win history. |

#### 4. World map and campaign

| Feature | Status | What works / what remains |
| --- | --- | --- |
| Independent companies and wallets | ✅ V13d | V29: separate companies, ownership, funds and paired saves in the tested cycle. V13d: distinct company wallets and trophies, paired save in representative ordinary battle. |
| Movement, partner visibility, smoothing and zoom | 🟡 Partial | Clicks, visibility, smoothing and zoom tested earlier; full V29 revalidation open. V9b/V10 actual both-company world routes following combat; not all visual/field cases. |
| Clock sync, x1/x2, host pause | 🟡 Partial | Pause tested earlier; absolute calendar, speed changes and independent world progress during battles need testing. V9b/V10 actual x1/pause/x2 and routes, not frame-perfect synchronization. V12k separate ordinary battle both actual routes and x1/pause/x2. V13d current actual ordinary world clocks and both routes, stock menu exit. |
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
| Shared loot and 50/50 funds | ✅ V13d | V29: 60 crowns split equally and distinct real items after ordinary combat; full loot and disconnect matrix remains. V9b/V10 actual 60 split30/30 and distinct trophies; DOT zero credit and one real trophy. V12k separate ordinary battle native distinct trophies and split payout. V13d current actual ordinary battle: distinct trophies and paid split. V13d separate DOT: zero extra payout, one native trophy, no duplication. |
| Shared market and resale | 🟡 Partial | V9 cross-player resale and persistence tested; full inventory and V29 open. |
| Food, wages, tools, repairs and battle-entry resources | 🟡 Partial | Full validation needed for suspended expenses while joining/fighting and normal expenses for others. |
| XP and equipment | ✅ V13d | V29: exact XP and post-battle equipment of all six fighters survived reload. V9b/V10 ordinary native payout XP/gear; V9b six-fighter cold restore. Arena XP and equipment destruction unproven. V12k targeted lute/bow destruction and other gear preserved. Not complete destruction/defeat or Arena XP validation. V13d exact four wounded strategic HP after Arena matching tactical end. Arena XP, ordinary wounded and paired-weapon break remain unproven. V12k separate ordinary battle actual gear/XP and pair. V13d current ordinary battle gear/XP confirmed; separate Arena wounded scenario does not prove ordinary healing. V13d: separate paid native victory with actual lute and short-bow destruction, 710 crowns total (355 each); both original destroyed items absent, remaining gear and ammo retained. Private accelerated setup: enemy HP 1–20, equipped armor zero (innate armor unchanged), four selected fighters boosted and weapon durability 1. Not organic balance, shield or paired-weapon destruction. |
| Save and resume | ✅ V29 (historical) | V29: both paired saves written, full restart, exact pair loaded; other save variants remain. V9b reverse-role actual paired cold reload; V10 current ordinary and DOT pairs. Not every save state. V12k separate ordinary paired save; cold reload for that pair not claimed. V13d current ordinary paired save bd3d3424eae4ef5a46af9593; no cold-reload claim. V13d current fatal DOT exact paired save; cold DOT restore not proven. Current paired write is verified; current cold reload not claimed. |
| Personal reputation | 🧪 Development | Separate business/moral reputation and host authority are integration goals; full lifecycle unverified. |
| Ambitions and oaths | 🟡 Partial | Both roles selected and resumed in earlier native tests; completion, rewards and persistence remain. |
| Retinue and follower effects | 🧪 Development | Source models and hiring/slot rules researched; full native lifecycle unverified. |

#### 6. UI and resilience

| Feature | Status | What works / what remains |
| --- | --- | --- |
| Co-op button, Host/Guest and menus | ✅ V13d | V29 both role orientations enter the shared world and return to the stock menu. V13d: both local Host/Guest orientations, shared world and stock menu exit; physical connection unverified. |
| Visuals, highlighting, animations and collapsible panel | 🟡 Partial | Full visual checks remain for buttons, tooltips, AP/fatigue availability, other-player controls and status notices. |
| Rejections, timeouts and reconnection | 🟡 Partial | Focused protections exist; lost acknowledgments, reentry, disconnects and all rollbacks need testing. |
| Full normal-campaign regression | ⬜ Planned / unverified | Unified build published as DEV; all cross-feature links and historical mechanics are not fully verified. V9b 605 compile / 546 syntax / 14 VM gates; actual native scope restricted. V10 distinct native trials; V12k targeted native proof only, not full campaign. V12k 605/605 compile and 546/546 syntax per lane, 15/15 permanent VM checks, historical 45 unavailable and 3 failures retained. Separate targeted actual native break outcome PASS, not full campaign. V13d 605/605 compile, 546/546 syntax per lane, 16/16 permanent VM including active healing; historical 45 unavailable and 3 failures retained. Separate actual wounded Arena return, not full campaign. |

#### 7. Networking and installation

| Feature | Status | What works / what remains |
| --- | --- | --- |
| Host and find games without manual IP | ✅ V13d | V29 verified on one PC with role reversal. V10 both native fresh FSI roles on one PC. Physical two-PC connection unverified. V13d current native FSI A/B, both create/join orientations on one PC, shared world and clean return. |
| Shared world and interchangeable client roles | ✅ V13d | Both role orientations passed in real V29 gameplay. V10 both physical role orientations on one PC, native same world and stock menu return. V12k separately actual native FSI both physical orientations on one PC with clean exit. V13d current evidence separate. V13d current native FSI A/B on one PC, actual stock menu retirement. |
| In-game Radmin VPN | 🟡 Partial | Experimental route built in; physical connection unverified. V10 role-neutral DEV integration; physical Radmin on two PCs unverified. V13d current native role-neutral both orientations on one PC; real physical two-PC Radmin remains unverified. |
| Two physical PCs | ⬜ Planned / unverified | Two separate PCs must test Radmin; arbitrary LAN is not guaranteed. |
| v10.0.1 Setup and manual install | ✅ v10.0.1 | Prior V29 install verified; current Setup and ZIP passed separate installs, exact 125 files each (45 authored and 80 from local game), missing-file repair and removal with profiles preserved. Embedded installation tested without GUI; GUI launch and physical Radmin not proven. |
| Stable release and compatibility | ⬜ Planned / unverified | DEV pre-release published; Setup GUI, other versions and full campaign remain unverified. |
| Expansion to 4–6 players | ⬜ Planned / unverified | Long-term goal after two-player stability. |

### Download and install

**First co-op session:** install the same release on both PCs and join the same private Radmin network. In Setup choose **Launch DEV (Radmin)**. The host starts an ordinary **A New Company** campaign: both difficulties Beginner, Random crisis, Ironman off. Save on day one, return to the main menu, choose **Co-op (DEV) → Host Game**; the guest chooses **Co-op (DEV) → Join Game**. The host confirms the guest and selects **Send save**. These were the settings of the tested day-one save; the actual late-game crisis and other origins have not been verified. [Detailed steps](SETUP.md).

Use the [Releases page](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/releases) and choose either v10.0.1 Setup or authored-only ZIP. Setup embedded package and manual ZIP match byte-for-byte; both isolated installed trees (45 authored and 80 locally sourced files, 125 each) passed installation audit, targeted repair and removal with profiles preserved. Installation code was exercised without GUI; manual GUI launch and physical Radmin are not established. The automatically generated Source code (zip) is not an installer. Do not copy the inner mod ZIP into your original installation in isolation. Follow the [installation guide](SETUP.md) for both methods and exact destinations.

The one-folder Setup automatically verifies or downloads official [Modern Hooks 0.7.0](https://github.com/MSUTeam/Modern-Hooks/releases/tag/0.7.0), [Node.js 24.21.0 x64](https://nodejs.org/download/release/v24.21.0/) and [PowerShell 7.7.0 x64](https://github.com/PowerShell/PowerShell/releases/tag/v7.7.0); manual-install users can download them separately. [Radmin VPN](https://www.radmin-vpn.com/) and a shared private network are separate requirements for the experimental Radmin preview. The installer does not change Windows network settings. [Download the recommended RU/EN one-folder Setup](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/releases/download/v10.0.1-pre-release/Battle-Brothers-Coop-v10.0.1-Setup.exe). This installer-only revision leaves gameplay unchanged: actual isolated install of 125 files, audit, missing-file repair and removal with profile retention were verified.

When reporting bugs, include the exact versions, host/guest role, action, result and relevant logs from both clients. Do not post passwords, private network tokens, private files or personal data.

[Project roadmap](ROADMAP.md) · [Install guide](SETUP.md) · [Changelog](CHANGELOG.md)
