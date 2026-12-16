using System;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Collections.Generic;
using System.Text.RegularExpressions;
using System.Windows.Forms;

internal static class Setup
{
    const string Project = "coop-campaign-1.5.0.15";
    const string ZipResource = "BattleBrothersCoop.SetupPayload";
    const long MaxTotal = 600L * 1024 * 1024;
    static readonly Regex Segment = new Regex(@"\A[A-Za-z0-9_][A-Za-z0-9_. -]{0,119}\z");

    static void CheckAncestors(string path)
    {
        for (var dir = new DirectoryInfo(path); dir != null; dir = dir.Parent)
            if (dir.Exists && (dir.Attributes & FileAttributes.ReparsePoint) != 0)
                throw new IOException("Setup cannot use a redirected folder.");
    }

    static string Extract(string parent)
    {
        CheckAncestors(parent);
        Directory.CreateDirectory(parent);
        string root = Path.Combine(parent, "pkg-" + Guid.NewGuid().ToString("N").Substring(0, 15));
        Directory.CreateDirectory(root);
        using (var stream = Assembly.GetExecutingAssembly().GetManifestResourceStream(ZipResource))
        {
            if (stream == null) throw new IOException("The verified co-op package is missing.");
            using (var archive = new ZipArchive(stream, ZipArchiveMode.Read, false))
            {
                var visited = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                long total = 0;
                foreach (var entry in archive.Entries)
                {
                    if (visited.Count >= 2000 || entry.Length < 0 || entry.Length > 128L * 1024 * 1024 ||
                        entry.Length > MaxTotal - total)
                        throw new IOException("The co-op package exceeds its expected size.");
                    total += entry.Length;
                    string path = root;
                    foreach (var part in entry.FullName.Split('/'))
                    {
                        if (!Segment.IsMatch(part) || part.EndsWith(".") || part.EndsWith(" "))
                            throw new IOException("Unexpected entry in the co-op package.");
                        path = Path.Combine(path, part);
                    }
                    if (!Path.GetFullPath(path).StartsWith(root + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase) ||
                        !visited.Add(path))
                        throw new IOException("Duplicate or redirected entry in the co-op package.");
                    Directory.CreateDirectory(Path.GetDirectoryName(path));
                    using (var input = entry.Open())
                    using (var output = new FileStream(path, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                    {
                        var buffer = new byte[65536];
                        long remaining = entry.Length;
                        while (remaining > 0)
                        {
                            int count = input.Read(buffer, 0, (int)Math.Min(buffer.Length, remaining));
                            if (count == 0) throw new IOException("The co-op package is incomplete.");
                            output.Write(buffer, 0, count);
                            remaining -= count;
                        }
                        if (input.ReadByte() != -1) throw new IOException("Unexpected expanded package length.");
                    }
                }
            }
        }
        return root;
    }

    static int Run(string root)
    {
        string local = Path.Combine(root, "local");
        string source = Path.Combine(local, Project);
        string build = Path.Combine(local, Project + "-build");
        string script = Path.Combine(source, "show_bbcoop_setup_qa.ps1");
        if (!File.Exists(script)) throw new IOException("Setup entry point is not in the co-op package.");
        var natives = Directory.GetDirectories(build, "native-playtest-*", SearchOption.TopDirectoryOnly);
        var recipes = Directory.GetFiles(build, "overlay-recipe-*.json", SearchOption.TopDirectoryOnly);
        if (natives.Length != 1 || recipes.Length != 1 || !Directory.Exists(Path.Combine(natives[0], "native")))
            throw new IOException("The co-op package contains no verified patch or native build.");
        string runtime = Path.Combine(root, "runtime", "pwsh.exe");
        if (!File.Exists(runtime))
        {
            runtime = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), "PowerShell", "7", "pwsh.exe");
            if (!File.Exists(runtime)) throw new IOException("This QA package requires PowerShell 7.");
        }
        var arguments = "-NoLogo -NoProfile -STA -File \"" + script + "\" -NativeDirectory \"" +
            Path.Combine(natives[0], "native") + "\" -Recipe \"" + recipes[0] + "\"";
        var info = new ProcessStartInfo(runtime, arguments);
        info.UseShellExecute = false;
        info.CreateNoWindow = true;
        info.WorkingDirectory = source;
        info.EnvironmentVariables["POWERSHELL_TELEMETRY_OPTOUT"] = "1";
        info.EnvironmentVariables["POWERSHELL_UPDATECHECK"] = "Off";
        using (var child = Process.Start(info))
        {
            if (child == null) throw new IOException("The Setup window did not start.");
            child.WaitForExit();
            return child.ExitCode;
        }
    }

    [STAThread]
    static int Main(string[] args)
    {
        try
        {
            if (args.Length == 1 && args[0] == "--verify-payload")
            {
                string beside = Path.GetDirectoryName(Assembly.GetExecutingAssembly().Location);
                string extracted = Extract(Path.Combine(Directory.GetParent(beside).FullName, "setup-verify"));
                if (!File.Exists(Path.Combine(extracted, "local", Project, "show_bbcoop_setup_qa.ps1")) ||
                    !File.Exists(Path.Combine(extracted, "runtime", "pwsh.exe")) ||
                    !Directory.Exists(Path.Combine(extracted, "runtime", "ref")))
                    throw new IOException("The portable setup payload is incomplete.");
                return 0;
            }
            if (args.Length != 0) throw new ArgumentException("Setup does not accept external arguments.");
            string userData = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            if (String.IsNullOrEmpty(userData)) throw new IOException("Local app data is unavailable.");
            return Run(Extract(Path.Combine(userData, "BBCoopSetup")));
        }
        catch (Exception problem)
        {
            if (args.Length == 1 && args[0] == "--verify-payload") return 2;
            MessageBox.Show(problem.Message, "Battle Brothers Co-op Setup", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }
}
