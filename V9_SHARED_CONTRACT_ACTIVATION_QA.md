# Общий контракт / Shared contract

На двух клиентах одного ПК оба нашли один и тот же уже существующий штатный контракт Drive Away Bandits. Обе копии прошли штатное окно переговоров, перевели этот контракт в Running и подтвердили готовность друг другу. Прогон использовал автоматические вызовы штатных кнопок, а не ручные клики. Проверка не создаёт предложения и не ослабляет проверку совпадения задания. Если общего задания нет, фиксируется отказ, а не успех.

Выплаты обоим после одного боя, загрузка, видимый интерфейс и LAN/Radmin на двух ПК этим прогоном не проверялись. Модуль выплат также отклоняет попытку сдачи вдали от работодателя; это покрыто отдельным тестом логики, а не двухклиентским боем.

Two clients on one PC discovered the same pre-existing stock Drive Away Bandits offer. Both went through stock negotiation, activated that contract, and independently confirmed readiness. The test drives native button callbacks rather than physical clicks. It never creates an offer; missing or incompatible stock offers fail closed.

This test does not verify a shared battle, dual payout, reload, visual UI, or two physical PCs over LAN/Radmin. A separate policy test verifies that off-site turn-in cannot pay or consume the receipt.
