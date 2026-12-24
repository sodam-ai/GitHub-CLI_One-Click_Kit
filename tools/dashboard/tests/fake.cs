// Test double for gh.exe, winget.exe and git.exe (the exe file name picks the role).
// Copied to robocopy.exe or findstr.exe in one test's Bin it stands in for a tool that fails.
// C# 5 only: it is compiled by Windows PowerShell 5.1 Add-Type. ASCII only.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;

public static class Fake
{
    static string BinDir;

    class Account
    {
        public string Host;
        public string Login;
        public string State;
        public bool Active;
    }

    public static int Main(string[] args)
    {
        string self = Assembly.GetExecutingAssembly().Location;
        BinDir = Path.GetDirectoryName(self);
        string name = Path.GetFileNameWithoutExtension(self).ToLowerInvariant();
        Console.OutputEncoding = new UTF8Encoding(false);
        // "gh [owner/repo] ..." records the GH_REPO the program was started with.
        string repo = Environment.GetEnvironmentVariable("GH_REPO");
        string tag = string.IsNullOrEmpty(repo) ? "" : " [" + repo + "]";
        Log(name + (name == "gh" ? tag : "") + " " + string.Join(" ", args));

        if (name == "gh") return Gh(args);
        if (name == "winget") return Winget(args);
        if (name == "git") return Git(args);
        if (name == "robocopy") return Code("FAKE_ROBOCOPY_EXIT");
        if (name == "findstr") return Code("FAKE_FINDSTR_EXIT");
        if (name == "net") return Code("FAKE_NET_EXIT");
        if (name == "msiexec") return Msiexec();
        if (name == "powershell") return Powershell(args);
        return 0;
    }

    // A newly installed gh lands where the installer puts it, which is not on PATH. The place is
    // derived from the folder of this fake, so it is always inside the sandbox.
    static void InstallGh()
    {
        string dir = Path.Combine(Path.Combine(Path.GetDirectoryName(BinDir), "pf"), "GitHub CLI");
        Directory.CreateDirectory(dir);
        string gh = Path.Combine(dir, "gh.exe");
        if (!File.Exists(gh)) File.Copy(Assembly.GetExecutingAssembly().Location, gh);
    }

    // 3010: installed, a restart is still needed.
    static int Msiexec()
    {
        int code = Code("FAKE_MSIEXEC_EXIT");
        if (code == 0 || code == 3010) InstallGh();
        return code;
    }

    // Stands in for the installer download and for the signature check of the downloaded file.
    static int Powershell(string[] args)
    {
        string command = string.Join(" ", args);
        // FAKE_SIGNATURE=real runs the bat's own rule; otherwise FAKE_SIGNATURE_EXIT is its answer.
        if (command.Contains("Get-AuthenticodeSignature"))
        {
            if (Environment.GetEnvironmentVariable("FAKE_SIGNATURE") != "real") return Code("FAKE_SIGNATURE_EXIT");
            return RealPowershell(args);
        }
        if (!command.Contains("-OutFile")) return 0;
        if (Flag("FAKE_DOWNLOAD_FAIL")) return 1;

        // "Downloads" MSIPATH inside the sandbox only: a copy of FAKE_MSI_FILE, or an unsigned dummy.
        try
        {
            string file = Path.GetFullPath(Environment.GetEnvironmentVariable("MSIPATH"));
            string inside = Path.GetDirectoryName(BinDir) + "\\";
            if (!file.StartsWith(inside, StringComparison.OrdinalIgnoreCase)) return 1;
            string source = Environment.GetEnvironmentVariable("FAKE_MSI_FILE");
            if (string.IsNullOrEmpty(source)) File.WriteAllText(file, "fake msi");
            else File.Copy(source, file);
            return 0;
        }
        catch (Exception e)
        {
            Console.Error.WriteLine("fake powershell: " + e.Message);
            return 1;
        }
    }

    // Only a command that reads a signature goes to Windows PowerShell: nothing that could fetch a
    // file or start a program.
    static int RealPowershell(string[] args)
    {
        List<string> quoted = new List<string>();
        foreach (string a in args)
        {
            if (a.Contains("\"") || Regex.IsMatch(a, @"Invoke-|Start-|msiexec|Net\.|-OutFile", RegexOptions.IgnoreCase))
                return 97;
            quoted.Add(a.Contains(" ") ? "\"" + a + "\"" : a);
        }
        ProcessStartInfo start = new ProcessStartInfo(
            Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe"),
            string.Join(" ", quoted.ToArray()));
        start.UseShellExecute = false;
        using (Process p = Process.Start(start))
        {
            p.WaitForExit();
            return p.ExitCode;
        }
    }

    static void Log(string line)
    {
        string path = Environment.GetEnvironmentVariable("FAKE_LOG");
        if (!string.IsNullOrEmpty(path)) File.AppendAllText(path, line + "\r\n", new UTF8Encoding(false));
    }

    static bool Flag(string name)
    {
        return Environment.GetEnvironmentVariable(name) == "1";
    }

    // An exit code from the environment; negative numbers stand for a crashed program.
    static int Code(string name)
    {
        int code;
        return int.TryParse(Environment.GetEnvironmentVariable(name), out code) ? code : 0;
    }

    static bool Has(string[] args, params string[] names)
    {
        foreach (string n in names)
            if (Array.IndexOf(args, n) >= 0) return true;
        return false;
    }

    static string Value(string[] args, params string[] names)
    {
        for (int i = 0; i < args.Length - 1; i++)
            if (Array.IndexOf(names, args[i]) >= 0) return args[i + 1];
        return null;
    }

    static string LoggedOutFile()
    {
        return Path.Combine(BinDir, "gh-loggedout.txt");
    }

    // What "auth login", "auth switch" and "auth refresh" leave behind for later calls.
    static string StateFile(string name)
    {
        return Path.Combine(BinDir, "gh-" + name + ".txt");
    }

    // FAKE_ACCOUNTS=host|login|state;... plus logged-in minus logged-out ones; the first one left
    // is active (the second after a switch). A refresh makes the active one valid again.
    static List<Account> Accounts()
    {
        List<string> gone = new List<string>();
        if (File.Exists(LoggedOutFile())) gone.AddRange(File.ReadAllLines(LoggedOutFile()));
        List<Account> list = new List<Account>();
        string spec = Environment.GetEnvironmentVariable("FAKE_ACCOUNTS") ?? "";
        if (File.Exists(StateFile("loggedin"))) spec += ";" + File.ReadAllText(StateFile("loggedin"));
        foreach (string item in spec.Split(new[] { ';' }, StringSplitOptions.RemoveEmptyEntries))
        {
            string[] f = item.Split('|');
            if (gone.Contains(f[0] + "|" + f[1])) continue;
            Account a = new Account();
            a.Host = f[0];
            a.Login = f[1];
            a.State = f.Length > 2 ? f[2] : "success";
            list.Add(a);
        }
        if (File.Exists(StateFile("switched")) && list.Count > 1)
        {
            Account first = list[0];
            list.RemoveAt(0);
            list.Add(first);
        }
        if (list.Count > 0)
        {
            list[0].Active = true;
            if (File.Exists(StateFile("refreshed"))) list[0].State = "success";
        }
        return list;
    }

    static int Gh(string[] args)
    {
        if (args.Length == 0) return 0;
        if (args[0] == "--version")
        {
            // FAKE_GH_VERSION_EXIT: a gh that is there but does not run.
            if (Code("FAKE_GH_VERSION_EXIT") != 0) return Code("FAKE_GH_VERSION_EXIT");
            Console.WriteLine("gh version 2.99.0 (fake)");
            return 0;
        }
        if (args[0] == "auth" && args.Length > 1)
        {
            if (args[1] == "status") return AuthStatus(args);
            if (args[1] == "logout") return AuthLogout(args);
            if (args[1] == "switch") File.WriteAllText(StateFile("switched"), "");
            if (args[1] == "refresh") File.WriteAllText(StateFile("refreshed"), "");
            // FAKE_LOGIN=host|login|state is the account a login adds.
            string added = Environment.GetEnvironmentVariable("FAKE_LOGIN");
            if (args[1] == "login" && !string.IsNullOrEmpty(added)) File.WriteAllText(StateFile("loggedin"), added);
            return 0;
        }
        if (args.Length > 1 && args[1] == "list") return JsonList(args[0]);
        // FAKE_FOLDER_REPO is the repository of the folder gh runs in.
        if (args[0] == "repo" && Has(args, "view") && Has(args, "nameWithOwner"))
        {
            string folder = Environment.GetEnvironmentVariable("FAKE_FOLDER_REPO");
            if (string.IsNullOrEmpty(folder)) return 1;
            Console.WriteLine(folder);
        }
        if ((args[0] == "pr" && (Has(args, "create") || Has(args, "checkout"))) || Has(args, "download"))
            Log("cwd " + Directory.GetCurrentDirectory());
        if (Has(args, "download") && Flag("FAKE_DOWNLOAD_FAIL")) return 1;
        return 0;
    }

    static int AuthStatus(string[] args)
    {
        bool old = Flag("FAKE_OLD_GH");
        if (Has(args, "--help"))
        {
            Console.WriteLine("FLAGS");
            if (!old) Console.WriteLine("  -a, --active            Display the active account only");
            Console.WriteLine("  -h, --hostname string   Check only a specific hostname's auth status");
            if (!old) Console.WriteLine("      --json fields       Output JSON with the specified fields");
            if (!old) Console.WriteLine("  -q, --jq expression     Filter JSON output using a jq expression");
            Console.WriteLine("  -t, --show-token        Display the auth token");
            return 0;
        }
        if (old)
        {
            foreach (string a in args)
            {
                if (a == "--active" || a == "-a" || a == "--json" || a == "--jq")
                {
                    Console.Error.WriteLine("unknown flag: " + a);
                    return 1;
                }
            }
        }

        List<Account> accounts = Accounts();
        if (Has(args, "--json"))
        {
            // Prints exactly the fields named inside [...] of the --jq expression, tab-separated.
            string jq = Value(args, "--jq", "-q") ?? "";
            Match m = Regex.Match(jq, @"\[(\.[a-z]+(?:\s*,\s*\.[a-z]+)*)\]");
            if (!m.Success)
            {
                Console.Error.WriteLine("fake gh: unsupported --jq " + jq);
                return 1;
            }
            foreach (Account a in accounts)
            {
                List<string> values = new List<string>();
                foreach (string field in m.Groups[1].Value.Split(','))
                {
                    string key = field.Trim().TrimStart('.');
                    if (key == "host") values.Add(a.Host);
                    else if (key == "login") values.Add(a.Login);
                    else if (key == "state") values.Add(a.State);
                    else if (key == "active") values.Add(a.Active ? "true" : "false");
                    else values.Add("");
                }
                Console.WriteLine(string.Join("\t", values.ToArray()));
            }
            return 0;
        }

        if (accounts.Count == 0)
        {
            Console.Error.WriteLine("You are not logged into any GitHub hosts. To log in, run: gh auth login");
            return 1;
        }
        bool activeOnly = Has(args, "--active", "-a");
        int code = 0;
        foreach (Account a in accounts)
        {
            if (activeOnly && !a.Active) continue;
            Console.WriteLine(a.Host);
            if (a.State == "success")
                Console.WriteLine("  Logged in to " + a.Host + " account " + a.Login + " (keyring)");
            else
            {
                Console.WriteLine("  Failed to log in to " + a.Host + " account " + a.Login + " (keyring)");
                code = 1;
            }
            Console.WriteLine("  - Active account: " + (a.Active ? "true" : "false"));
            Console.WriteLine("  - Token: gho_fake");
        }
        return code;
    }

    static int AuthLogout(string[] args)
    {
        if (Flag("FAKE_LOGOUT_FAIL"))
        {
            Console.Error.WriteLine("fake gh: logout failed");
            return 1;
        }
        if (Code("FAKE_LOGOUT_EXIT") != 0) return Code("FAKE_LOGOUT_EXIT");
        string host = Value(args, "-h", "--hostname");
        string user = Value(args, "-u", "--user");
        List<Account> matches = new List<Account>();
        foreach (Account a in Accounts())
            if ((host == null || a.Host == host) && (user == null || a.Login == user)) matches.Add(a);
        if (matches.Count == 0)
        {
            Console.Error.WriteLine("not logged in to any hosts");
            return 1;
        }
        // FAKE_LOGOUT_PICKS stands for a user answering the account prompt of an old gh.
        if (matches.Count > 1 && !(user == null && Flag("FAKE_LOGOUT_PICKS")))
        {
            Console.Error.WriteLine("unable to determine which account to log out of");
            return 1;
        }
        File.AppendAllText(LoggedOutFile(), matches[0].Host + "|" + matches[0].Login + "\r\n");
        return 0;
    }

    // FAKE_JSON_DIR: "gh pr list ..." prints pr.json as it is (raw bytes).
    static int JsonList(string what)
    {
        string dir = Environment.GetEnvironmentVariable("FAKE_JSON_DIR");
        if (string.IsNullOrEmpty(dir)) return 0;
        string file = Path.Combine(dir, what + ".json");
        if (!File.Exists(file)) return 0;
        byte[] bytes = File.ReadAllBytes(file);
        using (Stream stdout = Console.OpenStandardOutput()) stdout.Write(bytes, 0, bytes.Length);
        return 0;
    }

    static int Winget(string[] args)
    {
        if (args.Length == 0) return 0;
        if (args[0] == "--version")
        {
            Console.WriteLine("v1.9.0");
            return 0;
        }
        bool uninstall = args[0] == "uninstall";
        if (!uninstall && args[0] != "install" && args[0] != "upgrade") return 0;

        int seconds;
        if (int.TryParse(Environment.GetEnvironmentVariable("FAKE_WINGET_SLEEP"), out seconds))
            Thread.Sleep(seconds * 1000);
        Log("winget done");
        if (Flag("FAKE_WINGET_FAIL"))
        {
            Console.WriteLine("fake winget: failed");
            return 1;
        }

        // FAKE_WINGET_EXIT: a real winget return code for install and upgrade.
        if (!uninstall && Code("FAKE_WINGET_EXIT") != 0) return Code("FAKE_WINGET_EXIT");

        string gh = Path.Combine(BinDir, "gh.exe");
        if (uninstall && File.Exists(gh)) File.Move(gh, gh + ".removed");
        // FAKE_WINGET_NO_GH: the install reports success but leaves no gh behind.
        if (args[0] == "install" && !Flag("FAKE_WINGET_NO_GH")) InstallGh();
        return 0;
    }

    static int Git(string[] args)
    {
        if (args.Length > 0 && args[0] == "--version")
        {
            Console.WriteLine("git version 2.50.0 (fake)");
            return 0;
        }
        string dir = Value(args, "-C") ?? Directory.GetCurrentDirectory();
        if (Has(args, "rev-parse"))
        {
            string dot = Path.Combine(dir, ".git");
            return Directory.Exists(dot) || File.Exists(dot) ? 0 : 128;
        }
        return 0;
    }
}
