# Подготовка закрытого теста / Private playtest preparation

## Русский

Сначала каждому игроку нужна своя отдельная тестовая копия Battle Brothers GOG 1.5.0.15 (x86), одинаковый локально подготовленный оверлей и одинаковая сборка моста. Репозиторий не содержит игровых файлов и не устанавливает мод автоматически.

Для ручного сценария оба выбирают `-ReviewedScenario -ManualDemo -Visible`. Сначала сравните отпечаток сборки и проверьте каждую роль через `-ValidateOnly`: этот режим не открывает сетевого подключения. Запуск допускает только согласованные частные адреса; проброс портов в Интернет не нужен и не входит в этот тест.

Ручной прогон на двух физических компьютерах пока не проверен. Автоматический прогон двух отдельных ролей проверен на одном ПК.

## English

Both players need a separate exact Battle Brothers GOG 1.5.0.15 x86 test installation, matching locally prepared overlays, and matching bridge builds. The repository does not ship game files or automatically install the mod.

For the manual scenario, both roles choose `-ReviewedScenario -ManualDemo -Visible`. Compare the build fingerprint and run each role with `-ValidateOnly` first; this does not open a network connection. The launcher accepts only agreed private addresses. Public port forwarding is neither required nor part of this test.

A manual run on two physical computers is not yet verified. An automated run with two separately launched roles on one PC has passed.

## Патруль / Patrol

Для пробного патруля выберите `-SharedPatrolDemo` на обеих сторонах и в проверке отпечатка; этот вариант заменяет обычное приглашение знакомым заданием «Join patrol». Ручной режим по-прежнему требует `-ManualDemo -Visible`.

For the trial patrol, select `-SharedPatrolDemo` on both roles and in the fingerprint check. It replaces the regular encounter prompt with “Join patrol.” Manual mode still requires `-ManualDemo -Visible`.

## Проверка своего адреса / Confirming your local address

Добавьте `-CheckLocalInterface` к `-ValidateOnly`, чтобы проверить свой локальный частный адрес без подключения к напарнику. При реальном запуске эта проверка обязательна. Проверка не доказывает, что другой компьютер доступен.

Add `-CheckLocalInterface` to `-ValidateOnly` to check your own private address without connecting to the other player. The actual launcher always checks it. This does not prove that the other computer is reachable.

## Проверка связи до запуска игры / Connectivity before launching the game

Соберите цель `bb-coop-peer-probe-qa`. Для запуска проверки без игры есть `start_bbcoop_peer_probe_qa.ps1`. Обе стороны указывают свою роль, свой частный адрес, адрес напарника и одинаковый порт. `-ValidateOnly` проверяет параметры без отправки пакетов. Для самого теста нужен отдельный одинаковый временный ключ для проверки связи. Не храните его в репозитории. Локальный прогон: `run_bbcoop_peer_probe_qa.ps1`.

Build `bb-coop-peer-probe-qa` and use `start_bbcoop_peer_probe_qa.ps1` to check the connection without the game. Both sides provide their role, local private address, the other peer's address, and the same port. `-ValidateOnly` checks settings without sending packets. Both parties use the same separate temporary probe key; do not commit it. The automated local check is `run_bbcoop_peer_probe_qa.ps1`.

## Согласованная точка сохранения / Agreed checkpoint

`-JourneyAgreementDemo` включает тестовый патруль, короткий маршрут после боя и запись отдельной точки после согласования клиентами. Укажите этот режим у обоих игроков, при вычислении отпечатка и в `-ValidateOnly`. Отпечаток обычного патруля не подходит. Автоматический сценарий проверен с двумя раздельно запущенными клиентами на одном ПК. Это не произвольное сохранение кампании и не доказательство работы на двух физических ПК.

`-JourneyAgreementDemo` includes the trial patrol, a short post-battle route and a separate checkpoint once both clients agree. Use the same switch for both roles, their fingerprints and `-ValidateOnly`. The basic patrol fingerprint will not match. The automatic scenario has been verified with separately launched clients on one PC. It does not enable arbitrary campaign saves or demonstrate operation on two physical PCs.

## Совместимость при соединении / Compatibility at connection time

Ключи закрытого запуска дополнительно привязаны к локальному отпечатку. Если сборки различаются, общий временный ключ сам по себе не позволит подключиться. Обновите скрипты с обеих сторон. Автоматические локальные проверки: `run_bbcoop_peer_probe_qa.ps1 -ExerciseBundleBinding` и `run_bbcoop_peer_probe_qa.ps1 -RejectBundleMismatch`.

Private launch keys are also bound to the local fingerprint. If builds differ, a shared temporary key is not enough to connect. Update the scripts on both sides. Automated local checks: `run_bbcoop_peer_probe_qa.ps1 -ExerciseBundleBinding` and `run_bbcoop_peer_probe_qa.ps1 -RejectBundleMismatch`.

## Отдельная панель запуска / Optional Windows launcher panel

Запуск из папки проекта в PowerShell 7: `pwsh -STA -File .\start_bbcoop_playtest_panel_qa.ps1`. Это отдельное окно, а не кнопка в игре. Оно использует уже подготовленную тестовую копию и сценарий `-JourneyAgreementDemo`; установку не выполняет. В обеих ролях сначала нажмите «Проверить без подключения», сверьте отпечатки сборки, а SHA-256 исходного мира возьмите из результата проверки хоста. Временные ключи нужны только для реального подключения. Поля скрывают ключи, панель их не сохраняет.

From the project directory in PowerShell 7, run `pwsh -STA -File .\start_bbcoop_playtest_panel_qa.ps1`. This opens a separate window, not an in-game button. It uses the prepared QA installation and the `-JourneyAgreementDemo` scenario; it does not install the mod. Run the no-network check first for both roles, compare fingerprints, and take the world SHA-256 from the host's validation result. The temporary keys are needed only for a real connection. The fields are masked, and the panel does not save the keys.

## Кнопка LAN в главном меню / LAN button in the main menu

После запуска двух подготовленных копий через панель каждый игрок выбирает **LAN Co-op (test)** в главном меню. Это открывает уже подготовленную сессию: роли, частные адреса и ключи вводятся в панели, не в игре. Для запуска без панели укажите `-CoopMenuDemo -Visible` обеим ролям и вычислите отпечаток с `-CoopMenuDemo`. Требуется локальный извлечённый модуль главного меню точной проверенной версии: он не включён в репозиторий. Обычная установка игры не меняется. Режим рассчитан на обычную закрытую локальную сеть; Radmin VPN здесь ещё не проверялся.

After launching both prepared copies using the panel, select **LAN Co-op (test)** in each game's main menu. This enters the prepared session: roles, private addresses and keys are configured in the panel, not the game. For script-only launch, use `-CoopMenuDemo -Visible` for both roles and compute their fingerprints with `-CoopMenuDemo`. This requires the locally extracted menu module from the exact reviewed game version; it is not included in the repository. The normal game installation is unchanged. The mode targets a regular private LAN; Radmin VPN has not been tested.

## Два окна на одном ПК / Two windows on one PC

`start_bbcoop_lan_menu_local_qa.ps1 -SourceRun '<isolated QA source run>'` подготавливает два окна на одном компьютере. Адреса и временный ключ для этого теста вручную не нужны. Нажмите **LAN Co-op (test)** в обоих окнах. `-ValidateOnly` только проверяет подготовку, а `-Automated` прогоняет сценарий и закрывает только свои тестовые окна.

`start_bbcoop_lan_menu_local_qa.ps1 -SourceRun '<isolated QA source run>'` opens two local test windows. No manual addresses or temporary keys are needed for this test. Select **LAN Co-op (test)** in each window. `-ValidateOnly` checks prerequisites only; `-Automated` runs the scenario and closes only its QA windows.

## Кнопка Co-op при обычном запуске / Co-op button at standard launch

`build_bbcoop_normal_menu_qa.ps1 -GameArchive '<local GOG data_001.dat>'` создаёт на этом ПК архив `zzz_bbcoop_menu_local.zip`. Он содержит локально изменённое меню игры, поэтому архив не входит в репозиторий. Чтобы проверить кнопку, поместите архив в папку `data` **отдельной тестовой копии** и запустите её обычным EXE. Чтобы убрать кнопку, выньте только этот ZIP. Штатное предупреждение игры о модах ожидаемо. Кнопка показывает подготовку, а соединение пока создаётся отдельной панелью. Этот UI-мод не запускает сетевую сессию и не заменяет тестовый мост.

`build_bbcoop_normal_menu_qa.ps1 -GameArchive '<local GOG data_001.dat>'` creates a local `zzz_bbcoop_menu_local.zip`. The archive contains locally modified game UI and is not included in this repository. To try the button, place the ZIP in the `data` folder of a **separate test copy** and start its normal executable. Remove only that ZIP to revert the button. The game's standard mod warning is expected. The button displays setup steps; the separate panel still prepares the connection. The UI mod neither starts a network session nor replaces the test bridge.

### Открытие панели из меню / Open the panel from the game menu

По умолчанию системных изменений нет. Чтобы кнопки **Host** и **Join** открывали панель с выбранной ролью, сначала запустите `register_bbcoop_menu_route_qa.ps1 -Action ValidateOnly`, затем по своему выбору `-Action Install`. Это отдельная привязка текущего пользователя Windows. Чтобы её убрать, используйте `-Action Remove`; чужая привязка не перезаписывается. Подключение начинается только после отдельного действия в панели. Перед сетевым запуском закройте обычное окно игры.

No system settings change by default. To let **Host** and **Join** open the selected role in the panel, run `register_bbcoop_menu_route_qa.ps1 -Action ValidateOnly`, then opt in with `-Action Install`. This is a separate current-user Windows registration. Revert it with `-Action Remove`; another handler is not overwritten. The network connection starts only after a separate action in the panel. Close the ordinary game window before launching the network session.

## Простое лобби / Simple lobby

На подготовленных копиях одной сборки откройте **Co-op**. Один игрок выбирает **Host**, второй **Join** и видимую игру. Адреса, порты и временные ключи для этого способа вводить не нужно. Если в вашем профиле зарегистрирована привязка меню, можно собрать локальный архив с `-AutoReturn`: после выбора роли главное меню закроется, чтобы кооперативная копия могла запуститься отдельно. Старый ручной запуск оставлен для диагностики.

Устройства должны находиться в одной частной LAN или в одной доверенной сети Radmin VPN. Вариант Radmin выбирает только установленный адаптер Famatech и отклоняет обычные публичные маршруты. Не открывайте порты в Интернет. Второму игроку нужна та же подготовленная версия мода и игры; сам репозиторий не включает файлы игры.

On matching prepared copies, open **Co-op**. One player selects **Host**; the other selects **Join** and chooses a discovered game. No IP, port, or temporary key entry is required. With the optional Windows menu handler installed, locally build the UI archive with `-AutoReturn` to close the title screen when switching to the lobby. The manual launcher remains for diagnostics.

Use the same private LAN or trusted Radmin VPN network. Radmin traffic is allowed only through the verified Famatech adapter and ordinary public routes are refused. No public port forwarding is required. The other player still needs the same prepared game and mod build; this repository does not ship game files.
