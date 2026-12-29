@echo off
rem Launcher of the Orkeon team '01-teams-bot', written by orkeon-bench scaffold from mounts.json:
rem edit mounts.json, then run "orkeon-bench scaffold 01-teams-bot" again rather than editing this file.
rem Orkeon Studio launches the team from its card, without this file, and leaves it as it is.
rem Extra arguments are passed through:
rem   run.cmd --validate
rem With TEAM_ENV set to NAME, the team runs on the mount set mounts.NAME\01-teams-bot\ of the
rem workshop (one folder per mount point) instead of its own folders.
rem The team's own Orkeon settings, settings\01-teams-bot\appsettings.json of the workshop, are
rem passed with --settings when the file exists and the command names no other.
setlocal EnableExtensions DisableDelayedExpansion
for /f "tokens=2 delims=:." %%p in ('chcp') do set "LAUNCHER_CP=%%p"
chcp 65001 >nul
cd /d "%~dp0" || goto failed
for %%I in ("%~dp0..\..") do set "SETTINGS=%%~fI\settings"
for %%I in ("%~dp0.") do set "SETTINGS=%SETTINGS%\%%~nxI\appsettings.json"
set "SETTINGS_ARG="
if exist "%SETTINGS%" set SETTINGS_ARG=--settings "%SETTINGS%"
for %%A in (%*) do (if /i "%%~A"=="--settings" set "SETTINGS_ARG=") & (if /i "%%~A"=="-s" set "SETTINGS_ARG=")
if not defined TEAM_ENV goto default
if "%TEAM_ENV%"=="default" goto default
for /f "eol=a delims=abcdefghijklmnopqrstuvwxyz" %%C in ("%TEAM_ENV:~0,1%") do goto bad_env
for /f "eol=- delims=abcdefghijklmnopqrstuvwxyz0123456789-" %%C in ("%TEAM_ENV%") do goto bad_env
for %%I in ("%~dp0..\..") do set "MOUNT_SET=%%~fI\mounts.%TEAM_ENV%"
for %%I in ("%~dp0.") do set "MOUNT_SET=%MOUNT_SET%\%%~nxI"
if not exist "%MOUNT_SET%\" goto no_set
if not exist "%MOUNT_SET%\sales\" (set "MISSING=%MOUNT_SET%\sales" & set "POINT=/sales" & goto missing)
if not exist "%MOUNT_SET%\hr\" (set "MISSING=%MOUNT_SET%\hr" & set "POINT=/hr" & goto missing)
if not exist "%MOUNT_SET%\inbox\" mkdir "%MOUNT_SET%\inbox" || goto failed
if not exist "%MOUNT_SET%\deliverables\" mkdir "%MOUNT_SET%\deliverables" || goto failed
if not exist "%MOUNT_SET%\journal\" mkdir "%MOUNT_SET%\journal" || goto failed
(
  chcp %LAUNCHER_CP% >nul 2>&1
  orkeon run "%~dp0crew\crew.ork.ts" %SETTINGS_ARG% %* --mount ^"\"%MOUNT_SET%\sales\":/sales:ro^" ^"\"%MOUNT_SET%\hr\":/hr:ro^" ^"\"%MOUNT_SET%\inbox\":/inbox:rw^" ^"\"%MOUNT_SET%\deliverables\":/deliverables:rw^" ^"\"%MOUNT_SET%\journal\":/journal:rw^" --allow-external-mounts
  exit /b
)
:default
if not exist "%~dp0sales\" (set "MISSING=%~dp0sales" & set "POINT=/sales" & goto missing)
if not exist "%~dp0hr\" (set "MISSING=%~dp0hr" & set "POINT=/hr" & goto missing)
if not exist "%~dp0inbox\" mkdir "%~dp0inbox" || goto failed
if not exist "%~dp0deliverables\" mkdir "%~dp0deliverables" || goto failed
if not exist "%~dp0journal\" mkdir "%~dp0journal" || goto failed
(
  chcp %LAUNCHER_CP% >nul 2>&1
  orkeon run "%~dp0crew\crew.ork.ts" %SETTINGS_ARG% %* --mount ^"\"%~dp0sales\":/sales:ro^" ^"\"%~dp0hr\":/hr:ro^" ^"\"%~dp0inbox\":/inbox:rw^" ^"\"%~dp0deliverables\":/deliverables:rw^" ^"\"%~dp0journal\":/journal:rw^" --allow-external-mounts
  exit /b
)
:bad_env
echo run.cmd: TEAM_ENV names a mount set in kebab-case (mounts.^<name^>/), not "%TEAM_ENV%" 1>&2
chcp %LAUNCHER_CP% >nul 2>&1
exit /b 2
:no_set
echo run.cmd: no mount set "%TEAM_ENV%" for this team: "%MOUNT_SET%" does not exist 1>&2
chcp %LAUNCHER_CP% >nul 2>&1
exit /b 2
:missing
echo run.cmd: "%MISSING%" does not exist (mount point %POINT%) 1>&2
chcp %LAUNCHER_CP% >nul 2>&1
exit /b 2
:failed
chcp %LAUNCHER_CP% >nul 2>&1
exit /b 1
