@echo off
set "NoDefaultCurrentDirectoryInExePath=1"
REM Never run a program that merely lies in the current folder: downloaded files end up near the
REM kit. It comes first because chcp below is itself looked up by name.
setlocal
chcp 65001 >nul
REM Keep this block above the first Korean line. cmd fixes its double-byte table when it starts,
REM and chcp does not renew it: on a Korean console (949) it would lose the end of UTF-8 lines and
REM run pieces of them. So run this file again in a cmd that starts on code page 65001.
REM "call exit" passes the exit code on; cmd /c alone loses one that was set inside ( ).
if defined GHKIT_UTF8 goto :UTF8_READY
set "GHKIT_UTF8=1"
set "GHKIT_SELF=%~f0"
"%ComSpec%" /d /c @"%%GHKIT_SELF%%" %* ^& call exit %%^^errorlevel%%
exit /b %errorlevel%
:UTF8_READY
set "GHKIT_UTF8="

REM 키트 경로는 지연 확장을 켜기 전에 담습니다. 켠 뒤에 담으면 폴더 이름의 ! 가 사라집니다.
setlocal DisableDelayedExpansion
set "SCRIPT_DIR=%~dp0"
set "SCRIPT_DIR=%SCRIPT_DIR:~0,-1%"
REM 인자 없이 열면 대시보드 창을 띄웁니다. 못 띄우면 이 창에서 그대로 이어 갑니다.
REM 지연 확장을 켜기 전이라 폴더 이름의 ! 가 남아 있습니다.
if "%~1"=="" if exist "%~dp0tools\dashboard\open.bat" ( call "%%~dp0tools\dashboard\open.bat" uninstall && exit /b 0 )
if "%~1"=="" if not exist "%~dp0tools\dashboard\open.bat" echo   [안내] 대시보드 파일이 없어 검은 창 방식으로 엽니다.
setlocal EnableDelayedExpansion
REM winget 이 설치돼 있어도 그 폴더가 PATH 에 없는 PC 가 있습니다.
if defined LOCALAPPDATA where winget >nul 2>&1 || if exist "!LOCALAPPDATA!\Microsoft\WindowsApps\winget.exe" set "PATH=!PATH!;!LOCALAPPDATA!\Microsoft\WindowsApps"
title GitHub CLI - 제거 도구
cd /d "!SCRIPT_DIR!"

REM === 실행 방식 ===
REM   --gui <확인문구> <backup|nobackup> : 질문 없이 실행하고 ##STEP 줄로 결과를 알립니다.
REM   --classic 또는 인자 없음             : Y 키 한 번으로 확인합니다. 설정은 항상 백업합니다.
REM   종료 코드: 0=완료, 2=확인 없음, 3=gh 미설치, 4=백업 실패, 5=gh 남음
set "GUI="
set "CONFIRM="
set "DO_BACKUP=1"
if /i not "%~1"=="--gui" goto :ARGS_DONE
set "GUI=1"
set "CONFIRM=%~2"
if /i "%~3"=="nobackup" set "DO_BACKUP=0"
:ARGS_DONE

echo.
echo ============================================
echo   GitHub CLI - 안전 제거 도구
echo ============================================
echo.

REM === 설치 여부 확인 ===
call :FIND_GH
if errorlevel 1 (
    echo   [안내] GitHub CLI 가 설치되어 있지 않습니다.
    echo   제거할 항목이 없습니다.
    echo.
    if defined GUI exit /b 3
    pause
    exit /b 0
)

echo   현재 설치된 버전:
for /f "tokens=*" %%i in ('gh --version 2^>nul') do echo   %%i
echo.

if defined GUI goto :CHECK_CONFIRM

echo   --- 현재 로그인 상태 ---
call gh auth status 2>&1
echo.

REM === 최종 확인 ===
echo ============================================
echo   [경고] 아래 작업이 진행됩니다:
echo     1. 모든 GitHub 계정에서 로그아웃
echo     2. GitHub CLI 제거
echo     3. gh 설정과 캐시 데이터 삭제
echo   설정은 지우기 전에 키트 폴더의 gh-config-backup 에 백업합니다.
echo   백업에 실패하면 아무것도 지우지 않습니다.
echo   백업하는 것은 설정 파일뿐입니다. 확장 기능은 백업하지 않고 지웁니다.
echo ============================================
echo.
REM Y 키로만 진행합니다. N 이거나 키를 읽지 못하면 취소합니다.
choice /c YN /n /m "  제거하려면 Y, 취소하려면 N 키를 누르세요 [영문 입력 상태, 한/영 키]: "
if "!errorlevel!"=="1" goto :CONFIRMED
goto :CANCELLED

:CHECK_CONFIRM
if /i "!CONFIRM!"=="YES" goto :CONFIRMED
:CANCELLED
echo.
echo   제거를 취소했습니다.
echo.
if defined GUI exit /b 2
pause
exit /b 0

:CONFIRMED
REM === 지울 수 있는 도구가 없으면 로그아웃도 하지 않고 멈춥니다 ===
where winget >nul 2>&1
if not errorlevel 1 goto :CAN_REMOVE
REM scoop 은 자기가 설치한 gh 만 지웁니다. 설치 파일[.msi]로 깐 gh 는 못 지웁니다.
if exist "!ProgramFiles!\GitHub CLI\gh.exe" goto :NO_REMOVER
if exist "!ProgramFiles(x86)!\GitHub CLI\gh.exe" goto :NO_REMOVER
where scoop >nul 2>&1
if errorlevel 1 goto :NO_REMOVER
:CAN_REMOVE

REM === 백업 - 실패하면 아무것도 지우지 않고 멈춥니다 ===
if "!DO_BACKUP!"=="0" goto :BACKUP_SKIP
echo.
echo [0/3] 설정을 백업합니다...
set "STAMP="
for /f %%t in ('powershell -NoProfile -Command "Get-Date -Format yyyyMMdd-HHmmss" ^<nul 2^>nul') do set "STAMP=%%t"
if not defined STAMP set "STAMP=backup-!RANDOM!"
set "BACKUP_DIR=!SCRIPT_DIR!\gh-config-backup\!STAMP!"
set "BACKUP_N=0"
set "BACKUP_FAIL="
call :FOR_CONFIGS BACKUP_ONE
if defined BACKUP_FAIL goto :BACKUP_FAILED
if "!BACKUP_N!"=="0" goto :BACKUP_SKIP
echo       [안내] 로그인 정보는 백업하지 않습니다. 다시 설치하면 로그인을 다시 하세요.
call :STEP backup ok
goto :BACKUP_DONE
:BACKUP_SKIP
call :STEP backup skip
:BACKUP_DONE

REM === 저장된 모든 계정에서 로그아웃 - 실패해도 알리고 계속합니다 ===
echo.
echo [1/3] GitHub 에서 로그아웃합니다...
set "LOGOUT_N=0"
set "LOGOUT_FAIL="
set "OLD_GH="
for /f "tokens=1,2" %%a in ('gh auth status --json hosts --jq ".hosts[][]|[.host,.login]|@tsv" ^<nul 2^>nul ^|^| echo __OLDGH__') do (
    set "ACC_HOST=%%a"
    set "ACC_USER=%%b"
    call :LOGOUT_ONE
)
if defined OLD_GH call :LOGOUT_OLD
if defined LOGOUT_FAIL (
    echo       [주의] 로그아웃하지 못한 계정이 있습니다. 제거는 계속합니다.
    call :STEP logout fail
) else if "!LOGOUT_N!"=="0" (
    echo       로그인된 계정이 없습니다.
    call :STEP logout skip
) else (
    echo       로그아웃 완료.
    call :STEP logout ok
)

REM === 제거 - winget, 그래도 남으면 scoop ===
echo.
echo [2/3] GitHub CLI 를 제거합니다...
where winget >nul 2>&1
if errorlevel 1 goto :TRY_SCOOP
if defined GUI (
    call winget uninstall --id GitHub.cli --source winget --accept-source-agreements <nul
) else (
    call winget uninstall --id GitHub.cli --source winget --accept-source-agreements
)
call :FIND_GH
if errorlevel 1 goto :REMOVED

:TRY_SCOOP
where scoop >nul 2>&1
if errorlevel 1 goto :CHECK_REMOVED
if defined GUI (
    call scoop uninstall gh <nul
) else (
    call scoop uninstall gh
)

:CHECK_REMOVED
call :FIND_GH
if errorlevel 1 goto :REMOVED
call :STEP remove fail
call :STEP delete skip
echo.
echo ============================================
echo   [오류] GitHub CLI 를 제거하지 못했습니다.
echo ============================================
echo   gh 가 남아 있어 설정 파일은 지우지 않았습니다.
echo   로그아웃 단계는 이미 진행했습니다.
echo   이 파일을 다시 실행해 다시 시도하세요. Windows 허락 창이 뜨면 [예] 를 누르세요.
echo   계속 안 되면: 설정 - 앱 - 설치된 앱 - GitHub CLI 에서 제거하세요.
echo ============================================
echo.
if not defined GUI pause
exit /b 5

:REMOVED
echo       GitHub CLI 가 제거되었습니다 [확인됨]
call :STEP remove ok

REM === 설정과 캐시 삭제 - 아래 5개 폴더만 지웁니다 ===
echo.
echo [3/3] 설정과 캐시를 정리합니다...
set "DELETE_N=0"
set "DELETE_FAIL="
REM 환경 변수가 비어 있으면 건너뜁니다. 비어 있는 채로 붙이면 드라이브 최상위 경로가 됩니다.
if defined APPDATA ( set "TARGET=!APPDATA!\GitHub CLI" & call :DELETE_ONE )
if defined USERPROFILE ( set "TARGET=!USERPROFILE!\.config\gh" & call :DELETE_ONE )
if defined LOCALAPPDATA ( set "TARGET=!LOCALAPPDATA!\GitHub CLI" & call :DELETE_ONE )
if defined USERPROFILE ( set "TARGET=!USERPROFILE!\.local\share\gh" & call :DELETE_ONE )
if defined USERPROFILE ( set "TARGET=!USERPROFILE!\.local\state\gh" & call :DELETE_ONE )
if defined DELETE_FAIL (
    call :STEP delete fail
) else if "!DELETE_N!"=="0" (
    echo       지울 설정 폴더가 없습니다.
    call :STEP delete skip
) else (
    call :STEP delete ok
)
REM 직접 지정한 설정 폴더는 다른 파일이 있을 수 있어 지우지 않고 위치만 알립니다.
if defined GH_CONFIG_DIR ( set "SRC=!GH_CONFIG_DIR!" & call :NOTE_LEFT )
if defined XDG_CONFIG_HOME ( set "SRC=!XDG_CONFIG_HOME!\gh" & call :NOTE_LEFT )

echo.
echo ============================================
if "!LOGOUT_FAIL!!DELETE_FAIL!"=="" (
    echo   제거 완료
) else (
    echo   제거 완료 - 아래 항목을 확인하세요
)
echo ============================================
echo   GitHub CLI 를 제거했습니다.
if defined LOGOUT_FAIL echo   [주의] 로그아웃 실패: https://github.com/settings/applications 에서 GitHub CLI 승인을 해제하세요.
if defined DELETE_FAIL echo   [주의] 지우지 못한 폴더가 있습니다. 위 목록을 보고 직접 지우세요.
echo   PATH 반영을 위해 터미널을 다시 시작하세요.
echo ============================================
echo.
if not defined GUI pause
exit /b 0

:BACKUP_FAILED
call :STEP backup fail
echo.
echo   [오류] 설정을 백업하지 못해 제거를 멈췄습니다. 아무것도 지우지 않았습니다.
echo   백업 위치에 쓸 수 있는지 확인하세요: !SCRIPT_DIR!\gh-config-backup
echo.
if not defined GUI pause
exit /b 4

:NO_REMOVER
call :STEP remove fail
call :STEP delete skip
echo.
echo ============================================
echo   [안내] 이 도구로는 GitHub CLI 를 제거할 수 없습니다.
echo ============================================
echo   winget 이 없고, scoop 으로는 설치 파일로 깐 것을 지울 수 없습니다.
echo   아무것도 로그아웃하거나 지우지 않았습니다.
echo   Windows 설정 - 앱 - 설치된 앱 - GitHub CLI 에서 제거하세요.
echo ============================================
echo.
if not defined GUI pause
exit /b 5
REM ============================================
REM   아래는 위에서 call 로 부르는 부분입니다.
REM ============================================

REM gh 를 PATH 와 기본 설치 위치에서 찾습니다. 찾으면 errorlevel 0.
:FIND_GH
where gh >nul 2>&1
if not errorlevel 1 exit /b 0
set "GH_DIR="
if exist "!ProgramFiles!\GitHub CLI\gh.exe" set "GH_DIR=!ProgramFiles!\GitHub CLI"
if not defined GH_DIR if exist "!ProgramFiles(x86)!\GitHub CLI\gh.exe" set "GH_DIR=!ProgramFiles(x86)!\GitHub CLI"
if not defined GH_DIR if exist "!USERPROFILE!\scoop\apps\gh\current\bin\gh.exe" set "GH_DIR=!USERPROFILE!\scoop\apps\gh\current\bin"
if not defined GH_DIR exit /b 1
set "PATH=!GH_DIR!;!PATH!"
exit /b 0

REM gh 가 설정을 둘 수 있는 곳마다 SRC 에 담아, 인자로 받은 이름의 부분을 부릅니다.
:FOR_CONFIGS
if defined GH_CONFIG_DIR ( set "SRC=!GH_CONFIG_DIR!" & call :%1 )
if defined XDG_CONFIG_HOME ( set "SRC=!XDG_CONFIG_HOME!\gh" & call :%1 )
if defined APPDATA ( set "SRC=!APPDATA!\GitHub CLI" & call :%1 )
if defined USERPROFILE ( set "SRC=!USERPROFILE!\.config\gh" & call :%1 )
exit /b 0

:BACKUP_ONE
if not exist "!SRC!\" exit /b 0
REM 끝이 \ 이면 따옴표가 깨지므로 . 을 붙입니다.
if "!SRC:~-1!"=="\" set "SRC=!SRC!."
set /a BACKUP_N+=1
set "DEST=!BACKUP_DIR!\!BACKUP_N!"
mkdir "!DEST!" 2>nul
if not exist "!DEST!\" goto :BACKUP_ONE_FAIL
REM hosts.yml 에는 로그인 토큰이 그대로 들어 있을 수 있고 제거한 뒤에도 유효해서, 백업에서 뺍니다.
robocopy "!SRC!" "!DEST!" /E /R:1 /W:1 /XJD /XF hosts.yml /XD "!SCRIPT_DIR!\gh-config-backup" /NFL /NDL /NJH /NJS /NP <nul >nul
REM 8 이상은 복사 실패, 음수는 비정상 종료입니다. if errorlevel 8 은 음수를 성공으로 봅니다.
set "RC=!errorlevel!"
if !RC! lss 0 goto :BACKUP_ONE_FAIL
if !RC! geq 8 goto :BACKUP_ONE_FAIL
echo       백업: !SRC!
echo         위치: !DEST!
exit /b 0
:BACKUP_ONE_FAIL
set "BACKUP_FAIL=1"
echo       [오류] 백업 실패: !SRC!
exit /b 0

:LOGOUT_ONE
if "!ACC_HOST!"=="__OLDGH__" (
    set "OLD_GH=1"
    exit /b 0
)
set /a LOGOUT_N+=1
call gh auth logout -h "!ACC_HOST!" -u "!ACC_USER!" <nul
if not "!errorlevel!"=="0" (
    set "LOGOUT_FAIL=1"
    echo       [주의] 실패: !ACC_HOST! !ACC_USER!
) else (
    echo       로그아웃: !ACC_HOST! !ACC_USER!
)
exit /b 0

REM --json 을 모르는 옛 gh: 한 번만 로그아웃합니다. 저장된 계정이 처음부터 없으면 건너뜁니다.
REM 로그아웃이 성공하고 남은 계정이 하나도 없어야 성공입니다.
REM status 는 만료 계정만 남아도 실패하므로, 실패했다는 것만으로는 성공으로 보지 않습니다.
:LOGOUT_OLD
call :NO_ACCOUNTS
if not errorlevel 1 exit /b 0
set /a LOGOUT_N+=1
if defined GUI (
    call gh auth logout <nul
) else (
    call gh auth logout
)
if not "!errorlevel!"=="0" set "LOGOUT_FAIL=1"
call :NO_ACCOUNTS
if errorlevel 1 set "LOGOUT_FAIL=1"
exit /b 0

REM gh 에 저장된 계정이 하나도 없으면 errorlevel 0.
:NO_ACCOUNTS
gh auth status <nul 2>&1 | findstr /i /c:"not logged into any" >nul && exit /b 0
exit /b 1

:DELETE_ONE
if not exist "!TARGET!" exit /b 0
set /a DELETE_N+=1
rmdir /s /q "!TARGET!" 2>nul
if exist "!TARGET!" (
    set "DELETE_FAIL=1"
    echo       [주의] 삭제 실패: !TARGET!
) else (
    echo       삭제: !TARGET!
)
exit /b 0

:NOTE_LEFT
if exist "!SRC!\" echo       [안내] 직접 지정한 설정 폴더는 남겨 둡니다: !SRC!
exit /b 0

REM 창이 읽는 결과 표시줄. --gui 일 때만 출력합니다.
:STEP
if defined GUI echo ##STEP:%~1:%~2
exit /b 0
