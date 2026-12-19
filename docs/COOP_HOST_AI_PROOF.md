# Ход вражеского ИИ / Enemy AI turn

**Русский.** Два клиента на одном ПК подтвердили два последовательных хода бандитов. Хост выбрал действия, гость воспроизвёл те же действия без запуска собственного ИИ для проверяемых бойцов. Пять событий: обычный укол, отложенная контратака, три пробивающих укола. Совпали попадания и промахи, здоровье, броня, усталость, боевой дух и переход к тому же следующему бойцу. Регрессия: `BB_COOP_HOST_AI_DAGGER_REAL_SEQUENCE=PASS turns=2`.

Это отключённый по умолчанию тестовый путь. Полный раунд, движение вражеского ИИ, другие классы атак, бой гостя с хостом на карте и игра на двух физических ПК этим не подтверждены. Публичный установщик не изменён.

**English.** Two clients on one PC confirmed two consecutive raider turns. The host selected the actions and the guest replayed them without evaluating the tested enemies' AI. Five events matched: Stab, a delayed Riposte, and three Punctures. Hit/miss, vitals, fatigue, morale and the subsequent actor agreed. Regression marker: `BB_COOP_HOST_AI_DAGGER_REAL_SEQUENCE=PASS turns=2`.

The test path is off by default. This does not verify a full round, enemy movement, other attack families, host-authoritative guest-only battles while the host stays on the map, or physical two-PC play. The public installer was not changed.
