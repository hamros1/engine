@echo off
rem Starts the game. What it says goes to game-log.txt in this folder.
cd /d "%~dp0"
ver > game-log.txt
set missing=
if not exist studio.exe set missing=studio.exe
if not exist libssl-3-x64.dll set missing=libssl-3-x64.dll
if not exist libcrypto-3-x64.dll set missing=libcrypto-3-x64.dll
if not exist libfreetype-6.dll set missing=libfreetype-6.dll
if not "%missing%"=="" (
  echo %missing% is missing in this folder. Unpack the whole zip again, into a new folder.
  echo %missing% is missing in this folder. Unpack the whole zip again, into a new folder.>> game-log.txt
  pause
  exit /b 1
)
studio.exe online >> game-log.txt 2>&1
if not %errorlevel%==0 (
  echo The game ended with an error. Please send back the file game-log.txt from this folder.
  pause
)
