# Battle Brothers Co-op: установка и тест / Setup and testing

## Русский

Готовые установщики находятся в [GitHub Releases](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/releases). В ветке репозитория лежат исходники. Setup берёт файлы из **уже установленной Battle Brothers GOG 1.5.0.15** и создаёт отдельную папку с ярлыком `Battle Brothers - Co-op`. Обычная установка и её сохранения не меняются. Для первого прогона на обоих ПК нужен один и тот же Setup и своя копия игры нужной версии.


### Setup v8 Turn and Map Preview

Установите один и тот же v8 на оба ПК и откройте новый ярлык. Папку v7 переустанавливать или удалять не нужно. В бою **пробел / Wait Turn** откладывает ход бойца до конца очереди, **F** завершает ход, **R** пропускает оставшиеся ходы своего отряда. Колёсико масштабирует карту независимо от того, чей ход. На глобальной карте плавнее отображается отряд напарника; скорость и маршрут собственного отряда не меняются.

Обычный вход во вражескую локацию в коопе временно блокируется, чтобы не открыть два независимых боя. Общие бои за контрактные локации, вступление напарника в такие бои и выход из зоны контроля с ответным ударом пока не поддерживаются.

### Setup v7 Combat Input Preview

v7 устанавливается отдельно от v6. Установите одинаковый Setup на два ПК, откройте новый ярлык и начните новый тестовый сеанс. В бою F и пробел передают ход, R пропускает оставшиеся ходы только вашего отряда в текущем раунде. Смена основного оружия поддерживается между рукой и карманом, когда в другой руке ничего нет. Подбор с земли и прочие изменения боевого инвентаря пока отключены.

Если бой перестал синхронизироваться, подтверждение возвращает в главное меню, не записывая неподтверждённый бой. Можно продолжить с последней парной контрольной точки, если она была создана.

### Setup v5 Preview: продолжение

v5 устанавливается отдельно от v4. После пробного боя дождитесь, пока оба клиента вернутся на карту и создадут контрольную точку. Закройте обе игры. На том же ПК, который был хостом, откройте **Battle Brothers - Co-op** и выберите «Продолжить». Гость находит эту комнату из своей установки v5. Сохранения и продолжение от v4 и v5 не смешиваются.

Это проверка загрузки и движения после одного боя, не обещание полноценной долгой кампании. Физические два ПК и ручной визуальный прогон пока не подтверждены.

### Setup v4 Preview

Пробная сборка для **одного подготовленного совместного боя**, не полная кампания. На каждом ПК нужен один и тот же Setup и установленная GOG 1.5.0.15. По умолчанию v4 создаёт свою папку `Battle Brothers Co-op v4`; v3, обычная игра и её сохранения не перезаписываются.

На одном ПК проверены две чистые установки, вход двух игровых клиентов, движение, смена хода, штатный ИИ, удары, победа и два локальных сохранения. Сохранения проверочного боя раздельные; продолжение этой сессии из меню v4, обычная кампания, весь набор умений и реальная игра на двух ПК через Radmin не проверены. Первый тест v4 можно закончить после победы и сохранения. Команда Retreat проверена для отдельного своего бойца у края, не для всего отряда.

### Первый тест на двух ПК через Radmin

1. Установите мод на обоих ПК, войдите в одну сеть Radmin и откройте лаунчер через ярлык. Отдельно обычную Battle Brothers запускать не нужно.
2. Хост создаёт игру. Гость ищет игры, выбирает появившуюся комнату и подключается. IP и ключи вручную не вводятся.
3. Проведите один общий бой до результата. Проверьте, что у каждого осталось своё сохранение.
4. Только для режима v3: закройте обе копии. Хост снова открывает лаунчер и выбирает продолжение, а гость находит комнату и подключается. Проверьте, что этап кампании и результаты боя совпадают, а отряды и сохранения у игроков остались раздельными.

Если тест остановился, достаточно указать **шаг, роль (хост или гость) и точный текст ошибки**. Не публикуйте IP-адреса, данные VPN, ключи, файлы игры, журналы или сохранения.

**Проверено на одном ПК:** установка, создание мира, защищённое подключение, общий бой и раздельное сохранение. **На двух ПК через Radmin:** результат пока не подтверждён.

## English

Download installers from [GitHub Releases](https://github.com/EligeSnow/Battle-Brothers-Coop-ModAI/releases). The repository branch contains source code. Setup uses an **existing Battle Brothers GOG 1.5.0.15 installation** to create a separate folder and a `Battle Brothers - Co-op` shortcut. It leaves the original installation and its saves alone. For the first playtest, use the same Setup on both PCs and a separate copy of the required game version on each.


### Setup v8 Turn and Map Preview

Install the same v8 on both PCs and open the new shortcut. The v7 installation can remain in place. In combat, **Space / Wait Turn** postpones the current fighter to the end of the queue, **F** ends the turn, and **R** skips the rest of your company's turns in the round. The mouse wheel zooms independently of turn ownership. On the campaign map, the other company is drawn with smoother transitions without changing your own route or speed.

Stock hostile-location entry is temporarily blocked in co-op to prevent two unrelated battles. Shared contract location battles, joining those fights and leaving enemy zones of control with opportunity strikes are not yet supported.

### Setup v7 Combat Input Preview

v7 installs beside v6. Install the same Setup on both PCs and open the new shortcut to start a fresh test session. F and Space end the current turn. R skips only your own fighters' remaining turns in the current round. Main-hand swaps between hand and bag are supported with an empty off hand. Ground looting and other tactical inventory changes are disabled for now.

If combat stops synchronizing, accepting the dialog returns to the main menu without saving the unconfirmed fight. Continue from the last paired checkpoint if one exists.

### Setup v5 Preview: continuing

v5 installs beside v4. After the preview battle, wait for both clients to return to the map and write a checkpoint, then close both games. Open the **Battle Brothers - Co-op** shortcut on the original host PC and choose Continue. The guest finds that room from their v5 install. Do not mix the version-specific v4 and v5 saves or resume rooms.

This covers resuming and moving after one battle, not an unrestricted campaign. Two physical PCs and manual visual verification are still unconfirmed.

### Setup v4 Preview

A preview for **one prepared shared battle**, not a full campaign. Both PCs need the same installer and an existing GOG 1.5.0.15 copy. The v4 default folder is separate from the base game and v3.

Two clean installs, native local battle entry, movement, end-turn, native AI, attacks, victory and two local saves passed on one machine. Preview menu resume, general campaign play, full skill coverage and Radmin on two physical PCs are unverified. End the first v4 playtest after victory and saving. Retreat is for one owned fighter at the border, not a whole company.

### First two-PC Radmin playtest

1. Install the mod on both PCs, connect them to the same Radmin network, and open the launcher with the shortcut. Do not separately start the stock game.
2. The host creates a game. The guest finds the room, selects it, and joins. No manual IP address or key entry is needed.
3. Finish one shared battle and check that each player has a separate save.
4. In v3 only, close both copies. The host reopens the launcher and continues; the guest finds the room and rejoins. Confirm both players see the same campaign progress and battle outcome while retaining their separate parties and saves.

If the test stops, report the **step, role (host or guest), and exact error text**. Do not post IP addresses, VPN details, keys, game files, logs, or saves.

**Verified on one PC:** installation, world creation, protected connection, a shared battle, and separate saves. **Two PCs via Radmin:** not yet confirmed.
