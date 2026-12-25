@echo off
set "NoDefaultCurrentDirectoryInExePath=1"
REM Opens the dashboard window. The three bats call it: open.bat home|install|uninstall
REM errorlevel 0 = the window is up. 1 = it is not: one line says why, and the caller goes on in its
REM own console.
setlocal DisableDelayedExpansion
chcp 65001 >nul
REM The same restart as in the three bats: cmd has to start on code page 65001 before the first
REM Korean line. "call exit" passes the exit code on.
if defined GHKIT_UTF8 goto :UTF8_READY
set "GHKIT_UTF8=1"
set "GHKIT_SELF=%~f0"
"%ComSpec%" /d /c @"%%GHKIT_SELF%%" %* ^& call exit %%^^errorlevel%%
exit /b %errorlevel%
:UTF8_READY
set "GHKIT_UTF8="

REM Empty first: a folder of this name from the environment must never reach the "rd" below.
set "DASH_DIR="
set "DASH_PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%~dp0dash_server.ps1" goto :NO_FILES
if not exist "%~dp0dashboard.html" goto :NO_FILES
if not exist "%~dp0kit_lib.ps1" goto :NO_FILES
if not exist "%DASH_PS%" goto :NO_POWERSHELL

for %%i in ("%~dp0..\..") do set "KIT_ROOT=%%~fi"
set "DASH_SCREEN=%~1"
set "DASH_DIR=%TEMP%\ghkit-dash-%RANDOM%%RANDOM%%RANDOM%"
md "%DASH_DIR%" >nul 2>&1 || goto :NO_TEMP
echo.
echo   대시보드 창을 여는 중입니다. 잠시만 기다려 주세요...
REM The server gets its own hidden console and stands in System32, so it holds no kit folder.
start "" /min /d "%SystemRoot%\System32" "%DASH_PS%" -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0dash_server.ps1" <nul >nul 2>&1 || goto :NO_POWERSHELL

REM The server answers with a file: ready, or fail with a reason. About 30 seconds at most.
set "DASH_WAITED=0"
:WAIT
if exist "%DASH_DIR%\ready" exit /b 0
if exist "%DASH_DIR%\fail" goto :FAILED
if not exist "%DASH_DIR%\" goto :NOT_OPENED
set /a DASH_WAITED+=1
if %DASH_WAITED% GTR 30 goto :TIMEOUT
"%SystemRoot%\System32\ping.exe" -n 2 127.0.0.1 >nul <nul
goto :WAIT

:FAILED
set "DASH_WHY="
set /p "DASH_WHY=" <"%DASH_DIR%\fail"
rd /s /q "%DASH_DIR%" >nul 2>&1
if "%DASH_WHY%"=="no-browser" goto :NO_BROWSER
if "%DASH_WHY%"=="no-port" goto :NO_PORT
goto :NOT_OPENED

:TIMEOUT
REM A server that starts later sees this file and ends without opening anything.
>"%DASH_DIR%\abort" echo x
echo   [안내] 30초 안에 창이 준비되지 않아 검은 창 방식으로 엽니다.
exit /b 1

:NO_FILES
echo   [안내] 대시보드 파일이 없어 검은 창 방식으로 엽니다.
exit /b 1

:NO_POWERSHELL
if defined DASH_DIR rd /s /q "%DASH_DIR%" >nul 2>&1
echo   [안내] PowerShell 을 실행할 수 없어 검은 창 방식으로 엽니다.
exit /b 1

:NO_TEMP
echo   [안내] 임시 폴더를 만들지 못해 검은 창 방식으로 엽니다.
exit /b 1

:NO_BROWSER
echo   [안내] Edge 나 Chrome 을 찾지 못해 검은 창 방식으로 엽니다.
exit /b 1

:NO_PORT
echo   [안내] 창에 쓸 통신 포트를 열지 못해 검은 창 방식으로 엽니다.
exit /b 1

:NOT_OPENED
echo   [안내] 대시보드 창을 열지 못해 검은 창 방식으로 엽니다.
exit /b 1
