# GitHub CLI One-Click Kit

**A Windows tool that installs GitHub CLI (`gh`), lets you use it through a Korean window and menu, and removes it safely.**
You don't have to memorize commands. Click a button or pick a number.

> This kit is an **unofficial helper**. It is not affiliated with, sponsored by, or endorsed by GitHub, Inc.
>
> 한국어: [README.md](README.md)

## One-minute start

1. Click **[Download the kit (ZIP)](https://github.com/sodam-ai/GitHub-CLI_One-Click_Kit/releases/latest/download/GitHub-CLI_One-Click_Kit.zip)**.
2. Right-click the ZIP → **Extract All**.
3. In the extracted folder double-click **`RUN.bat`** (your PC may show it as just **`RUN`**). After that, press the **blue button** on the screen. When the install finishes, press **[← 처음 화면]** (Home) and carry on with the blue button (install → log in → use). The screen text is Korean.

> If you see **"Windows protected your PC"**, click **More info → Run anyway**. Read the longer guide below only when you get stuck.

![Example of the dashboard home screen: installed version, login state and internet status at the top, a blue "로그인하기" (Log in) button showing what to do next in the middle, feature buttons below](docs/images/dashboard-home.png)

*Example screen. It uses made-up test data (the version number).*

> **About the diagrams:** the flow diagrams are written in a text format called Mermaid. The GitHub website draws them as pictures. Other programs may show them as code. In that case, read this file on the [GitHub repository page](https://github.com/sodam-ai/GitHub-CLI_One-Click_Kit) or in a viewer that supports Mermaid. The same content is also written as a table or text below each diagram.

---

## Table of Contents

**Users**

1. [Introduction](#1-introduction)
2. [Main Features](#2-main-features)
3. [Quick Start](#3-quick-start)
4. [Prerequisites](#4-prerequisites)
5. [Required Programs](#5-required-programs)
6. [Download](#6-download)
7. [Installation](#7-installation)
8. [Running](#8-running)
9. [Settings](#9-settings)
10. [How to Use](#10-how-to-use)
11. [How It Works](#11-how-it-works)
12. [Commands](#12-commands)
13. [Workflows](#13-workflows)
14. [Architecture](#14-architecture)
15. [Security and Data Flow](#15-security-and-data-flow)
16. [Operating Notes](#16-operating-notes)
17. [Uninstall](#17-uninstall)
18. [Troubleshooting](#18-troubleshooting)
19. [FAQ](#19-faq)

**Developers and administrators**

20. [Test, Build, Release](#20-test-build-release)
21. [File and Document Locations](#21-file-and-document-locations)

**Everyone**

22. [Update History](#22-update-history)
23. [Legal, Copyright, License, Commercial Use](#23-legal-copyright-license-commercial-use)
24. [Disclaimer](#24-disclaimer)

---

## 1. Introduction

### Words first

| Word | Plain meaning |
|---|---|
| **GitHub** | A service that stores code (program files) online and lets people work on it together |
| **GitHub CLI** (`gh`) | GitHub's official program. It works with GitHub through typed commands instead of the website |
| **Repository** | A box that holds one project's files and change history |
| **Terminal, black window** | A window where you type to tell the computer what to do |
| **Batch file** (`.bat`) | A Windows file that runs a set of steps when you double-click it |

### What it solves

`gh` is handy, but you have to type English commands. This kit turns that into a **Korean dashboard window** and a **numbered menu**.

### What is in it

| File | Double-clicking it |
|---|---|
| `INSTALL.bat` | Opens the install/update screen |
| `RUN.bat` | Opens the home screen (all features) |
| `UNINSTALL.bat` | Opens the removal screen |
| `tools\dashboard\` folder | Files that build the window (you don't run these yourself) |

> **Important:** this kit **does not contain** `gh`. It downloads it from official sources at install time.
>
> The window and menus are in **Korean**. This document gives the Korean label first and its meaning in parentheses.

---

## 2. Main Features

- **Install and update:** picks winget, Scoop or the official installer. The official installer runs only after GitHub's digital signature is checked.
- **Dashboard window:** shows installation state, signed-in account and internet connection at a glance.
- **Right inside the window:** install/update, troubleshooting (automatic check), removal, and PR, issue, release and Actions lists per repository.
- **17 menus:** login, repositories, PRs, issues, Gists, releases, Actions, SSH/GPG keys, extensions, settings, search, Codespaces, API, direct commands and more.
- **Easy start:** walks you from login to your first repository.
- **Safe removal:** backs up settings first and deletes nothing if the backup fails.
- **Black window mode:** the same work is possible on PCs that cannot open the window.

---

## 3. Quick Start

If this is your first time, this is all you need. Details come later.

### From first install to first use

The diagram shows the order from download to login. If you already have `gh`, skip the install step.

```mermaid
flowchart TD
    download["Download the ZIP"] --> unzip["Extract it"]
    unzip --> run["Double-click RUN.bat"]
    run --> check{"Is GitHub CLI installed"}
    check -->|"No"| install["Blue button: Install"]
    check -->|"Yes"| login["Blue button: Log in"]
    install --> login
    login --> use["Blue button: See my repositories"]
```

| Step | What to do | Where to click | What you should see | If not |
|---|---|---|---|---|
| 1 | [Download the ZIP](https://github.com/sodam-ai/GitHub-CLI_One-Click_Kit/releases/latest/download/GitHub-CLI_One-Click_Kit.zip) and extract it | Right-click the ZIP → **Extract All** | Three `.bat` files and a `tools` folder | [6. Download](#6-download) |
| 2 | Install (only without `gh`) | Double-click `RUN.bat` → **[설치하기]** → **[설치]** (Install) | "설치·업데이트를 마쳤습니다. 지금 버전: …" (Install finished, current version …) | [18. Troubleshooting](#18-troubleshooting) |
| 3 | Log in | **[← 처음 화면]** (Home) → **[로그인하기]** (Log in) → **Enter** in the black window | The browser opens | Look for the black window on the taskbar |
| 4 | Approve | Paste the 8-character code into the browser, then **Authorize** → when the black window asks "무엇을 해볼까요?" (What next?) type `3`, then `0` at the menu | Back in the window: "로그인: your account" and **[내 저장소 보기]** | Login in [10. How to Use](#10-how-to-use) |

> The black window may first show a few lines of warning and `How would you like to proceed?` with three choices. The warning is not an error. **With Git installed**, press **Enter** on the top one, `Set up gh ...`. **Without Git, or if you are not sure**, press the down arrow once to pick `Continue without it`, then **Enter**. (`Cancel` cancels the login.)

> If you see **"Windows protected your PC"**, click **More info → Run anyway**. It appears once for files from the internet. First make sure you downloaded from the GitHub address above.

---

## 4. Prerequisites

### Required

| Item | Details | How to check |
|---|---|---|
| Windows 10 or 11 (64-bit: x64 or ARM64) | Does not run on macOS or Linux | **Settings → System → About** |
| Internet connection | Needed for install, login and most features | Open any website |
| GitHub account | Free to create: https://github.com/signup | Sign in on the web |
| A folder you can write to | Backups, logs and downloads are saved in the kit folder | For example Documents or `D:\Tools` |

### Optional

| Item | What it gives you | Without it |
|---|---|---|
| Microsoft Edge or Google Chrome | The dashboard window. Edge is usually part of Windows | Black window mode |
| Git | Needed for cloning and for creating or checking out PRs | Only those features fail |

### Hardware

No special requirements. The kit itself is under 1 MB. `gh` and any repositories you download need their own space.

> **Tested on:** Windows 11. Not tested directly on Windows 10 or ARM64 PCs. Install and removal were checked only by automated tests with a fake `gh` and `winget`; they have not been run for real on a new PC without `gh`.

### Cost

| Item | Cost |
|---|---|
| This kit | Free |
| GitHub CLI | Free |
| GitHub account | Has a free plan |
| Some services such as Codespaces and GitHub Actions | May be **paid** beyond the free allowance: https://docs.github.com/billing |

---

## 5. Required Programs

**There is nothing you must install beforehand.** These are the programs the kit uses.

| Program | Required or optional | Version | Official address | Usual install location |
|---|---|---|---|---|
| Windows PowerShell | Required (part of Windows) | 5.1 | Built into Windows | `C:\Windows\System32\WindowsPowerShell\v1.0\` |
| GitHub CLI (`gh`) | Required (**the kit installs it**) | Latest stable | https://cli.github.com | `C:\Program Files\GitHub CLI\` |
| winget (App Installer) | Optional (installer tool) | Supported on Windows 10 1809 or later | https://learn.microsoft.com/windows/package-manager/winget/ | Built into Windows |
| Scoop | Optional (installer tool) | Latest | https://scoop.sh | `%USERPROFILE%\scoop\` |
| Git | Optional (clone and PR) | Latest | https://git-scm.com/download/win | `C:\Program Files\Git\` |
| Edge | Optional (dashboard window) | Latest | https://www.microsoft.com/edge | Built into Windows |
| Chrome | Optional (instead of Edge) | Latest | https://www.google.com/chrome/ | `C:\Program Files\Google\Chrome\` |

- Installation works **even without** winget and Scoop. The kit downloads GitHub's official installer (`.msi`) itself.
- `%USERPROFILE%` means your user folder (`C:\Users\yourname`).

---

## 6. Download

### Option A: ZIP (recommended for most people)

1. Click **[Download the kit (ZIP)](https://github.com/sodam-ai/GitHub-CLI_One-Click_Kit/releases/latest/download/GitHub-CLI_One-Click_Kit.zip)**. You always get the latest release.
2. (Recommended) Right-click the ZIP → **Properties** → check **Unblock** → **OK**. This reduces security warnings.
3. Right-click the ZIP → **Extract All**.
4. You are done when you see `INSTALL.bat`, `RUN.bat`, `UNINSTALL.bat` and `tools`. (There may be one more `GitHub-CLI_One-Click_Kit` folder inside; open it.)

> Don't run the files from inside the ZIP, and don't move a `.bat` file out on its own. The window needs the `tools` folder next to it.
>
> Version notes are on the [Releases page](https://github.com/sodam-ai/GitHub-CLI_One-Click_Kit/releases/latest). v1.0.0 is an old version without the dashboard; do not download it.

### Option B: Git (if you know Git)

```bat
git clone https://github.com/sodam-ai/GitHub-CLI_One-Click_Kit.git
```

Open `cmd` in the parent folder you want and run it. A `GitHub-CLI_One-Click_Kit` folder should appear.

---

## 7. Installation

"Installation" here means **installing GitHub CLI on your PC**. The kit itself only needs to be extracted.

### In the window (recommended)

1. Double-click `INSTALL.bat`.
2. On the **설치 · 업데이트** (Install / Update) screen, click **[설치]** (Install) or **[업데이트]** (Update).
3. If Windows asks for permission, click **Yes**.
4. Success is when you see "설치·업데이트를 마쳤습니다" (Install finished) with a version number.

![Example of the install/update screen showing the current version and the update button](docs/images/dashboard-install.png)

*Example screen (made-up version number).*

### How the install method is chosen

The kit looks at your PC. For a first install the order is winget, then Scoop, then the official installer. A `gh` installed by Scoop is updated with Scoop.

```mermaid
flowchart TD
    begin["INSTALL.bat"] --> scoopgh{"Was gh installed by Scoop and is scoop there"}
    scoopgh -->|"Yes"| scoopupd["scoop update gh"]
    scoopgh -->|"No"| haswinget{"Is winget there"}
    haswinget -->|"Yes"| winget["Install or update with winget"]
    haswinget -->|"No"| newscoop{"Is gh missing and scoop there"}
    newscoop -->|"Yes"| scoopins["scoop install gh"]
    newscoop -->|"No"| msi["Download the official msi"]
    msi --> sign{"Is the GitHub signature valid"}
    sign -->|"Yes"| runmsi["Run the installer"]
    sign -->|"No"| stop["Do not run it, stop"]
    scoopupd --> verify["Check that gh runs"]
    winget --> verify
    scoopins --> verify
    runmsi --> verify
```

| Situation | Method |
|---|---|
| `gh` was installed by Scoop | `scoop update gh` |
| winget is available | `winget install` or `winget upgrade` |
| No `gh`, only Scoop | `scoop install gh` |
| Anything else | Download the official `.msi`, check the signature, run it |

When you install or update from the window (including the **U** update in the black window), the kit actually runs `gh` at the end and does not report success if it cannot. A first install in the black window only checks that the `gh` file is there.

### Installing in the black window

Open a terminal in the kit folder as described in [Running](#8-running), then run:

```bat
.\INSTALL.bat --classic
```

- First install: runs `[1/5]` to `[5/5]` without asking, shows "설치 완료" (Install complete), then opens `RUN.bat`.
- Already installed: press **U within 5 seconds** to update; otherwise `RUN.bat` opens. Keep the keyboard in English input mode.
- If you double-click `INSTALL.bat` and the window cannot open, the black window takes over and starts installing **without asking**.

### Manual install if automatic install fails

1. Open https://github.com/cli/cli/releases/latest
2. Download the file with `windows_amd64.msi` in its name (`windows_arm64.msi` on ARM PCs).
3. Right-click → **Properties** → **Digital Signatures** and check for `GitHub, Inc.`
4. Double-click to install, then run `RUN.bat`.

---

## 8. Running

### Dashboard window (default)

**Double-click** `RUN.bat`. A black window appears briefly, then the dashboard window opens.
Closing the window ends it. If an install or removal is running, it finishes first.

### Which screen opens

A bat file first tries to open the window, and falls back to the black window if it can't.

```mermaid
flowchart TD
    bat["Run a bat file"] --> classic{"Is there classic or another argument"}
    classic -->|"Yes"| black["Black window mode"]
    classic -->|"No"| open["tools/dashboard/open.bat"]
    open --> ready{"Is the window ready"}
    ready -->|"Yes"| window["Dashboard window"]
    ready -->|"No"| reason["Show one line with the reason"]
    reason --> black
```

| How you run it | Result |
|---|---|
| Double-click (no argument) | Dashboard window. On failure it says why and uses the black window |
| `--classic` | Black window from the start |
| `.\RUN.bat --menu N` | Opens menu N (1 to 17) directly in the black window |

### Opening a terminal in the kit folder

1. Open the kit folder in File Explorer.
2. Click the **address bar** at the top, type `cmd` and press **Enter**.
3. Type the command in the window that opens.

```bat
.\RUN.bat --classic
```

You should see the version, login state and 17 menus. Type a number and press Enter. Type `0` to quit.
The `.\` in front means "the file in this folder".

---

## 9. Settings

**Most users have nothing to set up.** Just log in.

### `gh` settings

Change them in menu `[10] 설정 / 별칭` (Settings / Aliases; in the window: **[더 많은 기능]** (More) → 고급 기능 (Advanced) → **[설정 / 별칭]**).

| Key | Meaning |
|---|---|
| `editor` | Editor used for long text |
| `git_protocol` | How repositories are downloaded (`https` or `ssh`) |
| `browser` | Browser used to open links |
| `pager` | Program that shows long output page by page |

### Environment variables (optional, advanced)

Environment variables are settings passed to programs. Use them **only if you need them**.

| Name | Read by | Meaning |
|---|---|---|
| `GH_TOKEN`, `GITHUB_TOKEN` | `gh` | Use this token instead of the saved login. **This is a secret** |
| `GH_HOST` | `gh`, kit | Address of a company GitHub server |
| `GH_REPO` | `gh`, `RUN.bat` | Preselects the repository (`owner/repo`) |
| `GH_CONFIG_DIR` | `gh`, kit | Settings folder. Removal backs it up and **does not delete it** (it is deleted if it points inside one of the 5 folders in section 17) |
| `XDG_CONFIG_HOME` | `gh`, kit | Parent of the settings folder. Treated the same way |
| `GH_TELEMETRY` | `gh` | Set `false` to turn off `gh` usage statistics |

**How to set one (Windows):**

1. Search the Start menu for **"Edit environment variables for your account"** and open it.
2. Under **User variables**, click **New**.
3. Enter the name and value, then **OK**.
4. Close all black windows and the dashboard window, then start again.

> **Caution:** don't write tokens into `.bat` files or documents, and don't leave them in screenshots. With browser login you never handle a token yourself.

---

## 10. How to Use

### Home screen

| Area | What it is |
|---|---|
| Top right | **[글자 크게]** (Bigger text), **[도움말]** (Help) |
| Status chips | `gh` version, signed-in account, internet. **[새로고침]** (Refresh) checks again. Click the expired-login warning to open the login menu |
| **Blue button** | Shows the one thing to do next: **[설치하기]** (Install) before installing, **[로그인하기]** (Log in, Easy start menu 17) before login, **[내 저장소 보기]** (See my repositories) after. The 1·2·3 marks above it show how far you are |
| **[질문에 답하며 따라 하기]** (Guided by questions) | Easy start (menu 17) in a black window |
| **[더 많은 기능]** (More) | Click to unfold Gist, SSH/GPG keys, search, Codespace and advanced features |
| Keyboard | **Tab** to move, **Enter** to press. **Esc** closes help or a message first, then goes to the first screen (it does nothing while the cursor is in an input box or list) |
| Buttons marked **창 안** (In window) | Handled right in the window |
| Buttons marked **검은 창** (Black window) | Needs you to answer questions, so the matching `RUN.bat` menu opens in a new black window |

### Log in

1. Click **[로그인하기]** (Log in) on the first screen. It starts at once, with no number to pick. (Or **[로그인 관리]** (Login) → type `1` in the black window.)
2. If the black window asks `How would you like to proceed?`, choose the top `Set up gh ...` with Git installed, or `Continue without it` without Git or if you are not sure (move with the arrows, then **Enter**). An older `gh` asks `Authenticate Git with your GitHub credentials? (Y/n)` instead: `Y` with Git, `n` without or if unsure. If you install Git later, type `auth setup-git` in menu `[15]` to connect it. Then an 8-character code appears (for example `ABCD-1234`). Supported versions copy it for you. Press **Enter** and the browser opens.
3. Paste it into the browser that opens (Ctrl+V) and click **Authorize**.
4. If you started with the blue button, the black window asks "무엇을 해볼까요?" (What next?). The first time, type `3`, then `0` at the menu to close it. Back in the dashboard you see "로그인: your account".

| No. | Login menu item |
|---|---|
| 1 | Browser login (easiest) |
| 2 | Token login. English questions follow; where it asks how to log in, choose `Paste an authentication token`. Answer `n` to `Authenticate Git ...?` if you have no Git (create at https://github.com/settings/tokens, minimum scopes `repo`, `read:org`, `gist`) |
| 3 | Enterprise login (company server address) |
| 4 | Show login status |
| 5 | Log out |
| 6 | Show token (any key clears the screen) |
| 7 | Refresh token |
| 8 | Switch account |

### Viewing repository lists (in the window)

1. On the home screen click **[저장소]** (Repositories), **[풀 리퀘스트]** (Pull requests), **[이슈]** (Issues) or **[릴리스 · Actions]**.
2. Pick from your repository list (up to 100), or type `owner/repo` (for example `cli/cli`) and click **[보기]** (View).
3. Switch tabs (Pull requests / Issues / Releases / Actions) to see the latest 30.
4. **[브라우저에서 보기]** (View in browser) on a list row opens that item on the web.
5. For actions that **change** things (create, merge), the buttons at the bottom continue in a black window.

### Troubleshooting screen (in the window)

**[문제 해결]** (Troubleshoot) checks GitHub CLI, Git, internet and login and marks each **정상** (OK), **주의** (Warning) or **문제** (Problem). **[점검 결과를 파일로 저장]** (Save results to a file) creates `gh-help-log.txt` in the kit folder. A file saved from the window leaves out lines containing tokens. A file saved from black window `16` holds the status output of `gh` as it is, so a token line masked with `*` and your account name are in it. Either way, open it before sending it to anyone.

### The 17 menus

Open them with window buttons or by number in the black window.

| No. | Menu | What you can do |
|---|---|---|
| 1 | Login | See the login table above |
| 2 | Repositories | Clone, create, my list, info, fork, rename, **delete**, open in browser, my activity, archive |
| 3 | Pull requests | List, create, view, checkout, merge, close, reopen, diff, status, mark ready, review, checks |
| 4 | Issues | List, create, view, close, reopen, edit, comment, status, pin, transfer, labels |
| 5 | Gist | List, create (secret or public), view, edit, **delete**, clone |
| 6 | Releases | List, create, view, download, edit, **delete** |
| 7 | Workflows / Actions | Run list, view, watch, rerun failed, cancel, workflow list and run, artifacts and logs |
| 8 | SSH / GPG keys | List, add, **delete** for each |
| 9 | Extensions | List, install, upgrade, upgrade all, remove, create, browse |
| 10 | Settings / Aliases | Settings list, get, set; alias list, create, delete, import |
| 11 | GitHub search | Repositories, issues, PRs, code, commits |
| 12 | Codespaces | List, create, SSH, VS Code, stop, delete, logs |
| 13 | API calls | GET, POST, my info, rate limit, GraphQL |
| 14 | Version / Update | Check version, update via winget or Scoop (in the window: **설치 · 업데이트**) |
| 15 | Direct command | Type a command without `gh`. `back` returns |
| 16 | Troubleshoot | Automatic check (in the window: the troubleshooting screen) |
| 17 | Easy start | Check login → download, create or just look around |

- PRs, issues, releases and Actions (3, 4, 6, 7) ask for the **target repository** when none is set yet. A black window opened from the repository screen goes straight to the chosen one. Press `R` to change it.
- PR **create and checkout** change files on your PC, so they ask for the **project folder path**. If that folder's repository differs from the chosen one, you are asked whether to continue.
- When a file path is asked for, you can **drag the file into** the black window.
- The "current repository" (just Enter) under **info** in menu 2 works only inside a repository folder. Type `owner/repo` instead.
- **Open in browser** in menu 2 gives an English error (`not a git repository`) when you started `RUN.bat` yourself in a kit folder from a ZIP. In a black window opened from the repository screen it opens the chosen repository.
- A **secret Gist** in menu 5 is only left out of search; **anyone who knows its address can read it.** Don't put passwords, tokens or company material in one.

### How deletions are confirmed

| What is deleted | Confirmation |
|---|---|
| Repository | Type `YES` (menu `[2]` → `[7]`; lower case also works) |
| Label, Gist, release, SSH key, GPG key | **Y** key (N cancels) |
| Alias, extension, Codespace | Passed straight to `gh` without an extra kit prompt |
| GitHub CLI itself | Window: **[제거]** (Remove) button; black window: **Y** key |

> **Caution:** if you type a delete command into `[15]` direct command, the kit does not ask again and passes it to `gh` as it is. A delete command with `--yes`, for example, deletes at once.

---

## 11. How It Works

<details>
<summary>How it works in detail (click to open)</summary>

### What the dashboard window does

1. `open.bat` creates a temporary folder and starts `dash_server.ps1` (a small server inside your PC) hidden.
2. The server opens a random port on `127.0.0.1` and creates a new secret string (token) each time.
3. It opens Edge or Chrome as an **app window** with a temporary profile.
4. When you click a button, the server runs `gh`, runs a bat file, or opens a black window.
5. When you close the window, the server ends and the temporary folder is deleted.

### Install and removal are done by one bat file

The window has no install or removal logic of its own. It runs `INSTALL.bat --gui` or `UNINSTALL.bat --gui` and reads the result lines (`##STEP:...`). Removal, and the **U** update in `INSTALL.bat`, use the same code as the window. The update in `RUN.bat` menu `14` is separate: it shows the version before and after and does not check whether it succeeded. The **first install** in the black window follows the same order (winget → Scoop → official installer) but is written separately. Installs and removals started from the dashboard run one at a time per user. Don't start another one from a black window at the same moment.

</details>

---

## 12. Commands

<details>
<summary>Command list (click to open)</summary>

Type every command in a **black window opened in the kit folder**.

### Kit commands

| Command | Meaning |
|---|---|
| `.\INSTALL.bat` | Install window |
| `.\INSTALL.bat --classic` | Install in the black window |
| `.\RUN.bat` | Dashboard window |
| `.\RUN.bat --classic` | Black window menu |
| `.\RUN.bat --menu 2` | Open menu 2 directly |
| `.\UNINSTALL.bat` | Removal window |
| `.\UNINSTALL.bat --classic` | Removal in the black window |

`--gui` is an argument the window uses internally. It runs without a confirmation screen, so don't use it yourself.

### `gh` commands run by the menus

`<...>` is what you type.

| Menu | Task | Actual command |
|---|---|---|
| 1 | Browser login | `gh auth login -h github.com -p https -w` (adds `--clipboard` if supported) |
| 1 | Status, log out | `gh auth status`, `gh auth logout` |
| 2 | Clone, create | `gh repo clone <owner/repo>`, `gh repo create` |
| 2 | List, view | `gh repo list --limit 30`, `gh repo view` |
| 2 | Fork, rename, archive | `gh repo fork`, `gh repo rename`, `gh repo archive` |
| 2 | Delete (after typing `YES`) | `gh repo delete <owner/repo> --yes` |
| 3 | List, create, view | `gh pr list`, `gh pr create`, `gh pr view <number>` |
| 3 | Merge, checkout, diff | `gh pr merge <number>`, `gh pr checkout <number>`, `gh pr diff <number>` |
| 4 | List, create, comment | `gh issue list`, `gh issue create`, `gh issue comment <number> --body <text>` |
| 5 | Create a public Gist | `gh gist create <file> --public` |
| 6 | Create, download | `gh release create <tag>`, `gh release download <tag> --dir downloads` |
| 7 | Run list, logs, rerun failed | `gh run list`, `gh run view <ID> --log`, `gh run rerun <ID> --failed` |
| 8 | List and add keys | `gh ssh-key list`, `gh ssh-key add <file>`, `gh gpg-key add <file>` |
| 9 | Install extension, upgrade all | `gh extension install <owner/name>`, `gh extension upgrade --all` |
| 10 | Change setting, alias | `gh config set <key> <value>`, `gh alias set <name> <command>` |
| 11 | Search | `gh search repos <query>` (also `issues`, `prs`, `code`, `commits`) |
| 12 | Codespaces | `gh codespace list`, `gh codespace create` |
| 13 | API | `gh api <path>`, `gh api graphql -f query=<query>` |
| 14 | Update | `winget upgrade --id GitHub.cli` or `scoop update gh` |

Full command reference: https://cli.github.com/manual

### Direct command examples (menu 15)

```text
repo list --limit 10
repo clone cli/cli "D:\My Projects\cli"
auth refresh -h github.com -s delete_repo
```

- Line 1: show 10 of your repositories.
- Line 2: clone into **the folder you want** (the menu's clone saves inside the kit folder).
- Line 3: add the permission needed to delete repositories (only when you really need to).

</details>

---

## 13. Workflows

<details>
<summary>Workflows (click to open)</summary>

### A common work flow

Get a repository, change it, then create a PR (a proposed change). The kit does not edit files, commit or push; you do that with your editor and Git.

```mermaid
flowchart TD
    clone["Menu 2 clone the repository"] --> edit["Edit files in my editor"]
    edit --> push["commit and push with Git"]
    push --> create["Menu 3 create a PR"]
    create --> checks["Menu 3 view PR checks"]
    checks --> merge["Menu 3 merge the PR"]
```

| Step | Where | What to do |
|---|---|---|
| 1 | Kit `[2]` → `[1]` | Clone (type `owner/repo`) |
| 2 | Editor | Change files |
| 3 | Git | Commit and push on a new branch |
| 4 | Kit `[3]` → `[2]` | Enter the project folder path and create the PR |
| 5 | Kit `[3]` → `[12]` | See the automatic check results |
| 6 | Kit `[3]` → `[5]` | Merge (if you have permission) |

### Other flows

| I want to | Order |
|---|---|
| Go from nothing to a first repository | `RUN.bat` → **[설치하기]** → **[설치]** → **[← 처음 화면]** → **[로그인하기]** |
| Record a to-do or bug | **[이슈]** → pick a repository → **[이슈 작업 (만들기 · 닫기)]** → `2` |
| Download release files | `[6]` → repository → `4` → tag → look in the kit's `downloads` folder |
| Rerun a failed automation | `[7]` → repository → `1` to find the ID → `4` |
| Something does not work | **[문제 해결]** |

</details>

---

## 14. Architecture

<details>
<summary>Architecture (click to open)</summary>

### Parts

Inside your PC, the window, a small server, the bat files and `gh` are connected in turn. `gh` is what talks to GitHub for your tasks. Besides that, the kit itself connects only for the connection test (ping) and when `INSTALL.bat` downloads the installer itself.

```mermaid
flowchart LR
    user["User"]
    subgraph pc["My PC"]
        window["Dashboard window dashboard.html"]
        server["Server dash_server.ps1"]
        lib["Helper kit_lib.ps1"]
        bats["INSTALL.bat UNINSTALL.bat"]
        menu["RUN.bat black window"]
        gh["GitHub CLI"]
    end
    cloud["GitHub"]
    user --> window
    user --> menu
    window --> server
    server --> lib
    server --> bats
    server --> menu
    lib --> gh
    menu --> gh
    bats --> gh
    gh --> cloud
    bats -->|"Download installer directly"| cloud
```

| Part | File | Role |
|---|---|---|
| Window | `tools\dashboard\dashboard.html` | Screens and buttons |
| Opener | `tools\dashboard\open.bat` | Starts the server, falls back to the black window |
| Server | `tools\dashboard\dash_server.ps1` | Handles window requests (inside your PC only) |
| Helper | `tools\dashboard\kit_lib.ps1` | `gh` queries, input checks |
| Install and removal | `INSTALL.bat`, `UNINSTALL.bat` | The actual install and removal |
| Menu | `RUN.bat` | 17 menus |
| GitHub CLI | `gh` (not included in the kit) | Sends requests to GitHub |
| GitHub | Outside service | Handles requests. `INSTALL.bat` also contacts it when downloading the installer |

</details>

---

## 15. Security and Data Flow

### Where information goes

This is the flow when you view a repository list. The window does not contact GitHub itself; `gh` does, through the server on your PC.

```mermaid
sequenceDiagram
    participant user as User
    participant window as Dashboard window
    participant server as Server on my PC
    participant gh as GitHub CLI
    participant github as GitHub
    user->>window: Choose a repository
    window->>server: Ask for the list with the token
    server->>server: Check token, address and repository name
    server->>gh: Run the list command
    gh->>github: Request with the saved login
    github-->>gh: List
    gh-->>server: Result
    server-->>window: Result
    window-->>user: Show on screen
```

| Step | What happens |
|---|---|
| 1 | The window asks the server on your PC, with a secret token |
| 2 | The server checks the token, the address and the repository name format |
| 3 | The server runs `gh` |
| 4 | `gh` asks GitHub with the saved login, and the result is shown on screen |

### Outside connections

| When | To | What |
|---|---|---|
| Status and checks (when the window opens, on Refresh, on return to the window, when the black window starts) | github.com, GitHub servers | Connection test (ping), check that the saved login is still valid (`gh` connects with it) |
| Login | github.com (browser) | Login approval |
| GitHub tasks | GitHub servers (`gh` connects) | What you asked for |
| Install and update | winget or Scoop sources, or api.github.com and GitHub releases | Install files |

The kit itself does not collect or send usage statistics. `gh` has its own usage statistics feature, which you can turn off with the environment variable `GH_TELEMETRY=false`.

### Protections

- The server accepts only `127.0.0.1` (your PC). Every request is checked for the token and the address.
- A repository name typed in the window reaches `gh` only if it passes a format check.
- Titles and descriptions written by others are shown **as text only**.
- A program dropped into the kit folder is not run in place of the real one.
- The official installer runs only with a valid GitHub, Inc. signature.
- Removal backups leave out the login file (`hosts.yml`).

### Where the login is kept

`gh` keeps the login token in the Windows credential store, and if that is unavailable, in a text file in its settings folder. The kit never asks for or stores your password.

### Personal information: what stays on your PC and what leaves it

| What | Where | What it can contain |
|---|---|---|
| Settings backup | `gh-config-backup\` in the kit folder | `gh` settings and aliases (the login file `hosts.yml` is left out) |
| Check results | `gh-help-log.txt` in the kit folder | Version, login state, account name |
| Downloads | `downloads\` and cloned repositories in the kit folder | The files you downloaded |

- This kit **sends nothing to its author.** It has no receiving server and no collection feature.
- What `gh` sends to GitHub falls under GitHub's privacy statement: https://docs.github.com/site-policy/privacy-policies/github-general-privacy-statement

---

## 16. Operating Notes

- **Where clones and downloads go:** repositories cloned from the menu and the `downloads` folder are created **inside the kit folder**. Move them before deleting the kit folder.
- **Deletion cannot be undone.** Check the name again before deleting a repository, release, Gist or key.
- **Visibility:** check public or private when creating a repository or Gist. Others can copy anything you publish.
- **Updates:** keep `gh` current on the **설치 · 업데이트** screen. To update the kit, download the ZIP again into a new folder and move your `gh-config-backup`, `downloads` and cloned repositories.
- **Company PCs:** security policy may block scripts, installs or connections. The window (including the install and removal screens) and the direct install in `INSTALL.bat` run PowerShell with `-ExecutionPolicy Bypass`, so if there is a policy, ask your administrator first.
- **Backup folders:** look inside `gh-config-backup`, `gh-help-log.txt` and `downloads` before sending them to anyone.
- **Known limits:** POST in menu 13 cannot send a request body. Network drives, OneDrive folders and keyboard-only operation have not been verified.
- **Where access is blocked (firewall, proxy):** the black window and the v2.1.0 window may wrongly say "로그인 안 됨" (not logged in) or expired. Check the connection first.
- **Slow connections:** if a query from the window takes over 60 seconds, the kit ends that `gh` run. According to `gh`, interrupting a login refresh can mean logging in again.

---

## 17. Uninstall

### In the window

1. Double-click `UNINSTALL.bat` (or **[제거]**, Remove, on the home screen).
2. Check what will be deleted.
3. Click **[제거]**. **It starts at once, without asking again.** If Windows asks for permission, click **Yes**.
4. Check the step results and "제거 완료" (Removal complete).

> **Only settings files are backed up.** Installed extensions, history and cached data are deleted without a backup.

In the black window run `.\UNINSTALL.bat --classic`, read the notice and press **Y**.

### Order of removal

Settings are backed up, accounts logged out, the program removed, then settings folders deleted. It stops if the backup or the removal fails. If logout fails it tells you and continues.

```mermaid
flowchart TD
    confirm["Confirm removal"] --> able{"Is there a tool that can remove it"}
    able -->|"No"| halt1["Do nothing and explain"]
    able -->|"Yes"| backup["Back up settings"]
    backup -->|"Failed"| halt2["Stop and delete nothing"]
    backup -->|"Done"| logout["Log out all accounts"]
    logout --> remove["Remove with winget or scoop"]
    remove -->|"gh remains"| halt3["Stop without deleting settings folders"]
    remove -->|"Removed"| clean["Delete settings and cache folders"]
```

| Step | What happens | If it fails |
|---|---|---|
| Tool check | Can winget or Scoop remove it | Stops without logging out. Remove it in Windows **Settings → Apps → Installed apps** |
| Backup | Copies into `gh-config-backup\date-time\` in the kit folder | Nothing is deleted |
| Log out | All saved accounts | Tells you and continues. Revoke at https://github.com/settings/applications |
| Remove | winget, then Scoop if still there | Settings folders are kept |
| Clean up | Deletes the 5 folders below | Lists the folders it could not delete |

Folders deleted (only if present):

```text
%APPDATA%\GitHub CLI
%USERPROFILE%\.config\gh
%LOCALAPPDATA%\GitHub CLI
%USERPROFILE%\.local\share\gh
%USERPROFILE%\.local\state\gh
```

- **Installed `gh` extensions are deleted without a backup.** If you need them, write down the list from `gh extension list`.
- If you installed `gh` another way, such as from a ZIP or with Chocolatey, removal may fail after logging you out. Remove it the way you installed it.
- To restore settings, copy the files from the backup folder back to the original folder. The screen shows which number is which folder during removal (it disappears when you close the window, so note it down). You have to log in again.
- The kit itself stays. If you don't need it, move the folder to the Recycle Bin.
- **If you removed GitHub CLI in Windows Settings:** this tool says it is not installed and does nothing, so there is no logout and no folder cleanup. Delete the 5 folders above yourself and revoke GitHub CLI at https://github.com/settings/applications .

---

## 18. Troubleshooting

**Start with [문제 해결] (Troubleshoot) on the home screen** (menu `16` in the black window).

### Window and startup

| Symptom | Cause | Fix |
|---|---|---|
| "Windows protected your PC" | File from the internet | Check where you got it, then **More info → Run anyway** |
| "대시보드 파일이 없어…" (dashboard files missing) | No `tools` folder | Extract the whole ZIP again |
| "Edge 나 Chrome 을 찾지 못해…" (no Edge or Chrome) | No browser | Install Edge or Chrome, or keep using the black window |
| "PowerShell 을 실행할 수 없어…" (cannot run PowerShell) | Blocked by policy | Use the black window; on a company PC ask your administrator |
| "임시 폴더를 만들지 못해…" (cannot create temp folder) | Cannot write to `%TEMP%` | Check disk space and permissions |
| "통신 포트를 열지 못해…" (cannot open a port) | Security software blocking | Restart the PC, check security software |
| "30초 안에 창이 준비되지 않아…" (not ready in 30 s) | Slow or blocked | Run it again |
| "대시보드 창을 열지 못해…" (could not open the window) | The page did not load | Run it again; if it persists, use the black window |
| "연결이 끊겼습니다" (disconnected) in the window | Server ended | Close the window and run the bat again |
| "다른 창에서 설치 또는 제거가 진행 중" (another window is busy) | Two at once | Wait for it to finish |
| Clicked a black window button, nothing visible | Hidden behind other windows | Check the taskbar |
| Korean text is garbled | A file was re-saved in another encoding | Download the ZIP again |

### Installation and `gh`

| Symptom | Cause | Fix |
|---|---|---|
| (Black window) "설치를 확인하지 못했습니다" (could not verify install) | The new location is not picked up yet | Restart the PC, then `RUN.bat` |
| "설치·업데이트에 실패했습니다" (install failed) | Several | Read the **[오류]** (error) line in the progress text. "종료 코드" (exit code): run again, click Yes, check the internet. "설치 파일을 받지 못했습니다" (download failed): check the internet. "gh 를 실행할 수 없습니다" (cannot run gh): restart the PC. "서명을 확인하지 못해" (signature): [install manually](#7-installation) |
| "서명을 확인하지 못해…" (signature not verified) | The file is not officially signed | Don't run it; [install manually](#7-installation) |
| "GitHub CLI 가 설치되어 있지 않습니다" (not installed, from RUN) | Not installed yet | `INSTALL.bat` |
| Installed, but shown as "설치 안 됨" (not installed) | Slow response | **[새로고침]**; if it persists, restart the PC |

### Login and tasks

| Symptom | Cause | Fix |
|---|---|---|
| "인터넷 연결 안 됨" (offline) although online | Company network blocks the ping test | If other features work, carry on. If the blue button only says **[다시 확인]** (Check again), open **[로그인 관리]** and type `1` in the black window |
| Expired account warning | Login expired, revoked, or account suspended. The black window and the v2.1.0 window also show it when GitHub cannot be reached | Check the connection first, then log in again from **[로그인 관리]** |
| "로그인 확인 실패" (could not check login), "GitHub 에 접속하지 못했습니다" (cannot reach GitHub) | The status check failed or was slow: firewall, proxy, GitHub outage and so on (the second message exists from the version after v2.1.0) | Check the connection, then **[새로고침]** |
| Login refused because of `GH_TOKEN` | A token is set in an environment variable | Remove it under [Settings](#9-settings) and restart |
| English error after login that `git` cannot be found | Chose `Set up gh ...` or `Y` on a PC without Git | The login itself is saved. Check with **[새로고침]** (Refresh) in the window |
| "저장소 이름 형식이 올바르지 않습니다" (bad repository name format) | Input format | Type it as `owner/repo` |
| Permission error when deleting a repository | No `delete_repo` permission | In menu 15: `auth refresh -h github.com -s delete_repo` |
| "git 저장소 폴더가 아니거나…" (not a git folder) | No Git, or wrong folder | Install Git, enter the right folder path |
| "not a git repository" (menu 2: open in browser, or Enter under info) | The kit folder is not a repository folder | For info type `owner/repo`. For the browser choose the repository on the repository screen, press **[저장소 작업 (만들기 · 복제)]**, then type `8` in the black window |
| Y, N or U key does nothing | Korean input mode | Press the Han/Eng key to switch to English |
| Odd results for a search with quotes | Command parsing | Search without quotes |

### Removal

| Symptom | Fix |
|---|---|
| "백업에 실패해 멈췄습니다" (backup failed) | Make sure the kit folder is writable (read-only, permissions) |
| "GitHub CLI 를 지우지 못했습니다" (could not remove) | Run again and click Yes. If it still fails, remove it in **Settings → Apps → Installed apps** and follow the last note in [17. Uninstall](#17-uninstall) |
| "GitHub CLI 는 지웠지만 확인할 것이 있습니다" (removed, please check) | Logout or some folder deletion failed. Revoke access or delete the folder as the screen says |

### Asking for help

Check the content of the file made by **[문제 해결] → [점검 결과를 파일로 저장]**, then describe the symptom in [Issues](https://github.com/sodam-ai/GitHub-CLI_One-Click_Kit/issues). **Don't post tokens, passwords or company information.** Anyone can read Issues.

---

## 19. FAQ

**Is it free?**
The kit and GitHub CLI are free. Some GitHub services may be paid.

**Does it work on macOS or Linux?**
No. Windows only.

**Is the window exposed to the internet?**
No. It works only inside your PC (`127.0.0.1`).

**I already have GitHub CLI. Can I use the kit?**
Yes. Just use `RUN.bat`; you don't need `INSTALL.bat`.

**I'm worried about deleting a repository by mistake.**
In the repository menu (`[2]` → `[7]`) you have to type `YES`, and a separate permission is needed. Window buttons alone cannot delete it. But if you type a delete command yourself into `[15]` direct command, the kit does not ask again.

**Do I need administrator rights?**
Windows may ask for permission during install and removal. Everyday use does not need it.

**Is there an English interface?**
The window and menus are Korean. Messages printed by `gh` are in English.

**Does it collect my information?**
No. See the personal information part of [15. Security and Data Flow](#15-security-and-data-flow).

---

## 20. Test, Build, Release

<details>
<summary>For developers (click to open)</summary>

For developers and administrators. Regular users can skip this.

### Tests

Behavior is checked in an isolated folder with fake `gh`, `winget` and `git`, built so that your real account and settings are not touched. Run from the kit folder:

```bat
powershell -NoProfile -ExecutionPolicy Bypass -File tools\dashboard\tests\run-tests.ps1
```

- A subset: add for example `-Only ui` (`tools\dashboard\tests\test_ui.ps1`).
- Success: the last line is `passed=N failed=0`.
- Failure: use the names on the `FAIL` lines. It can take a while.
- Needs: Windows PowerShell 5.1 (part of Windows).

### Build

**There is no build step.** The files run as they are.

### When editing

- Save `.bat` files as **UTF-8 without BOM** with **CRLF** line endings. Otherwise Korean text breaks or commands run wrongly.
- Use only ASCII characters in `.ps1` files.
- If you change menu numbers, update the window buttons, the numbers the server allows, and the documents together.

### Exit codes

| File | Code | Meaning |
|---|---|---|
| `INSTALL.bat` | 0 / 2 / 3 | Success (including when the dashboard window was opened) / manual install guidance / failure |
| `UNINSTALL.bat` | 0 / 2 / 3 / 4 / 5 | Done (including a partly failed logout or folder deletion, a cancel or missing `gh` in the black window, and opening the dashboard window) / not confirmed (`--gui`) / no `gh` (`--gui`) / backup failed / `gh` could not be removed |

### Release

This kit is not a program you host on a server. **Releasing means putting it on the GitHub repository.**

1. Make changes on a new branch.
2. Run the tests above and confirm `failed=0`.
3. Use `git status` and `git diff` to make sure no secrets, personal paths or backup folders are included.
4. Use the **first group** of commands below to push, open a PR and merge it into `main`. Do not push to `main` directly.
5. Run the **second group** only when releasing a version. The ZIP holds the whole kit without the test files, including `LICENSE` and `NOTICE`. Keep the name **`GitHub-CLI_One-Click_Kit.zip`** (the download links in this guide use it).

Replace `my-change`, `README.md`, `vX.Y.Z` and the text in quotes with your own. You need Git and a `gh` login.

```bat
REM First group: push and merge
git switch -c my-change
git add README.md
git commit -m "docs: update guide"
git push -u origin my-change
gh pr create --fill
gh pr merge --squash

REM Second group: release a version
git switch main
git pull
git archive --format=zip --prefix=GitHub-CLI_One-Click_Kit/ -o GitHub-CLI_One-Click_Kit.zip HEAD -- . ":(exclude)tools/dashboard/tests" ":(exclude).gitattributes" ":(exclude).gitignore"
gh release create vX.Y.Z GitHub-CLI_One-Click_Kit.zip --title "vX.Y.Z" --notes "what changed"
```

</details>

---

## 21. File and Document Locations

<details>
<summary>File list (click to open)</summary>

```text
GitHub-CLI_One-Click_Kit
├─ INSTALL.bat
├─ RUN.bat
├─ UNINSTALL.bat
├─ tools
│  └─ dashboard
│     ├─ open.bat
│     ├─ dash_server.ps1
│     ├─ kit_lib.ps1
│     ├─ dashboard.html
│     └─ tests
├─ docs
│  └─ images
├─ README.md
├─ README.en.md
├─ LICENSE
├─ NOTICE
├─ .gitattributes
└─ .gitignore
```

| File or folder | Description | Needed to use it |
|---|---|---|
| `INSTALL.bat`, `RUN.bat`, `UNINSTALL.bat` | Run files | Required |
| `tools\dashboard\` (without `tests`) | Dashboard window | Required for the window |
| `tools\dashboard\tests\` | Automated tests | For developers |
| `docs\images\` | Example screens in the documents | For documents |
| `README.md`, `README.en.md` | User guide (Korean is the reference) | Recommended |
| `LICENSE`, `NOTICE` | License and notices | Required when redistributing |
| `.gitattributes`, `.gitignore` | Repository settings | For developers |

Things that may appear while you use it: `gh-help-log.txt`, `gh-config-backup\`, `downloads\`, cloned repository folders. The first three are listed in `.gitignore` so Git does not pick them up. **Cloned repository folders are not listed**, so check they are not mixed in when you upload changes to the kit.

</details>

---

## 22. Update History

Based on the actual Git history. Click a title to open it.

<details>
<summary><b>Next version (not released yet): guidance when the connection is blocked</b></summary>

- Where access to GitHub is blocked, the dashboard no longer says the login has expired; it says GitHub cannot be reached
- The guide was checked against the code again and its notes on deletion prompts, login steps and personal information were corrected

</details>

<details>
<summary><b>2026-12-28: v2.1.0 screens and guidance for first-time users</b></summary>

- The blue button on the first screen shows what to do next (install → log in → see my repositories)
- Less used features are folded under **[더 많은 기능]** (More); nothing was removed
- Login now says to press Enter; each button has a plain description
- Keyboard use (Esc, left and right arrows)
- The removal screen says extensions are not backed up
- "One-minute start" at the top of the guide, and a single way to download

</details>

<details>
<summary><b>2026-12-25: v2.0.0 dashboard window, safety fixes, documents tidied</b></summary>

- Running any of the three bat files now opens a **dashboard window**
- Removal: backs up the real settings, stops if backup or removal fails, leaves the login file out of backups, does not log out when nothing can remove `gh`
- Login state follows the active account; PRs, issues, releases and Actions let you choose the target repository
- Security: programs in the kit folder are not run; installer signature is checked
- Only essential prompts remain
- Fixed: failures with `%` or `^` in the folder name, typed text being altered, install success and failure detection
- Documents merged into the two READMEs; PDFs and development design notes removed

</details>

<details>
<summary><b>2026-06-18: 17 menus and Apache-2.0</b></summary>

- Menus grew from 15 to 17 (`[16]` Troubleshoot, `[17]` Easy start)
- Installs with the official installer when winget and Scoop are missing
- License changed from MIT to **Apache-2.0**, `NOTICE` added
- Detailed guides and PDFs added, line ending settings improved

</details>

<details>
<summary><b>2026-04-25: v1.0.0 first release</b></summary>

- `INSTALL.bat`, `RUN.bat` (15 menus), `UNINSTALL.bat`
- Korean and English README
- MIT License

</details>

---

## 23. Legal, Copyright, License, Commercial Use

*This is an explanation to help you understand, not legal advice. For important decisions read the [`LICENSE`](LICENSE) text and consult a lawyer.*

### License and copyright

- **License:** Apache License 2.0 (`Apache-2.0`). Full text: [`LICENSE`](LICENSE)
- **Copyright:** Copyright 2026 SoDam AI Studio
- **Notices:** [`NOTICE`](NOTICE)
- **Scope:** the code, documents and example screen images made for this repository. It contains no photos of people, music, video or font files.
- **Earlier version:** v1.0.0 was released under the **MIT License** (marked 2025 SoDam AI Studio). Rights of those who received that version are unchanged.
- **AI tools:** the code and documents of this kit were made with the help of AI tools. Article 2(1) of the Korean Copyright Act defines a work as a creation that expresses human thoughts or emotions. How far AI-made parts are protected can differ by country and case and **needs to be confirmed.**

### What you may do and what you must keep

| Action | Allowed |
|---|---|
| Use at home or at work (including commercially) | Yes |
| Copy, modify, fork | Yes |
| Redistribute, sell | Yes (with the conditions below) |
| Duty to publish your changed source | None |

When redistributing:

1. Include a copy of `LICENSE`.
2. Mark the files you changed.
3. Keep the original copyright, patent, trademark and attribution notices.
4. Pass along the notices in `NOTICE`.

Apache-2.0 includes a patent license from contributors, which may end if you bring a patent lawsuit over this program. Contributions sent to this repository are accepted under the same license unless stated otherwise.

### Other companies' programs and services

This kit's license applies **only to the kit**. The following have their own terms.

| Item | Terms |
|---|---|
| GitHub CLI (`gh`) | MIT License: https://github.com/cli/cli |
| winget | MIT License: https://github.com/microsoft/winget-cli |
| Scoop | Unlicense or MIT (your choice): https://github.com/ScoopInstaller/Scoop |
| Git | GPL-2.0: https://git-scm.com/about/free-and-open-source |
| GitHub service | GitHub Terms of Service: https://docs.github.com/site-policy/github-terms/github-terms-of-service |
| Windows, PowerShell, Edge | Microsoft terms |
| Chrome | Google terms |

This kit **does not include or redistribute** the programs above. It also contains no fonts, icons or third-party code libraries. The window uses fonts already on your PC. Before commercial use at a company, check the terms above too, not only the kit's license.

### Trademarks and non-affiliation

"GitHub" and "GitHub CLI" are trademarks of GitHub, Inc. "Windows", "PowerShell" and "Edge" are trademarks of Microsoft, and "Chrome" of Google. The names are used only to describe. The license gives no right to use trademarks. This kit is an **unofficial** helper.

### Personal information

The kit collects no personal information and sends none to its author; see [section 15](#15-security-and-data-flow). If you work with company accounts or customer data, check your company rules and the laws that apply (in Korea, for example, the Personal Information Protection Act).

---

## 24. Disclaimer

- This kit is provided **AS IS**, with no warranty of any kind.
- The author is not liable for damage caused by its use. You use it at your own risk.
- See Section 7 (Disclaimer of Warranty) and Section 8 (Limitation of Liability) of [`LICENSE`](LICENSE).
