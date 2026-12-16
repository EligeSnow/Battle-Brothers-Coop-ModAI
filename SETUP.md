# Battle Brothers Co-op: установка и тест / Setup and testing

## Русский

**Для обоих ПК используйте один Setup v3.** Он устанавливает отдельную папку `Battle Brothers Co-op v3`. Старые ручные исправления в неё копировать не нужно. Откройте ярлык из папки v3, а не ярлык старой установки.

В этом репозитории лежат исходники, а не готовый EXE. Setup берёт файлы из **уже установленной Battle Brothers GOG 1.5.0.15** и создаёт отдельную папку с ярлыком `Battle Brothers - Co-op`. Обычная установка и её сохранения не меняются. Для первого прогона на обоих ПК нужен один и тот же Setup и своя копия игры нужной версии.

### Первый тест на двух ПК через Radmin

1. Установите мод на обоих ПК, войдите в одну сеть Radmin и откройте лаунчер через ярлык. Отдельно обычную Battle Brothers запускать не нужно.
2. Хост создаёт игру. Гость ищет игры, выбирает появившуюся комнату и подключается. IP и ключи вручную не вводятся.
3. Проведите один общий бой до результата. Проверьте, что у каждого осталось своё сохранение.
4. Закройте обе копии. Хост снова открывает лаунчер и выбирает продолжение, а гость находит комнату и подключается. Проверьте, что этап кампании и результаты боя совпадают, а отряды и сохранения у игроков остались раздельными.

Если тест остановился, достаточно указать **шаг, роль (хост или гость) и точный текст ошибки**. Не публикуйте IP-адреса, данные VPN, ключи, файлы игры, журналы или сохранения.

Если комната помечена «другая сборка», проверьте, что оба запускают **новый ярлык, созданный одним и тем же Setup**. Старый тестовый ярлык может запустить другую сборку кооператива, даже если версия самой игры совпадает.

**Setup v3 на одном ПК:** установка, защищённое подключение, общий бой, отдельные сохранения и повторная загрузка прошли. На v2 два ПК через Radmin уже вошли в один мир, но в бою были ошибки. Полный цикл v3 на двух ПК ещё не проверен. Согласованного отступления и боёв на арене пока нет.

## English

**Use the same Setup v3 on both PCs.** It creates a separate `Battle Brothers Co-op v3` folder. Do not copy older manual patches into it. Use the shortcut from v3, not the older installation.

This repository contains source code, not the finished EXE. Setup uses an **existing Battle Brothers GOG 1.5.0.15 installation** to create a separate folder and a `Battle Brothers - Co-op` shortcut. It leaves the original installation and its saves alone. For the first playtest, use the same Setup on both PCs and a separate copy of the required game version on each.

### First two-PC Radmin playtest

1. Install the mod on both PCs, connect them to the same Radmin network, and open the launcher with the shortcut. Do not separately start the stock game.
2. The host creates a game. The guest finds the room, selects it, and joins. No manual IP address or key entry is needed.
3. Finish one shared battle and check that each player has a separate save.
4. Close both copies. The host reopens the launcher and continues; the guest finds the room and rejoins. Confirm both players see the same campaign progress and battle outcome while retaining their separate parties and saves.

If the test stops, report the **step, role (host or guest), and exact error text**. Do not post IP addresses, VPN details, keys, game files, logs, or saves.

If a room is marked as a different build, check that both players use **the new shortcut created by the same Setup**. An older development shortcut may launch a different co-op build even when the base game version matches.

**Setup v3 on one PC:** installation, protected connection, shared combat, separate saves, and cold restart passed. Two PCs reached one world with v2 over Radmin, but combat had issues. The full two-PC v3 cycle is not yet verified. Coordinated retreat and arena combat are not yet available.
