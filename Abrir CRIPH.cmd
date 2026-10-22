@echo off
set "CRIPH_EXE=%~dp0build\windows\acceso-windows-v2\aprendiendo_flutter.exe"
if not exist "%CRIPH_EXE%" (
    echo No se encontro la copia actualizada de CRIPH en build\windows\acceso-windows-v2.
    pause
    exit /b 1
)
start "" "%CRIPH_EXE%"
