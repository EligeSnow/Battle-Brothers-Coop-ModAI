# Сборка и тесты / Build and tests

## Русский

Для нативных исходников нужны Windows, CMake 3.26+ и MSVC с поддержкой x86. Сборка не требует файлов Battle Brothers. Код игрового моста предназначен только для точной версии GOG 1.5.0.15 (x86).

Команды ниже собирают и проверяют сетевое ядро. Тесты не запускают игру. Игровые QA-сценарии требуют отдельную лицензированную копию и локально подготовленные тестовые оверлеи и сохранения, которых нет в репозитории. Сборка исходников не создаёт устанавливаемый мод.

## English

The native source requires Windows, CMake 3.26+, and MSVC with x86 support. No Battle Brothers files are required to compile. The game bridge targets the exact GOG 1.5.0.15 x86 build.

The commands below build and test the network core without running the game. In-game QA requires a separate licensed installation and locally prepared overlays and saves that are not in this repository. Compiling the source does not produce an installable mod.

```powershell
cmake -S . -B build -G "Visual Studio 17 2022" -A Win32
cmake --build build --config Release --target bb-coop-protocol-test bb-coop-transport-test bb-coop-host-test bb-coop-network-test
.\build\Release\bb-coop-protocol-test.exe
.\build\Release\bb-coop-transport-test.exe
.\build\Release\bb-coop-host-test.exe
.\build\Release\bb-coop-network-test.exe
```
