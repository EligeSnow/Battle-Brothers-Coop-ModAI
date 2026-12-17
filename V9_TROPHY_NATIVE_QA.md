# Общие трофеи: игровой прогон / Shared trophies: native game run

## Русский

На двух игровых клиентах одного ПК прошёл отдельный QA-бой с одним штатным защитником. Оба клиента подтвердили победу, штатное окно трофеев открылось у обоих. Два тестовых предмета достались разным игрокам, автоматические вызовы проверяли те же штатные обработчики выбора и выхода из окна. Оба клиента записали отдельные тестовые сохранения после общего подтверждения.

После полного перезапуска каждый загрузил своё сохранение: совпали бой и очищенные руины, у хоста остался первый предмет, у гостя второй, причём в каждом рюкзаке найден ровно один ожидаемый экземпляр. У обычных сохранений ничего не изменилось. Нативные проверки: `BB_PREVIEW_LOCATION_TROPHY_SHADOW=PASS` и `BB_PREVIEW_PAIRED_TROPHY_COLD=PASS`.

Ограничения: окно запускалось с QA-флагами, использовались два контролируемых предмета и облегчённый бой. Мышью оба окна и внешний вид ещё нужно проверить отдельно, как и повторный бой, предметы вне проверяемого набора, разрыв связи, два физических ПК и установщик. В общем контракте выплата обоим не подтверждена.

## English

Two game clients on one PC completed an isolated QA battle with one native defender. Both confirmed victory and opened the stock loot screen. Two fixture items went to different players; automated calls exercised the native select/leave callbacks. Both clients wrote separate shadow saves after shared agreement.

On cold restart, each client reloaded its own save and confirmed the same battle and cleared ruins. The host retained the first item, the guest retained the second, and each stash held exactly one copy of its expected item. Ordinary saves were untouched. Native checks: `BB_PREVIEW_LOCATION_TROPHY_SHADOW=PASS` and `BB_PREVIEW_PAIRED_TROPHY_COLD=PASS`.

Limits: QA flags, two controlled stock items, and a focused encounter. Manual mouse and visual checks, repeat encounters, wider item coverage, disconnects, physical two-PC play, and release installation remain open. Joint contract payout to both players is not yet verified.
