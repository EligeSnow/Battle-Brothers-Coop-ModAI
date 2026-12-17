# Передача через рынок / Market handoff

Два клиента на одном ПК подтвердили перепродажу доспеха с износом 17,25 и колчана с тремя болтами. Для доспеха продавал гость, для болтов хост. Штатный обработчик магазина списал цену у покупателя и поместил точный предмет в его инвентарь; продавец получил оплату один раз, предмет исчез со стороны продавца. Расширяемый ассортимент проверяется фактической попыткой добавления, а не наличием пустых ячеек. При неоднозначном результате нового списания не происходит.

Это не подтверждает сохранение или восстановление сделок после перезапуска, работу для всех предметов и работу на двух физических ПК. Установщик не выпущен.

Two clients on one PC verified resale of a surcoat at 17.25 condition and a quiver with exactly three bolts. Guest sold the surcoat; host sold the bolts. The stock shop handler charged the buyer and placed the exact item in their stash; the seller was paid once and the item left their stock. A growable shop can add a row without an existing free slot. An uncertain callback result is not retried.

Persistence/restart, unrestricted item categories, and two physical PCs remain unverified. No installer was released by this test.
