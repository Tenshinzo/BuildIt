@echo off
setlocal enabledelayedexpansion
rem Bringt .blend-Dateien ins Spiel. Ohne Angabe alle, sonst nur die genannten:  Einbauen.bat Powerdrill
cd /d "%~dp0.."
set "BL="
for /d %%D in ("%ProgramFiles%\Blender Foundation\Blender *") do set "BL=%%D\blender.exe"
if not exist "%BL%" (
  echo Blender wurde unter "%ProgramFiles%\Blender Foundation" nicht gefunden.
  goto bad
)
set "GD=_godot\Godot_v4.8-stable_win64_console.exe"
if not exist "%GD%" set "GD=_godot\Godot_v4.8-stable_win64.exe"
for %%P in ("..\TrueSpeed" "..\..\..\..\TrueSpeed") do if not exist "!GD!" set "GD=%%~P\_godot\Godot_v4.8-stable_win64_console.exe"
if not exist "%GD%" (
  echo Godot wurde nicht gefunden. Bitte einmal Spielen.bat starten.
  goto bad
)
set FAILED=0
set COUNT=0
if "%~1"=="" (
  for %%F in (blender\Werkzeuge\*.blend) do call :one "%%F" tools
  for %%F in (blender\Figur\*.blend) do call :one "%%F" figure
  for %%F in (blender\Baustelle\*.blend) do call :one "%%F" yard
) else (
  for %%N in (%*) do (
    set HIT=0
    if exist "blender\Werkzeuge\%%~nN.blend" set HIT=1& call :one "blender\Werkzeuge\%%~nN.blend" tools
    if exist "blender\Figur\%%~nN.blend" set HIT=1& call :one "blender\Figur\%%~nN.blend" figure
    if exist "blender\Baustelle\%%~nN.blend" set HIT=1& call :one "blender\Baustelle\%%~nN.blend" yard
    if !HIT!==0 echo %%~nN.blend gibt es nicht.& set FAILED=1
  )
)
if %FAILED%==1 goto bad
"%GD%" --headless --path . --import >nul 2>&1
"%GD%" --headless --path . -s tests/models.gd
if errorlevel 1 goto bad
echo Eingebaut: %COUNT%. Das Spiel zeigt die neuen Modelle beim naechsten Start.
if "%~1"=="" pause
exit /b 0

:one
set "LOG=%TEMP%\buildit_export_%RANDOM%.txt"
"%BL%" -b "%~1" --python-exit-code 1 --python tools\blender\export.py -- "models\%2\%~n1.glb" >"%LOG%" 2>&1
if errorlevel 1 set FAILED=1
findstr /b "FEHLER HINWEIS FERTIG Traceback Error" "%LOG%"
del "%LOG%"
set /a COUNT+=1
exit /b 0

:bad
echo Nicht alles hat geklappt, siehe oben.
if "%~1"=="" pause
exit /b 1
