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
REM Stand in the kit folder before delayed expansion, which would eat a ! in the path. The end of
REM this file opens .\RUN.bat from here. IN_KIT stays empty where cmd cannot stand (a network share).
set "IN_KIT="
cd /d "%~dp0" && set "IN_KIT=1"
set "SCRIPT_DIR=%~dp0"
set "SCRIPT_DIR=%SCRIPT_DIR:~0,-1%"
REM 인자 없이 열면 대시보드 창을 띄웁니다. 못 띄우면 이 창에서 그대로 이어 갑니다.
REM 지연 확장을 켜기 전이라 폴더 이름의 ! 가 남아 있습니다.
if "%~1"=="" if exist "%~dp0tools\dashboard\open.bat" ( call "%%~dp0tools\dashboard\open.bat" install && exit /b 0 )
if "%~1"=="" if not exist "%~dp0tools\dashboard\open.bat" echo   [안내] 대시보드 파일이 없어 검은 창 방식으로 엽니다.
setlocal EnableDelayedExpansion
REM winget 이 설치돼 있어도 그 폴더가 PATH 에 없는 PC 가 있습니다.
if defined LOCALAPPDATA where winget >nul 2>&1 || if exist "!LOCALAPPDATA!\Microsoft\WindowsApps\winget.exe" set "PATH=!PATH!;!LOCALAPPDATA!\Microsoft\WindowsApps"
title GitHub CLI - 설치 도구

REM === 실행 방식 ===
REM   --gui                    : 창이 부릅니다. 질문 없이 설치·업데이트하고 ##STEP 줄로 결과를 알립니다.
REM   --classic 또는 인자 없음 : 묻지 않고 설치한 뒤 RUN.bat 을 엽니다. 이미 설치돼 있으면
REM                              5초 안에 U 를 누를 때만 업데이트합니다.
set "CLASSIC_UPDATE="
set "NEED_READ="
if /i "%~1"=="--gui" goto :GUI_INSTALL

echo.
echo ============================================
echo   GitHub CLI - 원클릭 설치 도구
echo ============================================
echo   설치 위치: !SCRIPT_DIR!
echo ============================================
echo.
echo   GitHub CLI 는 GitHub 를 명령어로 다루는 공식 도구입니다.
echo   이 창은 설치만 담당합니다. 설치 후 RUN.bat 으로 사용하세요.
echo.

REM === [1/5] 이미 설치되어 있는지 확인 ===
echo [1/5] GitHub CLI 가 이미 설치되어 있는지 확인합니다...
where gh >nul 2>&1
if errorlevel 1 goto :NOT_INSTALLED
for /f "tokens=*" %%i in ('gh --version 2^>nul') do echo       이미 설치됨: %%i
echo.
REM U 일 때만 업데이트합니다. 5초가 지나거나 키를 읽지 못하면 그대로 두고 RUN.bat 을 엽니다.
choice /c UN /n /t 5 /d N /m "  업데이트하려면 5초 안에 U 키를 누르세요. 안 누르면 바로 시작합니다 [영문 입력 상태, 한/영 키]: "
if not "!errorlevel!"=="1" goto :OPEN_RUN
REM 업데이트는 --gui 와 같은 방법을 씁니다. scoop 으로 설치한 gh 는 scoop 으로 올려 두 벌이 되지 않습니다.
set "CLASSIC_UPDATE=1"
call :GUI_INSTALL
if not errorlevel 1 goto :OPEN_RUN
echo.
pause
endlocal
exit /b 3

:NOT_INSTALLED
REM === 인터넷 연결 확인 - 소프트 경고 ===
echo.
echo [확인] 인터넷 연결을 점검합니다...
ping -n 1 github.com >nul 2>&1
if errorlevel 1 (
    echo       [주의] 인터넷 연결이 확인되지 않습니다.
    echo       GitHub CLI 설치에는 인터넷이 필요합니다.
    echo       그대로 진행합니다. 연결돼 있어도 일부 환경에서는 이 경고가 나올 수 있습니다.
)

REM === [2/5] 패키지 관리자 확인 ===
echo.
echo [2/5] 프로그램 설치 도구를 확인합니다... [winget 또는 scoop]
set "HAS_WINGET=0"
set "HAS_SCOOP=0"

where winget >nul 2>&1
if not errorlevel 1 (
    set "HAS_WINGET=1"
    for /f "tokens=*" %%i in ('winget --version 2^>nul') do echo       winget: %%i [확인됨]
)

where scoop >nul 2>&1
if not errorlevel 1 (
    set "HAS_SCOOP=1"
    echo       scoop: 사용 가능 [확인됨]
)

REM --- 설치 도구가 없으면 안내 후 종료 ---
if "!HAS_WINGET!"=="1" goto :PM_FOUND
if "!HAS_SCOOP!"=="1" goto :PM_FOUND

echo.
echo       [안내] winget 과 scoop 을 찾지 못했습니다.
echo       GitHub CLI 공식 설치 파일 .msi 를 직접 받아 설치합니다.
echo       Windows 허락 창이 뜨면 [예] 를 누르세요.
echo.
call :DOWNLOAD_MSI
if errorlevel 1 goto :DL_FAIL

echo       서명을 확인하고 설치 파일을 실행합니다... 잠시 기다려 주세요.
set "MSIARGS=/passive"
call :RUN_MSI
if errorlevel 1 goto :SIG_FAIL
if not "!MSIRC!"=="0" if not "!MSIRC!"=="3010" echo       [주의] 설치가 오류 코드 !MSIRC! 로 끝났습니다.
if not "!MSIRC!"=="0" if not "!MSIRC!"=="3010" set "NEED_READ=1"
echo.
echo       설치 파일 실행을 마쳤습니다.
goto :AFTER_INSTALL

:SIG_FAIL
echo.
echo       [중단] 받은 설치 파일의 서명을 확인하지 못해 실행하지 않았습니다.
echo       직접 받은 파일은 속성의 [디지털 서명] 에 GitHub, Inc. 가 있는지 확인하세요.
goto :MANUAL_GUIDE

:DL_FAIL
echo.
echo       [주의] 자동 설치에 실패했습니다.

:MANUAL_GUIDE
echo.
echo       아래 페이지에서 설치 파일을 직접 받아 더블클릭하세요:
echo       https://github.com/cli/cli/releases/latest
echo       파일 이름에 windows_amd64.msi 가 들어간 파일을 받으세요.
start "" "https://github.com/cli/cli/releases/latest"
echo.
pause
endlocal
exit /b 2

:PM_FOUND
REM === 설치 방법 결정 - 둘 다 있으면 winget ===
set "INSTALL_METHOD=scoop"
if "!HAS_WINGET!"=="1" set "INSTALL_METHOD=winget"

REM === [3/5] 설치 ===
echo.
echo [3/5] !INSTALL_METHOD! 로 GitHub CLI 를 설치합니다...
echo       Windows 허락 창이 뜨면 [예] 를 누르세요.
echo.

set "INSTALL_OK=0"

if "!INSTALL_METHOD!"=="winget" (
    call winget install --id GitHub.cli --source winget --accept-source-agreements --accept-package-agreements
    if "!errorlevel!"=="0" set "INSTALL_OK=1"
)

if "!INSTALL_METHOD!"=="scoop" (
    call scoop install gh
    if "!errorlevel!"=="0" set "INSTALL_OK=1"
)

if "!INSTALL_OK!"=="0" (
    echo.
    echo       [오류] 설치에 실패했습니다.
    echo       관리자 권한으로 실행하거나 다른 방법을 사용해 보세요.
    echo.
    pause
    endlocal
    exit /b 3
)

:AFTER_INSTALL
REM === [4/5] PATH 새로고침 ===
echo.
echo [4/5] PATH 를 새로고침합니다...

set "GH_FOUND=0"
where gh >nul 2>&1
if not errorlevel 1 set "GH_FOUND=1"

if "!GH_FOUND!"=="0" if exist "%LOCALAPPDATA%\Microsoft\WindowsApps\gh.exe" set "GH_FOUND=1"

if "!GH_FOUND!"=="0" if exist "%ProgramFiles%\GitHub CLI\gh.exe" (
    set "PATH=%ProgramFiles%\GitHub CLI;%PATH%"
    set "GH_FOUND=1"
)

if "!GH_FOUND!"=="0" if exist "%ProgramFiles(x86)%\GitHub CLI\gh.exe" (
    set "PATH=%ProgramFiles(x86)%\GitHub CLI;%PATH%"
    set "GH_FOUND=1"
)

if "!GH_FOUND!"=="0" if exist "%USERPROFILE%\scoop\apps\gh\current\bin\gh.exe" (
    set "PATH=%USERPROFILE%\scoop\apps\gh\current\bin;%PATH%"
    set "GH_FOUND=1"
)

REM === [5/5] 확인 ===
echo.
echo [5/5] 설치를 확인합니다...
if "!GH_FOUND!"=="1" (
    for /f "tokens=*" %%i in ('gh --version 2^>nul') do echo       %%i
    echo       설치가 확인되었습니다 [확인됨]
) else (
    echo       [주의] 현재 창에서는 gh 를 찾지 못했습니다.
    echo       터미널이나 PC 를 다시 시작하면 PATH 가 적용됩니다.
)

REM gh 를 어디에서도 찾지 못했으면 완료라고 하지 않습니다.
if "!GH_FOUND!"=="0" (
    echo.
    echo ============================================
    echo   설치를 확인하지 못했습니다
    echo ============================================
    echo   PC 를 다시 시작한 뒤 RUN.bat 을 실행해 보세요.
    echo   그래도 안 되면 INSTALL.bat 을 다시 실행하세요.
    echo ============================================
    echo.
    pause
    endlocal
    exit /b 3
)

echo.
echo ============================================
echo   설치 완료
echo ============================================
echo   다음 단계:
echo     1. RUN.bat 을 실행해 GitHub CLI 를 시작하세요
echo     2. 메뉴 [1] 로그인 관리 에서 로그인하세요
echo.
echo   gh 명령을 인식하지 못하면 터미널을 다시 시작하세요.
echo ============================================
echo.
REM 읽어야 할 안내가 있을 때만 창을 멈춥니다. 그 밖에는 바로 RUN.bat 을 엽니다.
if "!GH_FOUND!"=="1" if not defined NEED_READ goto :OPEN_RUN
pause
endlocal
exit /b 0

:OPEN_RUN
echo.
if not defined IN_KIT goto :OPEN_BY_HAND
echo       GitHub CLI 를 시작합니다...
REM 폴더 이름에 & 나 ! 가 있어도 열리도록 경로를 넘기지 않고, 지금 폴더의 RUN.bat 을 cmd /c 로 엽니다.
start "" "%ComSpec%" /d /c .\RUN.bat
endlocal
exit /b 0

:OPEN_BY_HAND
echo       [안내] 이 폴더에서는 자동으로 열 수 없습니다. RUN.bat 을 직접 더블클릭하세요.
pause
endlocal
exit /b 0

REM ============================================
REM   --gui: 입력을 기다리지 않고, 브라우저도 RUN.bat 도 열지 않습니다.
REM   종료 코드: 0=성공, 3=설치 명령 실패 또는 gh 없음
REM   검은 창의 업데이트 [U] 도 여기를 call 로 씁니다. 그때는 ##STEP 줄을 내지 않습니다.
REM   ##STEP:install:ok 또는 ##STEP:install:fail 은 실행마다 정확히 한 줄 나옵니다.
REM ============================================
:GUI_INSTALL
echo.
echo GitHub CLI 설치·업데이트를 시작합니다.
echo Windows 허락 창이 뜨면 [예] 를 누르세요.
echo.

set "HAD_GH="
set "FROM_SCOOP="
call :FIND_GH
if errorlevel 1 goto :GUI_CHECK_TOOLS
set "HAD_GH=1"
echo 현재 설치된 버전:
call gh --version
if not "!GH_EXE:\scoop\=!"=="!GH_EXE!" set "FROM_SCOOP=1"
if defined SCOOP if /i "!GH_EXE!"=="!SCOOP!\shims\gh.exe" set "FROM_SCOOP=1"

:GUI_CHECK_TOOLS
set "HAS_WINGET="
set "HAS_SCOOP="
where $PATH:winget >nul 2>&1
if not errorlevel 1 set "HAS_WINGET=1"
where $PATH:scoop >nul 2>&1
if not errorlevel 1 set "HAS_SCOOP=1"

REM scoop 이 설치한 gh 는 scoop 으로 올립니다. 그 밖에는 winget, 없으면 scoop 으로 새로 설치합니다.
REM scoop 이 설치하지 않은 gh 는 scoop 으로 올릴 수 없어 공식 설치 파일을 씁니다.
set "ACTION=install"
if defined HAD_GH set "ACTION=upgrade"
if defined FROM_SCOOP if defined HAS_SCOOP goto :GUI_SCOOP
if defined HAS_WINGET goto :GUI_WINGET
if not defined HAD_GH if defined HAS_SCOOP goto :GUI_SCOOP
goto :GUI_MSI

:GUI_SCOOP
if "!ACTION!"=="upgrade" set "ACTION=update"
echo scoop 으로 진행합니다...
REM scoop update 는 건너뛰거나 실패하고도 0 으로 끝날 때가 있어 출력도 함께 봅니다.
set "SCOOP_OUT=!TEMP!\ghkit-scoop-!RANDOM!.txt"
call scoop !ACTION! gh <nul >"!SCOOP_OUT!" 2>&1
set "RC=!errorlevel!"
REM 출력 파일을 만들지 못하면 scoop 은 실행되지 않았는데 종료 코드는 그대로일 수 있습니다.
if not exist "!SCOOP_OUT!" set "RC=1"
type "!SCOOP_OUT!"
findstr /r /c:"^ERROR " /c:"skip updating" "!SCOOP_OUT!" >nul
if not errorlevel 1 if "!RC!"=="0" set "RC=1"
del /q "!SCOOP_OUT!" >nul 2>&1
goto :GUI_VERIFY

:GUI_WINGET
echo winget 으로 진행합니다...
call winget !ACTION! --id GitHub.cli --source winget --accept-source-agreements --accept-package-agreements <nul
set "RC=!errorlevel!"
REM -1978335189 [0x8A15002B UPDATE_NOT_APPLICABLE]: 더 새 버전이 없다는 뜻이며 실패가 아닙니다.
if "!RC!"=="-1978335189" set "RC=0"
goto :GUI_VERIFY

:GUI_MSI
echo 공식 설치 파일로 진행합니다...
call :DOWNLOAD_MSI
if errorlevel 1 goto :GUI_DOWNLOAD_FAIL
set "MSIARGS=/passive /norestart"
call :RUN_MSI
if errorlevel 1 goto :GUI_SIGNATURE_FAIL
set "RC=!MSIRC!"
REM 3010: 설치는 끝났고 PC 를 다시 시작해야 한다는 뜻입니다.
if "!RC!"=="3010" set "RC=0"

REM 설치 도구의 말만 믿지 않고 gh 를 실제로 실행해 확인합니다.
:GUI_VERIFY
if not "!RC!"=="0" goto :GUI_COMMAND_FAIL
call :FIND_GH
if errorlevel 1 goto :GUI_NO_GH
call gh --version
if not "!errorlevel!"=="0" goto :GUI_NO_GH
echo.
echo 설치·업데이트를 마쳤습니다.
if not defined CLASSIC_UPDATE echo ##STEP:install:ok
exit /b 0

:GUI_COMMAND_FAIL
echo.
echo [오류] 설치·업데이트에 실패했습니다. 종료 코드: !RC!
echo Windows 허락 창에서 [예] 를 눌렀는지, 인터넷이 연결돼 있는지 확인하고 다시 시도하세요.
goto :GUI_FAIL

:GUI_SIGNATURE_FAIL
echo.
echo [오류] 받은 설치 파일의 서명을 확인하지 못해 실행하지 않았습니다.
echo 직접 받기: https://github.com/cli/cli/releases/latest
echo 받은 파일은 속성의 [디지털 서명] 에 GitHub, Inc. 가 있는지 확인하세요.
goto :GUI_FAIL

:GUI_DOWNLOAD_FAIL
echo.
echo [오류] 설치 파일을 받지 못했습니다. 인터넷 연결을 확인하고 다시 시도하세요.
echo 직접 받기: https://github.com/cli/cli/releases/latest
goto :GUI_FAIL

:GUI_NO_GH
echo.
echo [오류] 설치 명령은 끝났지만 gh 를 실행할 수 없습니다. PC 를 다시 시작한 뒤 다시 확인하세요.

:GUI_FAIL
if not defined CLASSIC_UPDATE echo ##STEP:install:fail
exit /b 3

REM ============================================
REM   아래는 위에서 call 로 부르는 부분입니다.
REM ============================================

REM 공식 설치 파일 .msi 를 TEMP 바로 아래의 새 파일로 내려받습니다. 결과 errorlevel:
REM   0 = 받았습니다. 이어서 RUN_MSI 를 부르세요.   1 = 받지 못했습니다.
:DOWNLOAD_MSI
set "ARCHTAG=amd64"
if /i "%PROCESSOR_ARCHITECTURE%"=="ARM64" set "ARCHTAG=arm64"
echo       최신 설치 파일을 내려받습니다... [!ARCHTAG!]
REM 폴더를 따로 만들지 않습니다. 폴더는 연결 지점 junction 으로 바꿔치기해, 확인한 뒤에 다른 파일을 읽게 할 수 있습니다.
set "MSIPATH=!TEMP!\ghkit-msi-!RANDOM!!RANDOM!!RANDOM!-!ARCHTAG!.msi"
REM MSIRAN 은 RUN_MSI 가 만드는 표시 파일입니다. 그 이름을 누가 이미 쓰고 있으면 그만둡니다.
set "MSIRAN=!MSIPATH!.ran"
if exist "!MSIRAN!" exit /b 1
REM 빈 파일을 먼저 새로 만듭니다. 같은 이름이 있으면 실패하므로 남의 파일을 덮어쓰거나 지우지 않습니다.
powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "try { [IO.File]::Open($env:MSIPATH,'CreateNew','Write').Dispose(); exit 0 } catch { Write-Host $_.Exception.Message; exit 1 }"
if not "!errorlevel!"=="0" exit /b 1
REM 경로는 명령 글자에 끼워 넣지 않고 환경 변수 MSIPATH 로 넘깁니다. 이름에 ' 가 있어도 됩니다.
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; $ProgressPreference='SilentlyContinue'; [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; try { $r=Invoke-RestMethod -Uri 'https://api.github.com/repos/cli/cli/releases/latest' -Headers @{'User-Agent'='gh-oneclick-kit'} -TimeoutSec 60; $a=$r.assets | Where-Object { $_.name -like '*windows_!ARCHTAG!.msi' } | Select-Object -First 1; if(-not $a){ throw 'msi asset not found' }; Invoke-WebRequest -Uri $a.browser_download_url -OutFile $env:MSIPATH -UseBasicParsing -TimeoutSec 300; exit 0 } catch { Write-Host $_.Exception.Message; exit 1 }"
if not "!errorlevel!"=="0" goto :MSI_NOT_DOWNLOADED
if not exist "!MSIPATH!" goto :MSI_NOT_DOWNLOADED
exit /b 0
:MSI_NOT_DOWNLOADED
call :REMOVE_MSI
exit /b 1

REM 서명 확인과 설치를 PowerShell 하나에서 합니다. 확인하기 전부터 msiexec 가 끝날 때까지 파일을
REM 읽기만 허락하고 열어 두므로, 그 사이에 다른 프로그램이 파일을 바꾸거나 지울 수 없습니다.
REM 서명이 유효하고 서명자 이름 전체가 GitHub, Inc. 의 것일 때만 실행합니다. 그 밖에는 모두 거절합니다.
REM GitHub 의 인증서는 며칠마다 바뀌므로 지문이 아니라 이름으로 확인합니다.
REM 모듈은 Windows 것을 직접 불러옵니다. PowerShell 7 이 남긴 PSModulePath 에서는 불러오기가 실패합니다.
REM msiexec 는 창 프로그램이라 Out-Null 로 넘겨야 PowerShell 이 끝날 때까지 기다립니다.
REM MSIARGS 는 msiexec 옵션입니다. 결과: MSIRC 에 msiexec 의 종료 코드를 담습니다. errorlevel:
REM   0 = msiexec 를 실행했습니다.   1 = 실행하지 않았습니다. 서명을 확인하지 못했거나 PowerShell 이 도중에 멈췄습니다.
REM 종료 코드만으로는 둘을 가릴 수 없어, msiexec 를 부르기 바로 전에 MSIRAN 파일을 만듭니다.
REM 열어 둔 파일이 연결 reparse point 이면 다른 곳을 가리키도록 바꿀 수 있으므로 거절합니다.
:RUN_MSI
powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "$ErrorActionPreference='Stop'; $code=1; $lock=$null; try { Import-Module ($PSHOME+'\Modules\Microsoft.PowerShell.Security'); $lock=[IO.File]::Open($env:MSIPATH,'Open','Read','Read'); if([IO.File]::GetAttributes($env:MSIPATH) -band [IO.FileAttributes]::ReparsePoint){ throw 'the file is a link' }; $q=[char]34; $want='CN={0}GitHub, Inc.{0}, O={0}GitHub, Inc.{0}, L=San Francisco, S=California, C=US' -f $q; $s=Get-AuthenticodeSignature -LiteralPath $env:MSIPATH; if($s.Status -eq 'Valid' -and $s.SignerCertificate.Subject -ceq $want){ $more=$env:MSIARGS.Split(' '); [IO.File]::Open($env:MSIRAN,'CreateNew','Write').Dispose(); & msiexec.exe /i $env:MSIPATH $more | Out-Null; $code=$LASTEXITCODE } } catch { Write-Host $_.Exception.Message } finally { if($lock){ $lock.Dispose() } }; exit $code" <nul
set "MSIRC=!errorlevel!"
set "MSINOTRUN=1"
if exist "!MSIRAN!" set "MSINOTRUN=0"
call :REMOVE_MSI
exit /b !MSINOTRUN!

REM 키트가 만든 파일 둘만 지웁니다. del 은 그 자리에 폴더나 연결 지점이 있으면 그 안의 파일을 지웁니다.
REM [IO.File]::Delete 는 파일만 지우고 폴더 안으로 들어가지 않습니다.
:REMOVE_MSI
powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "foreach($f in $env:MSIPATH,$env:MSIRAN){ try { [IO.File]::Delete($f) } catch { } }; exit 0" <nul
exit /b 0

REM gh 를 PATH 와 기본 설치 위치에서 찾습니다. 찾으면 GH_EXE 에 경로를 담고 errorlevel 0.
REM 방금 설치한 gh 는 이 창의 PATH 에 아직 없습니다. $PATH: 는 키트 폴더를 보지 않게 합니다.
:FIND_GH
call :WHERE_GH
if defined GH_EXE exit /b 0
set "GH_DIR="
if exist "!ProgramFiles!\GitHub CLI\gh.exe" set "GH_DIR=!ProgramFiles!\GitHub CLI"
if not defined GH_DIR if exist "!ProgramFiles(x86)!\GitHub CLI\gh.exe" set "GH_DIR=!ProgramFiles(x86)!\GitHub CLI"
if not defined GH_DIR if exist "!LOCALAPPDATA!\Microsoft\WindowsApps\gh.exe" set "GH_DIR=!LOCALAPPDATA!\Microsoft\WindowsApps"
if not defined GH_DIR if exist "!USERPROFILE!\scoop\apps\gh\current\bin\gh.exe" set "GH_DIR=!USERPROFILE!\scoop\apps\gh\current\bin"
if not defined GH_DIR exit /b 1
set "PATH=!GH_DIR!;!PATH!"
call :WHERE_GH
if not defined GH_EXE exit /b 1
exit /b 0

:WHERE_GH
set "GH_EXE="
for /f "delims=" %%i in ('where $PATH:gh 2^>nul') do if not defined GH_EXE set "GH_EXE=%%i"
exit /b 0
