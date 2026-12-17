# v9: protected application channel and resale witness

## Русский

Отдельный двусторонний канал передаёт документы рынка, трофеев и контрактов поверх существующего защищённого соединения. Каналы независимы, повтор пакета не повторяет доставку приложению, подтверждение доставки не считается покупкой, выдачей трофея или выплатой. Пока подтверждённое сообщение не обработано или пакет ждёт ответа, транспорт не разрешает начать согласование следующей контрольной точки. Публичный установщик не менялся.

Проверено: полные тесты `bb-coop-network-test` и `bb-coop-transport-test`; затем два игровых клиента на одном ПК с тестовой DLL, штатная продажа и покупка подержанного копья в одном городе через новый канал. Продавец получил деньги один раз, покупатель заплатил один раз; после покупки предмет исчез из обоих списков товаров. Временная тестовая DLL заменялась только в изолированной копии и была восстановлена после проверки.

Это один сценарий с копьём, не полноценный общий рынок. Обратное направление (гость продаёт хосту), сохранение рыночных записей, реальное общее окно трофеев и штатные общие контракты ещё проверяются отдельно. Не два физических ПК. Нативные функции доступны только при сборке с `BBCOOP_APPLICATION_LANE_QA=ON`, затем требуется явное включение тестовым сценарием в обеих ролях.

## English

The authenticated connection now has independently ordered trophy, market and contract document lanes. Retransmission does not redeliver the same document. A delivery receipt never certifies a purchase, loot deposit or payout. An outstanding document blocks the start of checkpoint agreement. The public installer is unchanged.

Both native transport/network suites passed. Two game clients on one PC then used the QA bridge to sell and buy one worn spear in the same town over the new lane. Seller credit and buyer debit each happened once, and the item was removed from both sale lists. Only the isolated fixture's bridge was staged temporarily and then restored.

One test item, not a finished shared market. Guest-to-host sale, market persistence, live loot and stock shared-contract settlement remain to be verified. No two-physical-PC run. Native entry points require `BBCOOP_APPLICATION_LANE_QA=ON` and explicit QA arming on both roles.
