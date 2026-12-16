# Сборка и тесты / Build and tests

## Русский

Для нативных исходников нужны Windows, CMake 3.26+ и MSVC с поддержкой x86. Сборка не требует файлов Battle Brothers. Код игрового моста предназначен только для точной версии GOG 1.5.0.15 (x86).

Команды ниже собирают и проверяют сетевое ядро. Тесты не запускают игру. Игровые QA-сценарии требуют отдельную лицензированную копию и локально подготовленные тестовые оверлеи и сохранения, которых нет в репозитории. Сборка исходников не создаёт устанавливаемый мод.

## English

The native source requires Windows, CMake 3.26+, and MSVC with x86 support. No Battle Brothers files are required to compile. The game bridge targets the exact GOG 1.5.0.15 x86 build.

The commands below build and test the network core without running the game. In-game QA requires a separate licensed installation and locally prepared overlays and saves that are not in this repository. Compiling the source does not produce an installable mod.

```powershell
cmake -S . -B build -G "Visual Studio 17 2022" -A Win32
cmake --build build --config Release --target bb-coop-protocol-test bb-coop-transport-test bb-coop-host-test bb-coop-network-test bb-coop-recovery-test --parallel
ctest --test-dir build -C Release -j 5 --output-on-failure
```

Для раздельной сборки используйте одинаковые исходники и версию MSVC, режим **Release** и x86. На тесте две независимые папки выпуска дали один SHA-256 для `bb-coop-bridge.dll`. Это не означает, что разные версии MSVC или разные оверлеи совместимы.

When building separately, use matching source, MSVC version, **Release**, and x86. In the verified setup, two independent build folders yielded the same SHA-256 for `bb-coop-bridge.dll`. This does not imply compatibility across toolchain versions or different gameplay overlays.

Если нужен отдельный воспроизводимый набор файлов мода, запустите `prepare_bbcoop_native_playtest_qa.ps1`. Он собирает Release x86, запускает тесты и печатает путь к новой папке с манифестом SHA-256. Это только нативные файлы мода; сценарии и исходный мир всё ещё подготавливаются локально.

For a separate reproducible set of mod binaries, run `prepare_bbcoop_native_playtest_qa.ps1`. It builds Release x86, runs the tests, and prints a fresh directory with a SHA-256 manifest. This stages only the native mod binaries; game scripts and the source world are still prepared locally.

Если подготавливаете вторую тестовую установку, `src/tools/prepare_overlay_recipe_qa.py` умеет создать локальный рецепт (`create --vanilla '<папка извлечённых скриптов>'`), проверить его на такой же версии (`verify`) и восстановить отдельно проверенные оверлеи (`apply`). Для `verify` и `apply` указываются `--vanilla` и `--recipe`; рецепт должен лежать в смежной папке сборки. Инструмент не изменяет активную установку. Рецепт и игровые исходники не публикуются.

To prepare a second QA installation, `src/tools/prepare_overlay_recipe_qa.py` can generate a local recipe (`create --vanilla '<extracted script folder>'`), check it against the same source version (`verify`) and reconstruct the reviewed overlays separately (`apply`). Supply `--vanilla` and `--recipe` to verify or apply; the recipe stays in the adjacent build folder. The tool does not alter an active installation. The recipe and game sources are not published.
