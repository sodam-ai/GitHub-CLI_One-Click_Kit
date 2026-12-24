# GitHub CLI 키트 대시보드 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** bat 3개를 더블클릭하면 대시보드 창이 뜨고, 조사에서 확인한 결함(제거 백업, 로그인 표시, 저장소 지정)을 고친다.

**Architecture:** `tools/dashboard/` 의 PowerShell 서버(127.0.0.1)와 HTML 화면 한 벌을 bat 3개가 `open.bat` 으로 띄운다. 삭제·설치처럼 위험한 동작은 **bat 안에 한 번만** 두고, 창은 그 bat 을 질문 없는 방식(`--gui`)으로 실행해 결과 표시줄(`##STEP`)을 읽는다. 창을 못 띄우면 기존 검은 창 흐름이 그대로 이어진다.

**Tech Stack:** Windows batch, Windows PowerShell 5.1(HttpListener), HTML/CSS/JS(외부 자원 없음), Edge/Chrome 앱 창, gh.

**Spec:** `docs/superpowers/specs/2026-12-25-dashboard-design.md` (시안: 같은 폴더 `2026-12-25-dashboard-mockup.html`)

## Global Constraints

- bat: UTF-8(BOM 없음), `chcp 65001`, CRLF, `EnableDelayedExpansion` 유지.
- 배포되는 `.ps1` 은 ASCII 만. 화면 한글은 `dashboard.html`(UTF-8). 시험 `.ps1` 도 ASCII.
- 새 프로그램·라이브러리 설치 없음. PowerShell 5.1 문법만(`??`, `?:`, `&&` 금지).
- 저장소는 PUBLIC: 계정 이름·PC 경로·토큰을 파일에 넣지 않는다.
- 서버는 `gh auth token`, `--show-token` 을 부르지 않는다. 화면은 서버 데이터를 `innerHTML` 로 넣지 않는다.
- 기존 17개 메뉴는 하나도 없애지 않는다.
- **시험 중 실제 제거·로그아웃·설치 금지.** 시험은 반드시 Task 1 의 sandbox 를 거친다.
- 커밋·push 는 사용자가 허용한 경우에만. 각 Task 끝의 커밋 단계는 허용받지 않았으면 건너뛴다. push 는 하지 않는다.
- 작업 가지: `feature/dashboard`.

## Review Focus

1. 키트 폴더 경로에 한글·공백·괄호·`&` (예: `다운로드 (1)`) — 창과 검은 창이 모두 동작해야 한다. → Task 1 sandbox 가 그런 경로를 써서 모든 시험에 적용.
2. PR·이슈 제목에 `<script>`, 따옴표, 한글·이모지 — 글자 그대로 보여야 한다. → Task 5.
3. gh 없음 / 로그인 안 됨 / 옛 gh — 창은 뜨고 상태를 말해야 한다. → Task 2, 5, 6.
4. 설치·제거 중 다시 누르기, 창 닫기 — 두 번째는 거절, 진행 중 작업은 끝까지. → Task 6.
5. 저장소 칸에 주소 전체나 앞뒤 공백 붙여넣기 — `owner/repo` 로 정리해 받아야 한다. → Task 5.

## 파일 구조

| 파일 | 책임 |
|---|---|
| `INSTALL.bat` / `RUN.bat` / `UNINSTALL.bat` (수정) | 창 띄우기 시도, 기존 흐름, `--gui`·`--menu` |
| `tools/dashboard/open.bat` (신규) | 서버 시작과 성공 여부 판정 |
| `tools/dashboard/dash_server.ps1` (신규) | HTTP·토큰·bat 실행 |
| `tools/dashboard/kit_lib.ps1` (신규) | gh 조회·상태·입력 검사(HTTP 없음) |
| `tools/dashboard/dashboard.html` (신규) | 화면 |
| `tools/dashboard/tests/` (신규) | `testlib.ps1`, `fake.cs`, `run-tests.ps1`, `test_*.ps1` |

---

### Task 1: 시험 sandbox 와 제거(UNINSTALL.bat)

**Files:**
- Create: `tools/dashboard/tests/testlib.ps1`, `fake.cs`, `run-tests.ps1`, `test_uninstall.ps1`
- Modify: `UNINSTALL.bat`

**Interfaces:**
- Produces:
  - `New-Sandbox` → 객체 `{Root; Kit; Bin; Home; AppData; LocalAppData; FakeLog}`. 키트를 `%TEMP%\ghkit-<random>\<한글> (1) & t\` 로 복사(한글은 `[char]` 코드로 생성).
  - `New-Sandbox` 는 `AppData\GitHub CLI\hosts.yml` 도 만든다.
  - `Invoke-Bat $sb <batName> <argString> <envHashtable> <stdinText>` → `{code; out}`, 60초 제한.
  - `Use-Sandbox $sb <envHashtable> { ... }` — 같은 환경 규칙을 현재 프로세스에 잠시 적용.
  - `$KitRoot`(원본 키트 경로), `$KO`(`[char]` 코드로 만든 화면 문자열 모음).
  - `Assert-True $cond $name`, `Assert-Equal $actual $expected $name`
  - `run-tests.ps1 [-Only <이름>]` — `test_*.ps1` 실행, 실패가 있으면 exit 1.
  - `UNINSTALL.bat --gui <confirm> <backup|nobackup>`: 종료 코드 0=완료, 2=확인 없음, 3=gh 미설치, 4=백업 실패, 5=gh 남음. 출력 `##STEP:<backup|logout|remove|delete>:<ok|fail|skip>`.

sandbox 규칙(시험이 실제 PC 를 건드리지 않게 하는 장치):
- `PATH` = `Bin;%SystemRoot%\System32;%SystemRoot%\System32\WindowsPowerShell\v1.0` 뿐.
- `USERPROFILE`, `APPDATA`, `LOCALAPPDATA`, `ProgramFiles`, `ProgramFiles(x86)` 를 sandbox 안으로.
- `GHKIT_NO_PATH_REFRESH=1`, `GHKIT_BROWSER=none`.
- bat 실행 전에 `where gh` 첫 줄이 `Bin` 안인지, `echo %ProgramFiles%` 가 sandbox 인지 확인하고 아니면 **즉시 중단**.
- 복사본의 `chcp 65001 >nul` 을 `chcp 65001 >nul <nul` 로 바꾼다(안 바꾸면 chcp 가 입력을 먹는다. 2026-12-25 확인).
- stdin 은 파일 리다이렉트. `pause` 는 1바이트만 먹으므로 줄바꿈 없는 `x` 하나를 다음 답 앞에 붙인다.

`fake.cs` 는 `Add-Type -OutputType ConsoleApplication` 으로 `Bin\gh.exe`, `Bin\winget.exe`, `Bin\git.exe` 를 만든다(.cmd 는 `call` 없는 호출에서 돌아오지 않아 안 됨). 실행 파일 이름으로 동작을 가른다.
- 모든 호출 인자를 `FAKE_LOG` 에 한 줄씩 기록.
- `FAKE_ACCOUNTS`=`github.com|alice|success;github.com|bob|error` (첫 번째가 현재 계정). `auth status`, `auth status --active`, `--json hosts --jq ...`(탭 구분 `host login state active`), `auth logout -h H -u U` 지원.
- `auth status` 출력에는 실제처럼 `Token: gho_fake` 줄을 넣는다.
- `FAKE_OLD_GH=1`: `--active`·`--json` 을 모름(exit 1). `FAKE_LOGOUT_FAIL=1`, `FAKE_WINGET_FAIL=1`, `FAKE_WINGET_SLEEP=<초>`.
- `git -C <폴더> rev-parse ...`: 그 폴더에 `.git` 이 있으면 exit 0.
- `FAKE_JSON_DIR`: `pr|issue|release|run|repo list` 는 `<이름>.json` 내용을 출력.
- `winget uninstall` = `gh.exe` 를 `gh.exe.removed` 로, `winget install|upgrade` = 되돌림.

- [ ] **Step 1: sandbox 와 실패하는 시험 작성** (`test_uninstall.ps1`)

```powershell
# backup finds the real Windows location and removal is gated
$sb = New-Sandbox
$cfg = Join-Path $sb.AppData 'GitHub CLI'
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{ FAKE_ACCOUNTS='github.com|alice|success;github.com|bob|error' } ''
Assert-Equal $r.code 0 'exit ok'
Assert-True (Get-ChildItem "$($sb.Kit)\gh-config-backup" -Recurse -Filter hosts.yml) 'hosts.yml backed up'
Assert-True (-not (Test-Path $cfg)) 'config deleted'
$log = Get-Content $sb.FakeLog -Raw
Assert-True ($log -match 'auth logout -h github.com -u alice') 'logout alice'
Assert-True ($log -match 'auth logout -h github.com -u bob') 'logout bob'

# removal fails -> settings stay
$sb = New-Sandbox
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{ FAKE_WINGET_FAIL='1' } ''
Assert-Equal $r.code 5 'gh still present'
Assert-True (Test-Path (Join-Path $sb.AppData 'GitHub CLI')) 'config kept'

# backup fails -> nothing removed (a FILE blocks the backup folder)
$sb = New-Sandbox
Set-Content "$($sb.Kit)\gh-config-backup" 'x'
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{} ''
Assert-Equal $r.code 4 'backup failed'
Assert-True (Test-Path "$($sb.Bin)\gh.exe") 'gh not removed'

# wrong confirm -> nothing happens
$sb = New-Sandbox
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui NO backup' @{} ''
Assert-Equal $r.code 2 'not confirmed'

# custom GH_CONFIG_DIR is backed up, never deleted
$sb = New-Sandbox
$custom = Join-Path $sb.Root 'mycfg'; New-Item -ItemType Directory $custom | Out-Null
Set-Content "$custom\keep.txt" 'mine'
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--gui YES backup' @{ GH_CONFIG_DIR=$custom } ''
Assert-True (Test-Path "$custom\keep.txt") 'custom dir untouched'

# classic path still asks and accepts typed answers: backup y, confirm YES
$sb = New-Sandbox
$r = Invoke-Bat $sb 'UNINSTALL.bat' '--classic' @{} "y`r`nYES`r`n"
Assert-True (-not (Test-Path (Join-Path $sb.AppData 'GitHub CLI'))) 'classic removes'
Assert-True (Get-ChildItem "$($sb.Kit)\gh-config-backup" -Recurse -Filter hosts.yml) 'classic backup'
```

- [ ] **Step 2: 실패 확인** — Run: `powershell -NoProfile -ExecutionPolicy Bypass -File tools\dashboard\tests\run-tests.ps1 -Only uninstall` → Expected: FAIL (`hosts.yml backed up` 등).
- [ ] **Step 3: `UNINSTALL.bat` 수정**
  - 백업 대상(있는 것 모두): `%GH_CONFIG_DIR%`, `%XDG_CONFIG_HOME%\gh`, `%APPDATA%\GitHub CLI`, `%USERPROFILE%\.config\gh`. 위치: `gh-config-backup\<yyyyMMdd-HHmmss>\<순번>`. `robocopy /E`, errorlevel 8 이상이면 실패.
  - 로그아웃: `gh auth status --json hosts --jq ".hosts[][]|[.host,.login]|@tsv"` 를 `for /f` 로 돌려 계정마다 `gh auth logout -h H -u U`. `--json` 을 모르는 gh 면 `gh auth logout` 1회 후 `gh auth status` 가 성공하면 fail.
  - 제거: winget → 여전히 있으면 scoop. `:FIND_GH`(`where gh` + 기존 폴백 3곳)로 확인하고, 남아 있으면 삭제 없이 exit 5.
  - 삭제: 기존 5개 고정 경로만. 지운 뒤에도 남으면 `delete:fail`. 5개 밖의 사용자 지정 폴더는 위치만 안내.
  - 로그아웃 실패는 알리고 계속. 완료 문구는 실제 결과에 맞춘다.
  - `--gui` 는 질문·`pause` 없음, 백업 기본은 인자대로. `##STEP` 은 `--gui` 일 때만 출력. `--classic` 은 기존 질문 흐름.
- [ ] **Step 4: 통과 확인** — 같은 명령 → Expected: 모두 PASS.
- [ ] **Step 5: 커밋(허용 시)** — `git add tools/dashboard/tests UNINSTALL.bat` / `fix(uninstall): back up the real gh config and stop when removal fails`

---

### Task 2: 로그인 표시와 메뉴 바로가기 (RUN.bat)

**Files:** Modify: `RUN.bat` · Test: `tools/dashboard/tests/test_run_auth.ps1`

**Interfaces:**
- Consumes: Task 1 의 sandbox.
- Produces: `:CHECK_AUTH`(`AUTH_STATUS`, `AUTH_STALE=0|1`), `RUN.bat --menu <1..17>`, `RUN.bat --classic`.

- [ ] **Step 1: 실패하는 시험**

```powershell
$acc = 'github.com|alice|success;github.com|bob|error'
$sb = New-Sandbox
$r = Invoke-Bat $sb 'RUN.bat' '--classic' @{ FAKE_ACCOUNTS=$acc } "0`r`n"
Assert-True ($r.out.Contains($KO.LoggedIn)) 'stale account does not hide login'
Assert-True ($r.out.Contains($KO.StaleWarn)) 'stale warning'
$r = Invoke-Bat $sb 'RUN.bat' '--classic' @{ FAKE_ACCOUNTS=$acc; FAKE_OLD_GH='1' } "0`r`n"
Assert-True ($r.out.Contains($KO.LoggedOut)) 'old gh falls back to plain status'
$r = Invoke-Bat $sb 'RUN.bat' '--menu 1' @{ FAKE_ACCOUNTS=$acc } "0`r`n0`r`n"
Assert-Equal $r.code 0 'menu jump then back and exit'
Assert-True ($r.out.Contains($KO.AuthMenu)) 'auth menu shown'
```
`$KO` 는 testlib 가 `[char]` 코드로 만드는 문자열: 로그인됨 / 로그인 안 됨 / 로그인이 만료된 계정 / 로그인 관리.

- [ ] **Step 2: 실패 확인** — `run-tests.ps1 -Only run_auth` → FAIL.
- [ ] **Step 3: `RUN.bat` 수정**
  - `:CHECK_AUTH`: `gh auth status --active` 성공이면 로그인됨(이어서 `gh auth status` 실패면 `AUTH_STALE=1`). 실패인데 `gh auth status --help` 에 `--active` 가 없으면 `gh auth status` 로 판정.
  - 39-41, 145-146, 156-157, 181, 1332-1333 줄의 상태 갱신과 1275·1303·1321 줄의 판정을 이 방식으로. `AUTH_STALE=1` 이면 머리말과 문제 해결에 만료 계정 안내.
  - `--menu N`: 45번째 줄 뒤에서 `MC=%~2` 로 `:DISPATCH`(90번째 줄 `if "!MC!"=="1"` 바로 앞)로 이동.
- [ ] **Step 4: 통과 확인** → PASS.
- [ ] **Step 5: 커밋(허용 시)** — `fix(run): show login state from the active account`

---

### Task 3: 저장소 지정 (RUN.bat)

**Files:** Modify: `RUN.bat` · Test: `test_run_repo.ps1`

**Interfaces:**
- Produces: `:ASK_REPO`(성공 시 `GH_REPO`, 빈 값·형식 오류면 errorlevel 1), `:PR_FOLDER`. 환경 변수 `GH_REPO` 가 이미 있으면 그대로 사용(창이 넘기는 방식). `fake.cs` 는 `FAKE_LOG` 줄 앞에 `GH_REPO` 값을, `repo view --json nameWithOwner` 에는 `FAKE_FOLDER_REPO` 를 출력하도록 확장.

- [ ] **Step 1: 실패하는 시험**

```powershell
$sb = New-Sandbox
$r = Invoke-Bat $sb 'RUN.bat' '--menu 3' @{} "me/app`r`n1`r`nx0`r`n0`r`n"
Assert-True ((Get-Content $sb.FakeLog -Raw) -match '\[me/app\] pr list') 'uses typed repo'

$sb = New-Sandbox
$r = Invoke-Bat $sb 'RUN.bat' '--menu 6' @{} "`r`n0`r`n"
Assert-True ((Get-Content $sb.FakeLog -Raw) -notmatch 'release list') 'blank never falls back to kit repo'

$sb = New-Sandbox
$r = Invoke-Bat $sb 'RUN.bat' '--menu 4' @{ GH_REPO='me/app' } "1`r`nx0`r`n0`r`n"
Assert-True ((Get-Content $sb.FakeLog -Raw) -match '\[me/app\] issue list') 'preset repo is not asked again'

# PR create runs in the project folder; a different repo needs confirmation
$sb = New-Sandbox
$proj = Join-Path $sb.Root 'proj x'; New-Item -ItemType Directory "$proj\.git" | Out-Null
$r = Invoke-Bat $sb 'RUN.bat' '--menu 3' @{ GH_REPO='me/app'; FAKE_FOLDER_REPO='me/other' } "2`r`n$proj`r`nn`r`nx0`r`n0`r`n"
Assert-True ((Get-Content $sb.FakeLog -Raw) -notmatch 'pr create') 'mismatch declined'
```
- [ ] **Step 2: 실패 확인** → FAIL.
- [ ] **Step 3: `RUN.bat` 수정**
  - PR·이슈·릴리스·Workflow 메뉴 진입 시 `GH_REPO` 가 없으면 `:ASK_REPO`, 실패면 메인 메뉴. `!REPO_CTX!` 자리에 `대상 저장소: !GH_REPO!`, 각 메뉴에 `[R] 저장소 바꾸기`.
  - 입력 검사: `OWNER/REPO` 또는 `HOST/OWNER/REPO`, 글자는 `[A-Za-z0-9_.-]`. `set GHKIT_IN| findstr /r /x ...` 방식(파이프에서 `!var!` 는 펼쳐지지 않는다).
  - PR 2(만들기)·4(체크아웃): `:PR_FOLDER` — 폴더 입력(따옴표 제거) → git 폴더 확인 → `pushd` → `GH_REPO` 비움 → 폴더 저장소 이름 표시, 고른 것과 다르면 `[y/N]` → 실행 → `popd`, `GH_REPO` 복원. 거절·오류를 포함한 모든 경로는 `pause` 후 PR 메뉴로.
- [ ] **Step 4: 통과 확인** → PASS (Task 2 시험 포함 전체).
- [ ] **Step 5: 커밋(허용 시)** — `fix(run): choose the target repository for PR, issue, release and workflow`

---

### Task 4: 질문 없는 설치 (INSTALL.bat)

**Files:** Modify: `INSTALL.bat` · Test: `test_install.ps1`

**Interfaces:**
- Produces: `INSTALL.bat --gui` → 종료 코드 0=성공, 3=설치 명령 실패 또는 gh 없음, `##STEP:install:<ok|fail>`. `--classic`.

- [ ] **Step 1: 실패하는 시험**

```powershell
$sb = New-Sandbox; Rename-Item "$($sb.Bin)\gh.exe" 'gh.exe.removed'
$r = Invoke-Bat $sb 'INSTALL.bat' '--gui' @{} ''
Assert-Equal $r.code 0 'installs without questions'
Assert-True ($r.out.Contains('##STEP:install:ok')) 'step ok'

$sb = New-Sandbox
$r = Invoke-Bat $sb 'INSTALL.bat' '--gui' @{} ''
Assert-True ((Get-Content $sb.FakeLog -Raw) -match 'upgrade --id GitHub.cli') 'upgrade when present'

$sb = New-Sandbox; Rename-Item "$($sb.Bin)\gh.exe" 'gh.exe.removed'
$r = Invoke-Bat $sb 'INSTALL.bat' '--gui' @{ FAKE_WINGET_FAIL='1' } ''
Assert-Equal $r.code 3 'failure is reported'
```

- [ ] **Step 2: 실패 확인** → FAIL.
- [ ] **Step 3: `INSTALL.bat` 수정** — `--gui`: 업그레이드 예, 관리자 확인·`pause`·`set /p`·`start ""`(브라우저, RUN.bat) 모두 건너뜀, winget 우선·없으면 scoop·둘 다 없으면 기존 MSI 내려받기. 이미 있으면 `winget upgrade`(없으면 `install`).
- [ ] **Step 4: 통과 확인** → PASS.
- [ ] **Step 5: 커밋(허용 시)** — `feat(install): add a no-question mode for the dashboard`

---

### Task 5: 조회·검사 함수 (kit_lib.ps1)

**Files:** Create: `tools/dashboard/kit_lib.ps1` · Test: `test_lib.ps1`

**Interfaces:**
- Produces:
  - `ConvertTo-RepoName([string]$Text)` → `owner/repo` | `host/owner/repo` | `$null`
  - `Invoke-Gh([string]$Arguments)` → `@{code;out;err}` (UTF-8, 60초, stdin 닫음, `GH_PROMPT_DISABLED=1`, PATH 에 없으면 RUN.bat 과 같은 3곳에서 gh 를 찾음)
  - `Get-GhVersion` → 문자열 | `$null`
  - `Get-AuthState` → `@{account; stale=@()}`
  - `Get-RepoList` → `@{repos=@(); error}` (`repo list --limit 100 --json nameWithOwner`)
  - `ConvertTo-RepoItems($Tab,$Json,$Repo)` → `@{id;title;state;when;url}` 배열. `Tab`=`pr|issue|release|run`. `state`=`open|merged|closed|draft|latest|prerelease|success|failure|running`. 릴리스는 url 이 없어 `https://<host>/<owner>/<repo>/releases/tag/<tag>` 로 만든다(host 기본 github.com).
  - `Get-RepoItems($Tab,$Repo)` → `@{items;error}` (`--repo` 로 대상 지정, PR·이슈 `--state all`, 모두 `--limit 30`)
  - `Get-Diagnosis` → `@{id='gh'|'git'|'net'|'auth'; ok; detail}` 배열
  - `Save-HelpLog($Path)`(`Token` 이 든 줄은 빼고 저장) · `Get-UninstallInfo` → `@{installed; dirs=@(); extraDirs=@()}` (Task 1 과 같은 경로 규칙)

- [ ] **Step 1: 실패하는 시험**

```powershell
Assert-Equal (ConvertTo-RepoName '  https://github.com/me/app.git ') 'me/app' 'url and spaces'
Assert-Equal (ConvertTo-RepoName 'ghe.corp.com/me/app') 'ghe.corp.com/me/app' 'host form'
foreach ($bad in 'me', 'me/app & calc', 'me/a"b', '../x/y/z', '') { Assert-True ($null -eq (ConvertTo-RepoName $bad)) "rejects $bad" }
$t = '<script>x</script> "q" ' + [char]0xD55C
$json = ConvertTo-Json -Compress -InputObject @(@{number=7; title=$t; state='MERGED'; url='https://github.com/me/app/pull/7'; updatedAt='2026-01-01T00:00:00Z'})
$items = @(ConvertTo-RepoItems 'pr' $json 'me/app')
Assert-Equal $items[0].title $t 'title kept verbatim'
Assert-Equal $items[0].state 'merged' 'state mapped'
$rel = @(ConvertTo-RepoItems 'release' '[{"tagName":"v1","name":"n","isLatest":true,"isDraft":false,"isPrerelease":false,"publishedAt":"2026-01-01T00:00:00Z"}]' 'me/app')
Assert-Equal $rel[0].url 'https://github.com/me/app/releases/tag/v1' 'release url built'
Assert-Equal @(ConvertTo-RepoItems 'issue' '[]' 'me/app').Count 0 'empty list'
$sb = New-Sandbox
Use-Sandbox $sb @{ FAKE_ACCOUNTS='github.com|alice|success;github.com|bob|error' } {
  $a = Get-AuthState
  Assert-Equal $a.account 'alice' 'active account'
  Assert-Equal ($a.stale -join ',') 'bob' 'stale account'
  Save-HelpLog "$($sb.Root)\help.txt"
  Assert-True ((Get-Content "$($sb.Root)\help.txt" -Raw) -notmatch 'Token|gho_') 'no token in log'
  Rename-Item "$($sb.Bin)\gh.exe" 'gh.exe.removed'
  Assert-True ($null -eq (Get-GhVersion)) 'gh missing is reported, not thrown'
}
```

- [ ] **Step 2: 실패 확인** → FAIL.
- [ ] **Step 3: `kit_lib.ps1` 작성.** gh 인자에 들어가는 외부 값은 `ConvertTo-RepoName` 을 통과한 것뿐.
- [ ] **Step 4: 통과 확인** → PASS.
- [ ] **Step 5: 커밋(허용 시)** — `feat(dashboard): add gh query helpers`

---

### Task 6: 서버, 창 띄우기, 예비 흐름

**Files:**
- Create: `tools/dashboard/dash_server.ps1`, `open.bat`, `dashboard.html`(자리표시 최소판) · Test: `test_server.ps1`, `test_launch.ps1`
- Modify: `INSTALL.bat`, `RUN.bat`, `UNINSTALL.bat` (띄우기 줄)

**Interfaces:**
- Consumes: Task 1~5 전부.
- Produces:
  - `call tools\dashboard\open.bat <home|install|uninstall>` → errorlevel 0=창 뜸, 1=못 띄움(이유 한 줄).
  - 서버 환경 변수: `DASH_DIR`, `KIT_ROOT`, `DASH_SCREEN`. 준비되면 `DASH_DIR\ready` = `<port> <token>`, 실패면 `fail`.
  - 시험용: `GHKIT_BROWSER`(실행 파일 지정, `none`=없음), `GHKIT_SERVER_ONLY=1`(창을 열지 않고, 메뉴·주소 열기는 실행 대신 `DASH_DIR\lastopen.txt` 에 기록).
  - 화면 치환: `__KIT_TOKEN__`, `__KIT_NONCE__`, `__KIT_SCREEN__`.
  - API (토큰은 `?k=` 또는 `X-Kit-Token`):

| 요청 | 응답 |
|---|---|
| `GET /api/ping`, `/api/bye` | `{ok}` |
| `GET /api/status` | `{ghVersion, account, stale[], net, running}` |
| `GET /api/diagnose` · `POST /api/savelog` | `{items[]}` · `{path}` |
| `GET /api/repos` · `GET /api/items?repo=&tab=` | `{repos[], error}` · `{items[], error}` |
| `GET /api/uninstall-info` | `{installed, dirs[], extraDirs[]}` |
| `POST /api/run {act:'install'\|'uninstall', confirm, backup}` | `{ok}` · 409 `busy` · 400 |
| `GET /api/log?from=N` | `{off, text, running, rc}` (UTF-8, 줄 단위) |
| `POST /api/menu {menu, repo}` | menu 는 `1-13,15,17` 만. `RUN.bat --menu N` 새 창, `GH_REPO` 전달 |
| `POST /api/open {url}` | `/api/items` 가 돌려준 https 주소만 |

- [ ] **Step 1: 실패하는 시험** — testlib 에 추가: `Start-TestServer $sb <screen> <envHashtable>` → `{base; token; dir; proc}`, `Stop-TestServer $s`, `Get-Code <url> [headers]` → 상태 코드, `Post $s <path> <body>` → `{code; body}`, `Wait-Log $s <글>` → 30초 안에 로그에 나오면 `$true`.

```powershell
$sb = New-Sandbox
$s = Start-TestServer $sb 'home' @{ FAKE_WINGET_SLEEP='3' }
Assert-Equal (Get-Code "$($s.base)/api/status") 403 'no token'
Assert-Equal (Get-Code "$($s.base)/api/status?k=wrong") 403 'wrong token'
Assert-Equal (Get-Code "$($s.base)/api/status?k=$($s.token)" @{Host='evil.example'}) 403 'wrong host'
Assert-Equal (Post $s '/api/menu' @{menu='99'}).code 400 'menu allow-list'
Assert-Equal (Post $s '/api/menu' @{menu='3'; repo='a/b & calc'}).code 400 'repo injection'
Assert-Equal (Post $s '/api/open' @{url='https://example.com/'}).code 400 'unknown url'
Assert-Equal (Post $s '/api/run' @{act='uninstall'; confirm='no'; backup=$true}).code 400 'server re-checks YES'
# winget sleeps 3s, so the second request arrives while the first still runs
Assert-Equal (Post $s '/api/run' @{act='install'}).code 200 'first run'
Assert-Equal (Post $s '/api/run' @{act='install'}).code 409 'busy'
Post $s '/api/quit' @{} | Out-Null
Assert-True (Wait-Log $s '##STEP:install:ok') 'run finishes even after the window asks to close'
```
`test_launch.ps1`:
```powershell
# no browser -> classic menu in the same console
$r = Invoke-Bat $sb 'RUN.bat' '' @{ GHKIT_BROWSER='none' } "0`r`n"
Assert-True ($r.out.Contains($KO.PanelTitle)) 'falls back to classic menu'
# folder missing -> classic
Remove-Item "$($sb.Kit)\tools" -Recurse -Force
$r = Invoke-Bat $sb 'RUN.bat' '' @{} "0`r`n"
Assert-Equal $r.code 0 'works without dashboard folder'
# server starts -> bat exits at once (GHKIT_SERVER_ONLY=1), ready file written
```

- [ ] **Step 2: 실패 확인** → FAIL.
- [ ] **Step 3: 구현**
  - `dash_server.ps1`: 참고 키트의 `tools/dashboard/dash_server.ps1`(GitHub `sodam-ai/Dev_One-Click_Setting_Kit`, Apache-2.0)의 토큰·Host·CSP·수명 관리 구조를 따른다. 가져온 부분은 `NOTICE` 에 출처 한 줄. 다른 점: 화면은 파일에서 읽음, 로그는 UTF-8, PATH 새로고침은 **현재 PATH 를 앞에** 두고 `GHKIT_NO_PATH_REFRESH=1` 이면 생략, 진행 중에는 종료 요청·창 닫힘이 와도 끝까지 기다림. 설치 완료 판정은 실행 전후 `Get-GhVersion` 비교.
  - `open.bat`: `%TEMP%\ghkit-dash-<난수>` 생성 → `powershell ... -WindowStyle Hidden -File dash_server.ps1` → `ready`/`fail` 를 최대 30초 대기.
  - bat 3개: `cd /d` 다음 줄(RUN.bat 은 gh 확인보다 **앞**)에 `if "%~1"=="" if exist "%~dp0tools\dashboard\open.bat" ( call "%~dp0tools\dashboard\open.bat" <화면> && exit /b 0 )`.
- [ ] **Step 4: 통과 확인** — `run-tests.ps1` 전체 → PASS.
- [ ] **Step 5: 커밋(허용 시)** — `feat(dashboard): open a local window from the kit scripts`

---

### Task 7: 화면

**Files:** Modify: `tools/dashboard/dashboard.html` · Test: `test_ui.ps1`

**Interfaces:**
- Consumes: Task 6 의 API 표와 치환 표시.
- Produces: 화면 `home | repo | install | diagnose | uninstall`. 시작 화면은 `__KIT_SCREEN__`.

- [ ] **Step 1: 실패하는 시험**

```powershell
$h = [IO.File]::ReadAllText("$KitRoot\tools\dashboard\dashboard.html", [Text.Encoding]::UTF8)
Assert-True ($h -notmatch 'innerHTML|insertAdjacentHTML|document\.write') 'no raw html injection'
Assert-True ($h -notmatch '\son[a-z]+="') 'no inline handlers (blocked by CSP)'
Assert-True ($h -notmatch '(src|href)="https?://') 'no external resources'
foreach ($m in '1','2','3','4','5','6','7','8','9','10','11','12','13','15','17') { Assert-True ($h.Contains("data-menu=`"$m`"")) "menu $m reachable" }
foreach ($s in 'home','repo','install','diagnose','uninstall') { Assert-True ($h.Contains("data-screen=`"$s`"")) "screen $s" }
```
(14번은 설치·업데이트 화면, 16번은 문제 해결 화면.)

- [ ] **Step 2: 실패 확인** → FAIL.
- [ ] **Step 3: 시안과 설계 6장대로 작성.** 시안의 CSS·배치를 그대로 쓰고 노란 시안 표시줄은 뺀다. 버튼 `data-menu`, 화면 `data-screen`. "처음 시작하기"는 `ghVersion` 이 없으면 설치 화면, 있으면 메뉴 17. "글자 크게" 켜고 끄기, "도움말" 패널, 5초마다 `/api/ping`, 닫을 때 `/api/bye`. 제거 화면은 `uninstall-info` 의 폴더를 모두 나열, 입력칸·백업 선택 없이 "제거" 버튼 하나(누르면 `confirm="YES"`, `backup=true` 를 보냄. 설계 12장), 결과는 `##STEP` 별 성공/실패 — `rc` 0 일 때만 "제거 완료". Actions 탭 아래에 "다시 실행·취소"(메뉴 7). 토큰 백업 안내 문구는 설계 6.5 그대로.
- [ ] **Step 4: 통과 확인** → PASS. 이어서 `GHKIT_SERVER_ONLY=1` 서버를 띄우고 Edge headless 로 화면 5개를 1200x900, 800x900 으로 캡처해 잘림·빈 값이 없는지 눈으로 확인.
- [ ] **Step 5: 커밋(허용 시)** — `feat(dashboard): add the screens`

---

### Task 8: 문서와 실제 PC 확인

**Files:** Modify: `README.md`, `README.en.md`, `GUIDE.md`, `GUIDE.en.md`, `사용법-먼저읽기.txt`, `NOTICE`, PDF 4개

- [ ] **Step 1:** 창 사용법, `--classic`, "폴더째 받아야 창이 뜬다"를 문서에 추가. GUIDE 의 "16개 메뉴"를 17로.
- [ ] **Step 2:** PDF 4개 재생성. 기존 PDF 는 Chromium 인쇄(Skia/PDF)다. 설치돼 있는 도구로 md→HTML 후 Edge `--headless --print-to-pdf`. 새로 설치해야 한다면 멈추고 사용자에게 묻는다.
  - 확인: md 의 제목·문단이 PDF 본문에 모두 있다.
- [ ] **Step 3:** `run-tests.ps1` 전체 PASS, `git ls-files --eol *.bat` 이 `crlf`, BOM 없음, `git diff origin/main` 에 계정 이름·PC 경로 없음.
- [ ] **Step 4:** 실제 PC 에서 **읽기 전용** 확인: bat 3개 더블클릭 → 해당 화면, 로그인 표시, 저장소 목록·PR·릴리스, 문제 해결, 로그인 관리 검은 창 열기. 제거 버튼은 누르지 않는다. 설치·업데이트 버튼은 사용자에게 물은 뒤에만.
- [ ] **Step 5:** 사용자 확인용 안내(위에서 아래로 따라 하는 형식)를 만들고 커밋(허용 시) — `docs: describe the dashboard window`

### Task 9: 절차 줄이기 (INSTALL.bat, UNINSTALL.bat, RUN.bat) — 실행 순서는 Task 4 다음

**Files:** Modify: `INSTALL.bat`, `UNINSTALL.bat`, `RUN.bat` · Test: `tools/dashboard/tests/test_fewer_steps.ps1` (Create), 기존 시험의 입력 순서 갱신

**Interfaces:**
- Consumes: Task 1 sandbox, Task 4 의 `INSTALL.bat --gui`.
- Produces: 설계 12장의 동작. `--gui` 인자·종료 코드·`##STEP` 는 바꾸지 않는다.

- [ ] **Step 1: 실패하는 시험** — 최소 다음을 확인한다.
  - `UNINSTALL.bat --classic` 에 `Y` 만 넣으면 백업이 생기고 제거된다. `N` 또는 빈 입력이면 아무것도 지워지지 않는다.
  - `INSTALL.bat --classic`(gh 없음, 가짜 winget) 은 입력 없이 설치 호출까지 간다. 이미 설치된 상태에서 입력 없이 두면 upgrade 를 부르지 않는다.
  - `RUN.bat --classic`: 메뉴에서 조회 하나를 실행한 뒤 Enter 만 누르면 가짜 gh 호출 횟수가 늘지 않는다.
  - 저장소 삭제 메뉴: Enter 만 누르면 직전 값으로 삭제하지 않는다. `y` 로는 지워지지 않고 `YES` 로만 지워진다.
  - 릴리스 삭제: `Y` 한 번이면 가짜 gh 에 `release delete` 가 남고 `N` 이면 남지 않는다.
  - `RUN.bat` 에서 메뉴로 돌아오는 흐름에 `pause`·`cls` 가 남아 있지 않다(남긴 `pause` 는 모두 바로 뒤가 종료).
- [ ] **Step 2: 실패 확인** — `run-tests.ps1 -Only fewer_steps` → FAIL.
- [ ] **Step 3: 설계 12장대로 수정.** 한 키 입력은 `choice`, 결과는 `!errorlevel!` 값이 정확히 1일 때만 진행.
- [ ] **Step 4: 전체 시험 통과** → `run-tests.ps1` PASS. 바꾼 입력 때문에 고친 기존 시험은 보고서에 적는다.
- [ ] **Step 5: 커밋** — `feat: keep only the essential prompts`


### Task 10: 검은 창 메뉴 글자 깨짐 (bat 3개) — 실행 순서는 Task 2 다음

**Files:** Modify: `RUN.bat` (필요하면 `INSTALL.bat`, `UNINSTALL.bat`) · Test: `tools/dashboard/tests/test_bat_lines.ps1` (Create)

**증상 (Task 2 에서 발견, 수정 전 파일에서도 재현):** Windows 11 (build 26300) cmd 가 UTF-8 줄 위치를 놓쳐
메인 메뉴 [3]·[12] 가 안 보이고, 줄 끝 조각을 명령으로 실행한다(`'??' is not recognized ...`).
17개 하위 메뉴에서도 같은 오류가 난다. 근거: `.superpowers/sdd/2026-12-25-dashboard/task-2-report.md`.

**Interfaces:**
- Produces: 메뉴 문구·번호·동작은 그대로. 어떤 메뉴를 열어도 cmd 오류가 없고 모든 항목 줄이 화면에 나온다.
  이후 Task 가 bat 에 줄을 더해도 깨지면 시험이 잡는다.

- [ ] **Step 1: 실패하는 시험** — 저장소의 bat 을 그대로 sandbox 에서 실행해 (a) 메인 메뉴와 `--menu 1..17` 의 stderr 가 비어 있고 (b) 각 화면의 `echo` 항목 줄이 원본 글 그대로 출력에 있는지 확인한다. bat 3개 모두의 화면에 적용한다.
- [ ] **Step 2: 실패 확인.**
- [ ] **Step 3: 원인을 확인한 뒤 고친다.** 증상 줄의 글자를 조금 바꿔 우회하지 않는다. 문구를 옮기거나 더해도 다시 깨지지 않는 방법이어야 한다. 파일 형식(UTF-8 BOM 없음, CRLF)은 유지하고, 형식을 바꿔야만 고칠 수 있으면 멈추고 보고한다.
- [ ] **Step 4: 전체 시험 통과.**
- [ ] **Step 5: 커밋** — `fix: keep menu lines intact under UTF-8 cmd`
