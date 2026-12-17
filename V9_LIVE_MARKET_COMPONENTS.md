# Рынок в обычной игре: узлы интеграции / Live market integration pieces

Отдельными тестами проверены канонические сообщения на базе координат города, показ карточек без копирования предметов в казну, явное действие покупателя, единая бронь хоста, однократное подтверждение и защита от переповтора при обрыве связи. Оригинальный предмет продавца удерживается вне обычного прилавка. Покупатель использует штатную цену своего отряда; цена и путь к игровому скрипту не передаются. Проверка сохранения состояния реестра держит спорную бронь вне доступных товаров и не повторяет списание.

Это модули для интеграции. Рынок в штатном интерфейсе, обе стороны продажи, сохранение незакрытых объявлений внутри обычной игры и Setup не подтверждены этим тестом.

Unit tests cover canonical town-scoped messages, detached display rows, explicit purchase input, host reservation, stock escrow, exact grant scope, and no retry of uncertain writes. The buyer uses local native pricing. No price or script path travels over the wire. Ledger restore keeps uncertain reservations on hold and never reapplies a purchase.

These are integration components, not an installed market UI. This does not certify native listing persistence, two-way checkout in ordinary gameplay or the installer.
