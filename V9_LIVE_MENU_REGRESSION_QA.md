# Штатные окна v9 / Stock menu regression

На двух клиентах одного ПК прошли отдельные сквозные прогоны:
- Из обычного предложения «Прогнать бандитов» оба вызвали явные действия приглашения/принятия, сыграли один совместный бой с одним контрольным защитником, сохранили общий результат и получили по одной штатной выплате.
- В одном штатном магазине хост продал колчан с тремя болтами и гость купил его; затем гость продал изношенный доспех и хост купил его. В обоих случаях проверены состояние предмета, кассы, наличие только у покупателя и отсутствие дублей. Обработчики обычных витрин дополняются вкладкой «Товары напарника».

В прогонах вызваны реальные игровые обработчики; ручные клики и внешний вид не проверены. Отдельные прежние тесты сохраняли завершённую рыночную сделку и два трофея, но сериализация текущего реестра, обычное окно трофеев, два физических ПК и установщик остаются отдельными проверками.

Two clients on one PC passed two separate native regressions. A real stock bandit offer reached explicit invitation and shared acceptance, one focused shared siege and one local payout per player. In a stock marketplace the host sold three bolts and the guest bought them; then the guest sold a worn surcoat and the host bought it. Exact items, both balances and no duplicate ownership were checked.

Native handlers were exercised by a controlled driver, not physical mouse clicks or a visual review. Earlier isolated tests validated cold restore of one completed sale and two trophies. Ordinary ledger restart, complete trophy UI, two physical PCs and the installer are separate gates.
