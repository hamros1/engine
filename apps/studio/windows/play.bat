@echo off
rem Starts the game. What it says goes to game-log.txt in this folder.
cd /d "%~dp0"
ver > game-log.txt
for %%f in (studio.exe libssl-3-x64.dll libcrypto-3-x64.dll libfreetype-6.dll) do if not exist %%f (
  echo %%f is missing in this folder. Unpack the whole zip again, into a new folder.
  echo %%f is missing in this folder. Unpack the whole zip again, into a new folder.>> game-log.txt
  pause
  exit /b 1
)
studio.exe online >> game-log.txt 2>&1
if not %errorlevel%==0 (
  echo The game ended with an error. Please send back the file game-log.txt from this folder.
  pause
)
