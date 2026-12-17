# Рынок после перезапуска / Market after cold restart

На двух клиентах одного ПК хост продал колчан с тремя болтами, гость купил его штатным обработчиком. Изолированные профили записали отдельные контрольные сейвы. После полного перезапуска в обоих клиентах проверены исходный рынок, обе кассы и точное состояние предмета: в магазине и у продавца предмета нет, у покупателя он один, с тремя болтами.

Это проверка завершённой сделки, не проверка незакрытых объявлений, прерванного перевода или прямого обновления открытых окон на двух физических ПК. Контрольные сейвы и тестовая DLL не входят в установщик.

On one PC, the host sold a quiver with three bolts and the guest bought it via the native handler. Both isolated profiles wrote shadow saves. After a cold restart, both wallets and the original marketplace were checked: the seller and market no longer had the item, and the buyer owned exactly one quiver with three bolts.

This verifies a completed purchase, not unclaimed listings, interrupted checkout, live window refresh or two physical PCs. Shadow saves and the test DLL are not installer inputs.
