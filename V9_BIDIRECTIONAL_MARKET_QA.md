# Native market witness in both directions / Проверка перепродажи в обе стороны

RU: В том же городе получено ровно по одному копью с сохранённым состоянием в двух независимых сценариях: продавал хост, покупал гость; затем продавал гость, покупал хост. Два клиента одного ПК. Контрольный третий прогон использовал отдельную тестовую DLL и штатный обработчик действия магазина через точечное дополнение; оба подтвердили одну операцию, тестовый продавец получил деньги один раз, покупатель оплатил одну покупку и предмет исчез с продажи. Отдельная временная DLL восстановлена после проверки.

EN: Two local clients verified the exact same-condition spear handoff both ways in independent runs: host sells to guest, then guest sells to host. A third run used the separate QA bridge and the native shop action callback through its opt-in adapter. Both sides confirmed one sale/purchase with no duplicate listing. The temporary bridge was restored afterwards.

RU: Это один предмет, не полноценный общий рынок. Не проверены сохранение сделки после перезапуска, покупка любых предметов, подключение реального интерфейса для игроков и два физических ПК. Для опционального прогона нужен собственный локальный эталонный скрипт магазина GOG; файлы игры не публикуются, установщик не выпущен.

EN: One item, not a finished common market. Restart durability, arbitrary items, player-facing release integration, and two physical PCs remain unverified. The opt-in witness requires a locally extracted stock town-screen fixture from an owned GOG install. No stock game files or installer are published here.
