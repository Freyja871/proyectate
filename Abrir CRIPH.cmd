@echo off
set "CRIPH_EXE=%~dp0dist\CRIPH-Escritorio\CRIPH.exe"
if not exist "%CRIPH_EXE%" (
 echo No se encontro dist\CRIPH-Escritorio\CRIPH.exe.
 pause
 exit /b 1
)
start "" "%CRIPH_EXE%"
