@echo off
rem Starts the game. What it says goes to game-log.txt in this folder.
cd /d "%~dp0"
ver > game-log.txt
studio.exe online >> game-log.txt 2>&1
if not %errorlevel%==0 (
  echo The game ended with an error. Please send back the file game-log.txt from this folder.
  pause
)
