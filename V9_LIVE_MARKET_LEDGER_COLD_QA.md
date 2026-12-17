# Непроданный рыночный лот после загрузки / Unsold listing after cold restart

После двух встречных сделок в обычном магазине хост выставил колчан с четырьмя болтами. Гость увидел его в общем списке, но не купил. Две отдельные контрольные копии сохранены и открыты заново. Сверка игры подтвердила, что лот восстановился в реестре хоста, исходный продавец удерживает его вне рюкзака, а в обычной витрине и рюкзаках дубля нет. Также сохранился уже купленный колчан с тремя болтами и суммы, записанные до загрузки.

Это сквозной локальный прогон обычных обработчиков и тестового сохранения, не LAN между физическими ПК. В этой же ветке добавлено согласование и производственный драйвер общих трофеев: автономные тесты проходят, его полная проверка в игре и Setup ещё не завершены.

After two purchases through one stock marketplace, the host listed a third item: a quiver with four bolts. The other player saw but did not buy it. After both isolated candidate saves were closed and reloaded, the host ledger restored that listing. It did not reappear in either player's stash or ordinary vendor stock. The completed three-bolt purchase and both saved balances were also checked.

This is a local native controlled regression, not a physical LAN test. Production-facing trophy agreement and driver have separate unit coverage; their full in-game integration and the installer are not yet certified.
