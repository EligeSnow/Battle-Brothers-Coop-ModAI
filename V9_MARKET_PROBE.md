# Проверка перепродажи / Market handoff probe

RU: В чистом контрольном прогоне первый игрок продал тестовое копьё со специально выбранным состоянием. Штатный рынок принял предмет и заплатил, но у второго игрока в том же городе этот экземпляр не появился.

EN: In the baseline, the first player sold a test spear with a distinct condition. The native market received it and paid, while the second player could not see that exact listed item in the same town.

RU: В изолированном прототипе хост удалил у себя этот экземпляр перед выдачей разрешения. У второго он появился в правильном магазине, был куплен штатным действием и исчез из магазина. Проверены состояние предмета, одна продажа и одна покупка.

EN: In the isolated handoff, the host removed the exact item before granting it. It appeared in the correct remote shop, was purchased through the native action, and was no longer listed. The probe checked item condition, one sale, and one purchase.

Use `test_bbcoop_market_stock_visibility_overlay_qa.ps1` on both disposable role generations after the scoped preview is staged. Omit `-ShareSale` for the baseline, or use it for the positive case. The prototype uses an exclusive QA vote lane after the paired checkpoint; never enable it in an installed game or simultaneously with a real contract vote. Look for matching `COOP_MARKET_QA_TRANSFER_CONFIRMED` lines.

RU: Это тест одного предмета на двух клиентах одного ПК, не общий рынок в релизе. Обратное направление, произвольные товары, сохранение списка и сбой связи не подтверждены.

EN: This is a one-item test on two clients on one PC, not an installed shared market. Reverse direction, arbitrary items, persisted stock and disconnect recovery are unverified.
