# GitHub CLI One-Click Kit

**Install GitHub CLI with a few clicks, and use it through a dashboard window or a menu.**
You don't need to memorize any commands — press a button or pick a number from the menu.

> This kit is an **UNOFFICIAL helper**. It is NOT affiliated with, sponsored by, or endorsed by GitHub, Inc.
> See [10. License](#10-license--copyright--trademarks--commercial-use) below.
>
> Korean docs: [README.md](README.md) · Detailed guide: [GUIDE.en.md](GUIDE.en.md) ([한국어](GUIDE.md))
>
> The window and the menus are in **Korean**. This document shows the Korean labels with English meanings.

---

## Table of contents

1. [What is this kit](#1-what-is-this-kit)
2. [Prerequisites / required software](#2-prerequisites--required-software)
3. [How to download](#3-how-to-download)
4. [Quick start — just 3 steps](#4-quick-start--just-3-steps)
5. [File locations / document locations](#5-file-locations--document-locations)
6. [What you can do (feature summary)](#6-what-you-can-do-feature-summary)
7. [Safety notes](#7-safety-notes)
8. [When something goes wrong](#8-when-something-goes-wrong)
9. [How to uninstall](#9-how-to-uninstall)
10. [License · copyright · trademarks · commercial use](#10-license--copyright--trademarks--commercial-use)
11. [Disclaimer (no warranty)](#11-disclaimer-no-warranty)

---

## 1. What is this kit

**GitHub CLI** (`gh`) is the **official program made by GitHub** that lets you work with
GitHub from your computer using commands instead of the website. Normally you have to type
English commands yourself.

This kit is a set of **3 batch files (.bat)** plus a `tools` folder that **install `gh` for you**
and let you use it through a **dashboard window** or a **black-window text menu**.

| File | When you double-click it |
|---|---|
| `INSTALL.bat` | The window opens on the **install screen** (install, or update to the latest version). |
| `RUN.bat` | The window opens on the **home screen** (login, repos, issues, search, and more). |
| `UNINSTALL.bat` | The window opens on the **uninstall screen** (backs up settings, then removes GitHub CLI). |

On a PC that cannot show the window, the same work is available in a **black window (text menu)**.

> **Important:** This kit does **NOT bundle** `gh`. When installing, it fetches `gh`
> **directly from official sources** (winget, Scoop, or the official GitHub download page).

---

## 2. Prerequisites / required software

Before installing, make sure you have:

- **Operating system:** Windows 10 (22H2 or later) or Windows 11
- **Internet connection:** needed for installing, signing in, and most features.
- **GitHub account:** if you don't have one, sign up for free at https://github.com
- **Microsoft Edge or Google Chrome:** shows the dashboard window. Edge normally comes with
  Windows 10/11. Without either, the kit works in the black window.
- **An install tool (one of these — optional):**
  - **winget** — **built into** Windows 10 22H2+ and Windows 11.
  - **Scoop** — optional. https://scoop.sh
  - You don't need either. The kit can **download the official installer (.msi) directly**.

> There is nothing to install in advance.

---

## 3. How to download

1. Get the folder (or ZIP file) that contains this kit.
2. **If you received a ZIP**, right-click it → **Extract All** first.
   (Running directly from inside a ZIP may not work.)
3. Once you see `INSTALL.bat`, `RUN.bat`, `UNINSTALL.bat`, and the `tools` folder, you're ready.

> **The whole folder must be downloaded for the window to open.** If you copy only the `.bat`
> files or delete the `tools` folder, the kit opens in the black window instead.

> If a **"Windows protected your PC" (SmartScreen)** dialog appears → click **More info → Run anyway**.
> This is a normal one-time prompt for files downloaded from the internet.

---

## 4. Quick start — just 3 steps

1. Double-click **`INSTALL.bat`** → on the install screen, press **[설치]** (Install).
   (If gh is already installed, the button reads **[업데이트]** (Update).)
   If Windows asks for permission, click **Yes**.
2. When it finishes, press **[← 처음 화면]** (Home) at the top left. (If you closed the window,
   double-click **`RUN.bat`**.)
3. Press **[이걸로 시작하기]** (Start here) → a black window opens and guides you **from login to
   your first repository**.

> **How login works:** an **8-digit code** appears in the black window (newer versions copy it
> automatically). Paste it into the browser that opens and click **Authorize**. Done.

### Using the dashboard window

- The top of the home screen shows the **gh version, signed-in account, and internet status**.
- Buttons marked **"창 안"** (in this window) show results right there. Buttons marked **"검은 창"**
  (black window) are tasks that ask questions, so the matching `RUN.bat` menu opens in a new black window.
- After signing in there, come back to the dashboard window and it checks the status again.
- **[글자 크게]** (larger text) and **[도움말]** (help) are at the top.
- **Closing the window ends the kit.** If an install or uninstall is running, it finishes first.

### Black-window mode (`--classic`)

To use the text menu without the window, open the kit folder, **type `cmd` in the address bar and
press Enter**, then run:

```bat
RUN.bat --classic
```

`INSTALL.bat --classic` and `UNINSTALL.bat --classic` work the same way. If Edge/Chrome is missing
or the window cannot be opened, the kit says why in one line and continues in the black window.

---

## 5. File locations / document locations

All files of this kit live **in one folder** (wherever you placed it).

**Executables**
- `INSTALL.bat` — install
- `RUN.bat` — use
- `UNINSTALL.bat` — uninstall
- `tools\dashboard\` — the dashboard window (used by the bat files; do not delete)

**Documents**
- `README.md` (Korean) / `README.en.md` (this document, English)
- `GUIDE.md` (detailed, Korean) / `GUIDE.en.md` (English)
- Same content as PDF: `README.pdf`, `README.en.pdf`, `GUIDE.pdf`, `GUIDE.en.pdf`
- `사용법-먼저읽기.txt` — shortest start guide (plain text, Korean)

**License / notices**
- `LICENSE` — full Apache License 2.0 text
- `NOTICE` — copyright, trademark, and non-affiliation notice

**Items that may be created automatically**
- `gh-help-log.txt` — created when you save the result in Troubleshoot.
- `gh-config-backup\` — where settings are backed up during uninstall.
- `downloads\` — created when you download release files or Actions artifacts.

---

## 6. What you can do (feature summary)

All **17 menus** of `RUN.bat` can be opened from the dashboard window. The numbers are those of the
black-window menu. (Each has more options inside; see [GUIDE.en.md](GUIDE.en.md).)

| No. | Menu | What it does | In the window |
|---|---|---|---|
| 1 | Login | Sign in/out of your GitHub account, check status, switch accounts | Black window |
| 2 | Repository | Create, clone, list, delete, fork, archive code repositories | Repository screen → black window |
| 3 | Pull Request | Create, view, merge, review code-change proposals (PRs) | List in window, actions in black window |
| 4 | Issue | Create and manage issues (tasks/bugs), comments, labels | List in window, actions in black window |
| 5 | Gist | Quickly share code snippets / notes | Black window |
| 6 | Release | Create release versions, upload/download files | List in window, actions in black window |
| 7 | Workflow/Actions | View, re-run, and inspect logs of automation runs | List in window, actions in black window |
| 8 | SSH/GPG keys | Manage keys for secure access and signing | Black window |
| 9 | Extensions | Install and manage gh extensions | Black window (advanced) |
| 10 | Config/Alias | Settings and shortcuts for frequent commands | Black window (advanced) |
| 11 | Search | Search repositories, issues, code, and more | Black window |
| 12 | Codespace | Cloud development environments | Black window |
| 13 | API call | Call the GitHub API directly (advanced) | Black window (advanced) |
| 14 | Version/Update | Check and update the gh version | Install / Update screen |
| 15 | Direct command | Type gh commands directly (advanced) | Black window (advanced) |
| 16 | **Troubleshoot** | Not working? Auto-checks internet/install/login + gives fixes | Troubleshoot screen |
| 17 | **Easy Start** | New here? Guided steps (recommended) | "이걸로 시작하기" (Start here) |

---

## 7. Safety notes

- **How deletions are confirmed**
  - Deleting a repository: you must type **`YES`**.
  - Deleting a label, Gist, release, SSH key, or GPG key: one **Y** key (N cancels).
  - Removing GitHub CLI: one press of the **[제거]** (Remove) button in the window, or one **Y** key
    in the black window.
- Before uninstalling, your settings are **always backed up automatically**. If the backup fails,
  nothing is deleted.
- **The backup leaves out login information.** Sign in again after reinstalling.
- **Backups made by an earlier version of this kit** (`gh-config-backup`) may still contain login
  information (tokens). **Do not send or upload those.** Delete them if you do not need them.
- The dashboard window works **only on your own PC** (127.0.0.1); other computers cannot connect.
- This kit does **not store your password or personal data**. Login uses GitHub's official
  process (`gh`) directly, and **everything runs on your own computer**.

---

## 8. When something goes wrong

- **If anything doesn't work** → press **[문제 해결]** (Troubleshoot) on the home screen (black window:
  `[16]`). It **auto-checks** install/internet/login status and tells you how to fix it.
- **A black window opens instead of the dashboard** → read the one-line reason in it. Check that you
  downloaded the whole folder. You can keep using the black window.
- **"gh not found"** → **restart** the terminal window or your PC.
  (Right after install, it takes a moment for the path to update.)
- **If install fails** → check that you clicked **Yes** in the Windows permission dialog and that the
  internet is connected, then try again.
- **If it looks like a network error** → check your Wi-Fi/cable. On a corporate network it may be a firewall.

For a more detailed table, see ["Troubleshooting" in GUIDE.en.md](GUIDE.en.md).

---

## 9. How to uninstall

1. Double-click **`UNINSTALL.bat`** (or press **[제거]** (Remove) on the home screen).
2. Check **what will be deleted** on the screen, then press the **[제거]** (Remove) button.
3. It backs up settings → logs out → removes gh → cleans up settings/cache, showing the result of
   each step. If Windows asks for permission, click **Yes**.

In the black window (`UNINSTALL.bat --classic`), read the notice and press **Y**; the steps are the same.

The backup goes into `gh-config-backup` inside the kit folder. Login information is not backed up.
(Backups made by an earlier version may still contain it, so do not share them.)

> The kit folder itself (.bat files and docs) stays. If you no longer need it, move the folder to the Recycle Bin.

---

## 10. License · copyright · trademarks · commercial use

- **License:** This kit is distributed under the **Apache License 2.0**. The full text is in [`LICENSE`](LICENSE).
- **Copyright:** Copyright 2026 SoDam AI Studio.
- **Commercial use:** Apache-2.0 **permits commercial use**, provided you:
  - include a copy of `LICENSE` and keep the copyright/notices when you distribute it;
  - state that you changed the files if you distribute a modified version;
  - keep the contents of the `NOTICE` file.
- **Trademarks:** "GitHub" and "GitHub CLI" are trademarks of GitHub, Inc. "Windows" is a
  trademark of Microsoft. This kit uses these names **for description only**; the license
  grants no trademark rights.
- **No affiliation:** This kit is **unofficial** and has no affiliation, sponsorship, or
  endorsement from GitHub, Inc.
- **No bundled third-party software:** This kit does not bundle or redistribute `gh`. `gh`
  is a separate product distributed by GitHub, Inc. under the **MIT License**
  (https://github.com/cli/cli).

---

## 11. Disclaimer (no warranty)

- This kit is provided **"AS IS"**, **without warranty** of any kind.
- The author is **not liable for any damages** arising from the use of this kit.
  You use it **at your own risk**.
- See Sections 7 and 8 of [`LICENSE`](LICENSE) for the full warranty disclaimer and limitation of liability.
- **Developer note:** the `.bat` files are saved as **UTF-8 (no BOM)** and rely on the
  first line `chcp 65001` to display Korean correctly. **If you re-save them as ANSI/CP949
  (e.g., in Notepad), the Korean text will break.** Always save as **UTF-8** when editing.
