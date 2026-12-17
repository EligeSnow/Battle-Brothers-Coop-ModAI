# Сетевой мост для обычного режима / Live application transport

Обычный сетевой мост собирается отдельной опцией `BBCOOP_APPLICATION_LANE`; её нельзя совместить с `BBCOOP_APPLICATION_LANE_QA`. Сетевые вызовы доступны только в подключённой сессии с живой связью. Приглашение и подтверждение контракта обслуживаются разными логическими очередями, а рынок и трофеи имеют отдельные каналы. Сетевой ACK подтверждает доставку, а не списание денег или выдачу предмета.

Сборка Release, сетевой CTest и одна перепродажа колчана через настоящий игровой мост на двух клиентах одного ПК прошли. Нативный код не выпускался как Setup, все обычные окна целиком не проверены.

The release-facing application facade is a distinct, opt-in build option incompatible with explicit QA entry points. It requires a joined live peer. Invitation and activation use separate logical inboxes; trophies and markets use separate channels. A transport ACK proves delivery only.

Release compilation, the network CTest and one quiver sale through the actual bridge on two clients on one PC passed. This is not a published Setup or a full UI acceptance test.
