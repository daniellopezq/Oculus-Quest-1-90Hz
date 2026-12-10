@echo off
rem guardian-setup.bat - start Meta's Guardian (boundary) setup on an accountless
rem Quest 1, where the first-run NUX that normally does it was bypassed.
rem
rem WEAR THE HEADSET FIRST (in Steam Link or Quest home), then run this.
rem Needs adb on PATH, or set ADB to the full path of adb.exe.
rem See docs\06-guardian.md.

setlocal
if "%ADB%"=="" set ADB=adb
if "%INTENT_PKG%"=="" set INTENT_PKG=com.valvesoftware.steamlinkvr

%ADB% get-state >nul 2>&1
if errorlevel 1 (
  echo No headset on adb.
  echo Connect USB, or: %ADB% connect ^<ip^>:5555
  pause
  exit /b 1
)

echo 1/2  allowing Guardian despite the bypassed first-run setup ^(once^)
%ADB% shell su -c "oculuspreferences --setc first_time_nux_allow_guardian true"

echo 2/2  asking vrshell to start room-scale setup
%ADB% shell su -c "am broadcast -a com.oculus.vrshell.intent.action.GUARDIAN -p com.oculus.vrshell --es intent_data systemux://guardian/roomscale-setup --es uri '' --es intent_pkg %INTENT_PKG% --ei guardian_action_type 0 --es intent_cmd ''"

echo.
echo Requested. In the headset: confirm the floor, draw the boundary, confirm.
echo Steam Link drops to the background during setup and comes back by itself.
echo.
echo For a stationary boundary instead, replace roomscale-setup with stationary-setup.
echo Undo: oculuspreferences --setc first_time_nux_allow_guardian false
echo       pm clear com.oculus.guardian
pause
