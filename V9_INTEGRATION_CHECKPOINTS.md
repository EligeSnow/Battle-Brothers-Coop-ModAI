# v9: resale, shared trophies and shared contract integration checkpoints

## Русский

- Рынок: отдельный тест штатного магазина ранее подтвердил перепродажу одного копья. Новый наблюдатель проверяет фактическое перемещение именно проданного экземпляра и начисление денег. Автономным тестом проверены два направления перепродажи, город, резервирование и защита от дублей. Нужны привязка к магазину в игре, аутентифицированный обмен и запись завершённых операций в сейв.
- Трофеи: обычный жест переноса из штатного окна направляет запрос хосту; второй запрос и выход блокируются до подтверждения. Проверены обработчики и точка подключения, но не полноценное окно в бою. Нужны подтверждённая выдача предмета и проверка двух клиентов.
- Контракты: проверен отдельный адаптер, который принимает явный выбор общего задания и последующее штатное подтверждение игрока. Не включён в живой интерфейс; две выплаты за общий квест не проверялись.
- Исходники и тесты. Установщик не изменён.

## English

- Market: the earlier native shop test covered one spear. The new observer attests the exact sold object and gold delta; standalone tests cover both directions, town scope, reservation, and duplicate prevention. Live shop binding, authenticated messages, and durable receipts remain.
- Trophies: the opt-in native results adapter converts the standard drag into a host request and blocks a second request or exit while pending. Callback and staging tests passed; the live window and two-client inventory commit are not verified.
- Contracts: a standalone adapter verifies an explicit shared choice followed by the same player's stock confirmation. The live menu and dual payout remain unverified.
- Source and tests only. No installer changes.
