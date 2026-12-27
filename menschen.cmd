@echo off
rem Batch mode on Windows: menschen help
rem GODOT may name the program file of Godot 4.8.
setlocal
if "%GODOT%"=="" set GODOT=godot
set MENSCHEN_FROM=%CD%
"%GODOT%" --path "%~dp0app" --windowed --resolution 64x64 --position -4000,-4000 --audio-driver Dummy --disable-vsync -s cli/run.gd -- %*
exit /b %ERRORLEVEL%
