# GitHub CLI One-Click Kit — Detailed Guide (GUIDE)

This document explains **every step from install to removal in detail**, so that even people
**new to computers and IT tools** can follow along. For a short version, see [README.en.md](README.en.md).

> This kit is an **UNOFFICIAL helper**. It has no affiliation, sponsorship, or endorsement from GitHub, Inc.
> 한국어 버전: [GUIDE.md](GUIDE.md)
>
> The window and the menus are in **Korean**. This guide shows Korean labels with English meanings.

---

## Table of contents

1. [Before you begin](#1-before-you-begin)
2. [Prerequisites / required software](#2-prerequisites--required-software)
3. [How to download](#3-how-to-download)
4. [How to install (in detail)](#4-how-to-install-in-detail)
5. [How to run](#5-how-to-run)
6. [Quick start — the Easy Start wizard](#6-quick-start--the-easy-start-wizard)
7. [How to sign in](#7-how-to-sign-in)
8. [How to use — menu-by-menu](#8-how-to-use--menu-by-menu)
9. [Workflows (common flows)](#9-workflows-common-flows)
10. [Command reference (menu → actual gh command)](#10-command-reference-menu--actual-gh-command)
11. [How to uninstall](#11-how-to-uninstall)
12. [Troubleshooting](#12-troubleshooting)
13. [File locations / document locations](#13-file-locations--document-locations)
14. [FAQ](#14-faq)
15. [Developer notes](#15-developer-notes)
16. [License · copyright · trademarks · commercial use](#16-license--copyright--trademarks--commercial-use)
17. [Disclaimer (no warranty)](#17-disclaimer-no-warranty)

---

## 1. Before you begin

**GitHub** is a place to store code (program files) online and work together with others.
**GitHub CLI** (`gh`) is the **official program by GitHub** that lets you use GitHub from
your computer with **commands** instead of the website.

The catch is that using `gh` normally means **memorizing and typing English commands**.
This kit replaces that with a **dashboard window and a menu** so you only need to **press a button
or pick a number**.

The kit consists of **3 executable files** and a `tools` folder.

| File | Role | When to use |
|---|---|---|
| `INSTALL.bat` | Install | Once, at the very start |
| `RUN.bat` | Use | Every time you use GitHub |
| `UNINSTALL.bat` | Remove | When you no longer need it |

---

## 2. Prerequisites / required software

| Item | Details | Required? |
|---|---|---|
| OS | Windows 10 (22H2+) or Windows 11 | Yes |
| Internet | Needed for install, login, most features | Yes |
| GitHub account | Free signup at https://github.com | Yes |
| Edge or Chrome | Shows the dashboard window. Edge normally comes with Windows | For the window (else black window) |
| winget | Install tool built into Windows 10 22H2+/11 | Any one of the three |
| Scoop | Optional install tool (https://scoop.sh) | Any one of the three |
| (neither) | Kit downloads the official `.msi` directly | Any one of the three |

> **In short:** there is **nothing to install in advance.** With Windows, internet, and a
> GitHub account, `INSTALL.bat` does the rest.

**To check whether winget exists (optional):** open `cmd` from the Start menu and type
`winget --version`. If a version number appears, you have it. If not, the kit handles it
anyway, so don't worry.

---

## 3. How to download

1. Get the **folder or ZIP file** containing this kit.
2. **If you received a ZIP, be sure to extract it.**
   - Right-click the ZIP → **Extract All**.
   - Running directly from inside a ZIP may break some features.
3. When you see these in the extracted folder, you're ready:
   - `INSTALL.bat` · `RUN.bat` · `UNINSTALL.bat` · the `tools` folder

> **The whole folder must be downloaded for the window to open.** If you copy only the `.bat`
> files or delete the `tools` folder, the kit opens in the black window instead.

> **Tip — Unblock:** Windows may mark a ZIP downloaded from the internet as "blocked."
> Right-click the ZIP → **Properties** → check **[Unblock] → OK** before extracting to
> reduce SmartScreen prompts. (Optional.)

---

## 4. How to install (in detail)

### 4.1 The basics — just do this

1. **Double-click** `INSTALL.bat`.
2. The dashboard window opens on the **설치 · 업데이트** (Install / Update) screen.
3. Press **[설치]** (Install). If gh is already installed, the button reads **[업데이트]** (Update).
4. If a Windows permission dialog appears, click **Yes** and wait until it finishes.
   Progress and the result (success or failure, installed version) are shown in the window.
5. Press **[← 처음 화면]** (Home) and you can start using it.

> If a **"Windows protected your PC" (SmartScreen)** dialog appears → click **More info → Run anyway**.

### 4.2 Installing in the black window

This applies when you run `INSTALL.bat --classic` or the window cannot be opened. It asks no
questions and runs in this order.

| Stage | What it does |
|---|---|
| [1/5] Already-installed check | If gh exists, shows its version. Press **U within 5 seconds** to update; otherwise it just starts. |
| Internet check | If offline, only warns and continues |
| [2/5] Install-tool check | Looks for winget or Scoop |
| [3/5] Install | Installs via winget (preferred) or Scoop, or downloads the official `.msi` if neither exists |
| [4/5] Refresh PATH | Updates PATH so gh is found in the current window |
| [5/5] Verify | Prints the gh version to confirm |

On success, `RUN.bat` opens automatically. The window stays paused only when there is something you
need to read, such as a failure.

### 4.3 The Windows permission dialog

During install, Windows may show a **permission dialog (UAC)**. Click **Yes**. If you click **No**,
the install fails; just run it again.

### 4.4 A SmartScreen warning appeared

A `.bat` downloaded from the internet may trigger a protection dialog on first run. This is
**not** a danger signal — it's a **general notice for files of unverified origin**.

→ Click **More info**, then click **Run anyway**.

### 4.5 When neither winget nor Scoop exists (automatic download)

The kit downloads the **official installer (.msi)** matching your computer type (amd64/arm64) from
GitHub's official server and installs it.

- The downloaded file is run **only if its digital signature by GitHub, Inc. checks out**.
- If the download fails, you are pointed to the official download page (the black window opens it
  in your browser). Download the file whose name contains `windows_amd64.msi` and **double-click** it.
  (Official page: https://github.com/cli/cli/releases/latest )

### 4.6 Confirming the install worked

In the window you'll see **"설치·업데이트를 마쳤습니다. 지금 버전: GitHub CLI 2.x.x"** (install/update
finished, current version). In the black window you'll see a line like `gh version 2.x.x ...` and
**"설치가 확인되었습니다 [확인됨]"** (install confirmed). If it says gh was not found in the current
window, restart the terminal window or your PC.

---

## 5. How to run

### 5.1 The dashboard window

**Double-click** `RUN.bat` to open the home screen.

- The top shows the **gh version, signed-in account, and internet status**. An expired login is
  flagged. Press **[새로고침]** (Refresh) to check again.
- **"창 안"** (in this window) buttons: install/update, troubleshoot, uninstall, and viewing
  repositories / PRs / issues / releases and Actions.
- **"검은 창"** (black window) buttons: login, Gist, SSH/GPG keys, search and Codespace, advanced.
  The matching `RUN.bat` menu opens in a new black window. Pressing `0` (back) there shows the main menu.
- **Repository screen:** pick from your repositories (up to 100) or type `owner/repo` and press
  **[보기]** (View). The PR / issue / release / Actions tabs show the latest 30 items; each can be
  opened with **[브라우저에서 보기]** (view in browser). Buttons for **changing things** (create,
  merge) open a black window.
- **[글자 크게]** (larger text) and **[도움말]** (help) are at the top.
- **Closing the window ends the kit.** A running install or uninstall finishes first.
- If another window is installing or uninstalling, wait until it finishes and press again.

### 5.2 The black window (`--classic`)

Open the kit folder, **type `cmd` in the address bar and press Enter**, then type `RUN.bat --classic`.
On a PC that cannot show the window, this mode is used automatically.

1. The top shows the gh version and **login status**, with **17 menus** below.
2. Type the **number** of the feature you want and press **Enter**.
3. The result stays on screen and the menu appears again below it.
4. To quit, press **`0`**.

> If you enter an invalid number (e.g., 99), you'll see a message asking for a number from 0 to 17.

---

## 6. Quick start — the Easy Start wizard

If you're new, you don't need all 17 menus — just **[이걸로 시작하기]** (Start here; black window:
`[17]`). If gh is not installed yet, the window takes you to the install screen.

1. **[Step 1] Login check** — if you're not signed in, the browser login starts right away.
2. **[Step 2] What do you want to do?** — choose one of three:
   - `[1] Get someone's code onto my PC` (clone)
   - `[2] Create a new repository`
   - `[3] Just look around for now`
3. **Done!** From then on, use the home screen or the main menu for more features.

---

## 7. How to sign in

Most features **require login**. Use **[로그인 관리]** (Login) in the window (menu `[1]`).

**Easiest — browser login (`[1] Login` → `[1] Login - Browser`)**

1. An **8-digit code** (e.g., `ABCD-1234`) appears on screen.
2. Newer gh versions **copy it automatically**. Otherwise copy it or write it down.
3. Paste it (Ctrl+V) into the **browser that opens** (or the address shown).
4. Click **Authorize**. Login is complete.
5. Return to the dashboard window and it checks the status again.

**Other login methods**

- `[2] Login - Token`: log in with a token string created on GitHub.
  (Create a token: https://github.com/settings/tokens )
- `[3] Login - Enterprise`: enter your company GitHub server (host) to log in.
- `[4] Check status` / `[5] Logout` / `[6] View token` / `[7] Refresh token` / `[8] Switch account`
- `[6] View token` shows the token and then **clears the screen when you press any key.** Never give
  your token to anyone.

---

## 8. How to use — menu-by-menu

Each menu shows sub-items when selected. Items that need input will prompt you. The numbers are the
black-window menu numbers; the window's buttons open the same menus.

**PRs, issues, releases, and Actions (`[3]` `[4]` `[6]` `[7]`)** first set the **target repository
(`owner/repo`)**. A repository picked in the window is used as is, and `[R]` changes it.

### [1] Login
Sign in/out, check status, view/refresh token, switch accounts. (See [7. How to sign in].)

### [2] Repository
Create, clone, and manage code repositories.
- Clone, create, list my repos, view info, fork, rename, **delete (permanent, type `YES`)**,
  open in browser, my activity, archive.
- For clone/fork/rename, enter `owner/repo` (e.g., `cli/cli`) or a URL.
- Cloned repositories are saved inside the kit folder.

### [3] Pull Request
A proposal that says "let's change the code like this."
- List, create, view, checkout, **merge**, close, reopen, diff, status, mark ready, review,
  checks. Most ask for a **PR number**.
- **Create and checkout** work with files on your PC, so they ask for your **project folder path**.
  If that folder's repository differs from the chosen one, you are asked whether to continue.

### [4] Issue
Record tasks, bugs, and questions.
- List, create, view, close, reopen, edit, comment, status, pin, transfer, labels
  (list/create/**delete with Y**). Most ask for an **issue number**.

### [5] Gist
Quickly share code snippets or notes.
- My list, create (private/public), view, edit, **delete (Y)**, clone.

### [6] Release
Create distributable versions.
- List, create (enter tag, e.g. `v1.0.0`), view, download (into `downloads`), edit, **delete (Y)**.

### [7] Workflow / Actions
View GitHub automation runs.
- Run list/view/watch/re-run failed/cancel, workflow list/run, download artifacts (into
  `downloads`), view logs.

### [8] SSH / GPG keys
Manage keys for secure access (SSH) and signing (GPG).
- For each: list/add/**delete (Y, irreversible)**.

### [9] Extensions
Add-on programs that extend gh.
- List, install, upgrade, upgrade all, remove, create, browse.

### [10] Config / Alias
Settings and shortcuts for frequent commands.
- Config list/view/set (e.g., `editor`, `git_protocol`, `browser`, `pager`).
- Alias list/create/delete/import.

### [11] GitHub Search
- Search repositories / issues / PRs / code / commits. Enter a search term.

### [12] Codespace
Cloud development environments online.
- List, create, SSH, open in VS Code, stop, delete, logs.

### [13] API call (advanced)
Call the GitHub API directly (for developers).
- GET / POST requests, view your info (`/user`), rate limit (`/rate_limit`), GraphQL query.

### [14] Version / Update
- Check the installed gh version, update via winget/Scoop, detailed version info.
- In the window, use the **설치 · 업데이트** (Install / Update) screen.

### [15] Direct command (advanced)
- Type any command after `gh`. Example: `repo list --limit 10`.
- Type `back` to return to the main menu.

### [16] Troubleshoot
- Window: checks gh install/version, git install, internet, and login status per account.
  **[점검 결과를 파일로 저장]** (save result) creates `gh-help-log.txt`. No token is written.
- Black window: checks gh install, internet, login, and current folder, then asks `y/N` whether to save.

### [17] Easy Start
- Step-by-step guide for new users. (See [6. Quick start].)

---

## 9. Workflows (common flows)

**A. Total beginner — from install to your first repo**
1. Double-click `INSTALL.bat` → **[설치]** (Install)
2. **[← 처음 화면]** (Home) → **[이걸로 시작하기]** (Start here)
3. Log in → `[2] Create a new repository` → follow the prompts

**B. Get someone's project**
1. `RUN.bat` → **[저장소]** (Repository) → **[저장소 작업 (만들기 · 복제)]** → in the black window, `[1] Clone`
2. Enter `owner/repo` or URL → download to your PC

**C. Track tasks/bugs with issues**
1. `RUN.bat` → **[이슈]** (Issues) → pick a repository → **[이슈 작업 (만들기 · 닫기)]**
2. In the black window, `[2] Create issue` → follow prompts for title/body

**D. Handle pull requests (PRs)**
1. `RUN.bat` → **[풀 리퀘스트]** (Pull requests) → pick a repository to see the list
2. To change one, **[풀 리퀘스트 작업 (만들기 · 병합)]** → `[3] View` (number) → `[5] Merge` if needed

**E. When something doesn't work**
1. **[문제 해결]** (Troubleshoot) for the auto-check → follow the Korean guidance

---

## 10. Command reference (menu → actual gh command)

Selecting a menu runs the `gh` command below. (You can also type these in `[15] Direct command`.)

| Menu | Action | Actual command |
|---|---|---|
| Login | Browser login | `gh auth login -h github.com -p https -w` (adds `--clipboard` if supported) |
| Login | Status / logout | `gh auth status` / `gh auth logout` |
| Repository | Clone / create | `gh repo clone <owner/repo>` / `gh repo create` |
| Repository | List / view | `gh repo list --limit 30` / `gh repo view` |
| Repository | Fork / archive / delete | `gh repo fork` / `gh repo archive` / `gh repo delete --yes` |
| PR | List / create / view | `gh pr list` / `gh pr create` / `gh pr view <num>` |
| PR | Merge / checkout / diff | `gh pr merge <num>` / `gh pr checkout <num>` / `gh pr diff <num>` |
| Issue | List / create / view | `gh issue list` / `gh issue create` / `gh issue view <num>` |
| Issue | Comment / labels | `gh issue comment <num> --body "..."` / `gh label list` |
| Gist | Create (public) / list | `gh gist create <file> --public` / `gh gist list` |
| Release | Create / list | `gh release create <tag>` / `gh release list` |
| Workflow | Run list / logs | `gh run list` / `gh run view <ID> --log` |
| SSH/GPG | List / add | `gh ssh-key list` / `gh ssh-key add <file>` |
| Extensions | List / install | `gh extension list` / `gh extension install <owner/name>` |
| Config | List / set | `gh config list` / `gh config set <key> <value>` |
| Search | Repos / code | `gh search repos "<term>"` / `gh search code "<term>"` |
| Codespace | List / create | `gh codespace list` / `gh codespace create` |
| API | Your info / call | `gh api /user` / `gh api <path>` |
| Version | Check | `gh --version` |

> Commands in the PR, issue, release, and workflow menus run against the target repository set above.
> For all commands, type `help` in `[15] Direct command`, or see the official manual
> (https://cli.github.com/manual).

---

## 11. How to uninstall

**Dashboard window**

1. **Double-click** `UNINSTALL.bat` (or press **[제거]** (Remove) on the home screen).
2. Check what will be deleted (logout, the program, the list of settings folders).
3. Press the **[제거]** (Remove) button. If a Windows permission dialog appears, click **Yes**.
4. It backs up settings → logs out all accounts → removes gh (winget/Scoop) → deletes settings and
   cache, showing success or failure for each step.

**Black window (`UNINSTALL.bat --classic`)**

Read the notice and press **Y**; the steps are the same. **N** cancels.

**Good to know**

- Settings are **always backed up** into the `gh-config-backup` folder inside the kit folder before
  anything is deleted. **If the backup fails, nothing is deleted.**
- **The backup leaves out login information** (`hosts.yml` is excluded). Sign in again after reinstalling.
- **Backups made by an earlier version of this kit** may still contain login information (tokens).
  **Do not send or upload them.** Delete them if you do not need them. If you are worried, revoke
  GitHub CLI at https://github.com/settings/applications
- If removing gh fails (for example, you clicked "No"), settings are not deleted. Just try again.
- A settings folder you set yourself (such as `GH_CONFIG_DIR`) is not deleted; its location is shown.

> After removal, the kit folder (.bat files and docs) remains. If you no longer need it, move
> the folder to the Recycle Bin. You may keep or delete the `gh-config-backup` folder.

---

## 12. Troubleshooting

**Try first:** **[문제 해결]** (Troubleshoot) on the home screen (black window: `[16]`) — auto-check +
Korean guidance.

| Symptom | Likely cause | Fix |
|---|---|---|
| A black window opens instead of the dashboard | No `tools` folder, no Edge/Chrome, etc. (one-line reason shown) | Download the whole folder again. The black window also works |
| The window says the connection was lost | The dashboard ended | Close the window and double-click the bat file again |
| gh not found | PATH not updated right after install | Restart terminal/PC |
| Install fails | Clicked "No" on the permission dialog, or internet trouble | Run again, click Yes, check the internet |
| No winget/scoop | No install tool present | The kit downloads the official `.msi` by itself; if that fails, use the official page |
| English error appears | Internet down / firewall | Check Wi-Fi/cable; on a corporate network check the firewall |
| Korean text is garbled | File saved as ANSI/CP949 | Use the original file (keep UTF-8 when editing) |
| SmartScreen warning | File from the internet | More info → Run anyway |
| Login won't finish | Code not pasted / browser didn't open | Paste the 8-digit code in the browser and Authorize |
| Most features blocked | Not logged in | Log in via **[로그인 관리]** (Login) |

**When asking for help:** in Troubleshoot, save the result to `gh-help-log.txt` and
share it — it makes diagnosis faster.

---

## 13. File locations / document locations

All files of this kit live **in the same folder**.

```
(kit folder)
├─ INSTALL.bat            install
├─ RUN.bat                use (17 menus)
├─ UNINSTALL.bat          uninstall
├─ tools\dashboard\       dashboard window (do not delete)
├─ README.md / README.en.md      short guide (KO / EN)
├─ GUIDE.md / GUIDE.en.md         detailed guide (KO / EN, this doc)
├─ README.pdf / README.en.pdf     same content as PDF
├─ GUIDE.pdf / GUIDE.en.pdf        same content as PDF
├─ 사용법-먼저읽기.txt    shortest start guide (plain text, KO)
├─ LICENSE                full Apache License 2.0
└─ NOTICE                 copyright / trademark / non-affiliation
```

Items that may be created: `gh-help-log.txt` (troubleshoot save), `gh-config-backup\` (uninstall
backup), `downloads\` (release and Actions downloads).

---

## 14. FAQ

**Q. Is it free?**
A. The kit and GitHub CLI are free. A GitHub account is free by default too.

**Q. Do I really need the internet?**
A. Yes. Install, login, search, repository actions, and almost everything use the internet.

**Q. Is it safe? Could my password leak?**
A. Login uses GitHub's **official** process (`gh`); the kit does not store your password.
Everything runs **on your own computer**.

**Q. Is the dashboard window exposed to the internet?**
A. No. It works only inside your PC (127.0.0.1). Closing the window ends it.

**Q. I'm worried I'll delete a repository by accident.**
A. Deleting a repository requires you to type **`YES`**. A button press in the window alone never
deletes, merges, or creates anything in a repository. Deleting a label, Gist, release, or SSH/GPG key
asks for one **Y** key.

**Q. Does it work on macOS / Linux?**
A. The `.bat` files in this kit are **Windows-only**.

---

## 15. Developer notes

- **Encoding:** the `.bat` files display Korean via **UTF-8 (no BOM)** + the first line
  `chcp 65001`. **Re-saving as ANSI/CP949 (e.g., in Notepad) breaks all Korean.** Always
  save as **UTF-8** when editing. The shipped `.ps1` files are ASCII only.
- **Structure:** the menus are standard batch scripts built from labels (`:MENU`) and `goto`. The
  dashboard lives in `tools\dashboard\` (`open.bat`, `dash_server.ps1`, `kit_lib.ps1`,
  `dashboard.html`). Install and uninstall exist once, in the bats; the window runs them with `--gui`.
- **Arguments:** `--classic` (black window), `RUN.bat --menu N` (open that menu directly).
- **Install fallback:** winget → Scoop → official `.msi` (PowerShell download, signature check).
- **Tests:** `tools\dashboard\tests\run-tests.ps1` (isolated sandbox with fake `gh`/`winget`).

---

## 16. License · copyright · trademarks · commercial use

- **License:** **Apache License 2.0** (full text = [`LICENSE`](LICENSE)).
- **Copyright:** Copyright 2026 SoDam AI Studio.
- **Commercial use:** **Permitted.** When redistributing, you must ① include a copy of
  `LICENSE`, ② state changes if modified, and ③ keep the `NOTICE` notices.
- **Trademarks:** "GitHub" and "GitHub CLI" are trademarks of GitHub, Inc.; "Windows" is a
  trademark of Microsoft. Used for description only; the license grants no trademark rights.
- **No affiliation:** an unofficial helper with no affiliation/sponsorship/endorsement from GitHub, Inc.
- **Third-party software:** `gh` is not bundled; it is a separate product by GitHub, Inc.
  under the **MIT License** (https://github.com/cli/cli).

---

## 17. Disclaimer (no warranty)

- This kit is provided **"AS IS"** with **no warranty** of any kind.
- The author is **not liable for any damages** from its use. You use it **at your own risk**.
- See Sections 7 (warranty disclaimer) and 8 (limitation of liability) of [`LICENSE`](LICENSE).
