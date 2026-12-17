# Проверка замечаний к v9 Preview / v9 Preview follow-up

Изменения разрабатываются отдельно. Опубликованный установщик v9 Preview не изменён.  
Changes are developed separately. The published v9 Preview installer is unchanged.

## Русский

| Замечание | Проверено | Ещё требуется |
| --- | --- | --- |
| Отход из зоны контроля | Воспроизведён обычным кликом: оба клиента дошли до одной клетки, но старая попытка перехвата не зарегистрировала ответку. Подготовлены исходные подклассы для 16 штатных типов противников; компиляция и тест согласованной реакции прошли. | Реальные попадание, промах/блок, несколько противников, гибель/бегство от удара, затем проверка обычного запуска. |
| Вторичные навыки | Отдельный тест: стена копий, стена щитов, удар дубиной и толчок щитом; проверены право на ход, эффект, перемещение и отказ повторного запроса. | Проверить штатные кнопки, анимацию и результат в игровом бою обоих клиентов. Другие навыки не добавлены этим изменением. |
| Панель арбалета | Тест: обновление панели после подтверждённого выстрела, перезарядки и смены оружия. | Подтвердить в игре на обоих клиентах, что перезарядка появляется без инвентаря. |
| Враги не нападают | Отдельный тест отличает настоящее достижение дистанции атаки ИИ от значка и простого сближения. | Подключить оборонительный бой из кампании хоста и гостя. |
| Городские патрули | Отдельный тест отбора и отображения видимых штатных патрулей; туман войны сохранён. | Увидеть те же патрули в игре, проверить их столкновения с врагами. |
| Наёмники | Отдельный тест на чтение штатного списка независимых компаний и резерв места среди значков. | Проверить реальные компании и отношения с фракциями в игре. |
| Еда и жалованье | Подготовлен замер обеих ролей вокруг существующего штатного расчёта без изменения экономики. | Воспроизвести на карте, после города и после загрузки; сверить списание за игровой час и выплату на следующий день. |
| Ctrl-атака и PvP | Проверка выделяет настоящего нейтрального патруля, но не меняет репутацию и не начинает бой. | Подключить согласованный бой с нейтральным отрядом. PvP требует отдельных враждебных сторон и расчёта результатов. |

## English

| Report | Verified | Still open |
| --- | --- | --- |
| Leaving zone of control | Reproduced by map click: both clients moved to the same tile, but the retired hook recorded no opportunity attack. Authored adapters for 16 stock enemy types compile; the scoped reaction passes an isolated test. | Native hit and miss/block, multiple enemies, death/flee, and normal-launch regression. |
| Secondary weapon skills | Isolated test covers Spearwall, Shieldwall, club Bash and shield Knock Back, including ownership, effect, displacement and replay refusal. | Stock controls, animation and paired outcomes in a real fight. Other skills are not included in this change. |
| Crossbow hotbar | Test checks refresh after committed fire, reload and swap. | Confirm Reload appears in game on both roles without opening inventory. |
| Enemies do not initiate attacks | Isolated test distinguishes actual AI attack range from markers and proximity. | Connect defensive encounter entry for host and guest. |
| Town patrols | Isolated test of visible stock patrol collection and map representation without revealing fog. | Verify real patrols and their encounters with enemies. |
| Mercenary companies | Isolated test of the stock independent-company list and marker capacity reservation. | Verify actual companies and their faction relationships in game. |
| Food and wages | Passive observer around the existing stock calculation on both roles; no economy changes. | Reproduce on the map, after town and after reload; measure hourly food and next-day wages. |
| Ctrl attack and PvP | Neutral patrol selection check neither changes relations nor starts combat. | Wire synchronized neutral encounters. PvP needs opposing sides and separate results. |
