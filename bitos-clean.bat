@echo off
rem BitOS Clean — Windows launcher (requires Git Bash: https://git-scm.com)
setlocal
where bash >nul 2>nul
if errorlevel 1 (
  echo BitOS Clean requires Git Bash. Install it from https://git-scm.com then re-run.
  pause
  exit /b 1
)
for %%I in ("%~dp0.") do set "BC_DIR=%%~fI"
bash "%BC_DIR%\bitos-clean.sh" %*
echo.
pause
