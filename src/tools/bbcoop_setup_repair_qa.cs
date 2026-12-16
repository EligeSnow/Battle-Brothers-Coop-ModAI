using System;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Security.Cryptography;
using System.Text.RegularExpressions;
using System.Windows.Forms;

internal static class Repair
{
    const string Pin = "D654A4B483453F5DDE56C8529100387E3996023DCE1C4B414156FDC0CC44B734";

    static string Hash(Stream stream)
    {
        using (var sha = SHA256.Create())
            return BitConverter.ToString(sha.ComputeHash(stream)).Replace("-", "");
    }

    static void CheckAncestors(string path)
    {
        for (var dir = new DirectoryInfo(path); dir != null; dir = dir.Parent)
            if (dir.Exists && (dir.Attributes & FileAttributes.ReparsePoint) != 0)
                throw new IOException("Redirected co-op folders are not supported.");
    }

    static string FindRuntime()
    {
        string local = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
        string linkPath = Path.Combine(local, "Battle Brothers Co-op", "Battle Brothers - Co-op.lnk");
        CheckAncestors(Path.GetDirectoryName(linkPath));
        if (!File.Exists(linkPath) || (File.GetAttributes(linkPath) & FileAttributes.ReparsePoint) != 0)
            throw new IOException("�� ������ ��� ������⨢�, ᮧ����� Setup.");
        var shell = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"));
        var shortcut = shell.GetType().InvokeMember("CreateShortcut", BindingFlags.InvokeMethod, null, shell, new object[] { linkPath });
        var target = (string)shortcut.GetType().InvokeMember("TargetPath", BindingFlags.GetProperty, null, shortcut, null);
        string runtime = Path.GetDirectoryName(Path.GetFullPath(target));
        string allowed = Path.Combine(local, "BBCoopSetup") + Path.DirectorySeparatorChar;
        if (!runtime.StartsWith(allowed, StringComparison.OrdinalIgnoreCase) ||
            !Regex.IsMatch(runtime.Substring(allowed.Length), @"\Apkg-[a-f0-9]{15}\\runtime\z") ||
            !target.Equals(Path.Combine(runtime, "pwsh.exe"), StringComparison.OrdinalIgnoreCase))
            throw new IOException("��� �� 㪠�뢠�� �� �஢�७�� ��७�ᨬ� PowerShell.");
        CheckAncestors(runtime);
        if ((File.GetAttributes(target) & FileAttributes.ReparsePoint) != 0)
            throw new IOException("Redirected runtime is not supported.");
        using (var file = File.OpenRead(target))
            if (!Hash(file).Equals(Pin, StringComparison.Ordinal))
                throw new IOException("�� ����� 䠩�� Setup �� ���室�� ��� ��ࠢ�����.");
        return runtime;
    }

    static bool Apply(string runtime)
    {
        string dest = Path.Combine(runtime, "ref");
        CheckAncestors(runtime);
        string stage = Path.Combine(runtime, ".ref-" + Guid.NewGuid().ToString("N").Substring(0, 10));
        bool already = Directory.Exists(dest);
        if (already) CheckAncestors(dest);
        using (var resource = Assembly.GetExecutingAssembly().GetManifestResourceStream("BBCoop.PowerShellRef"))
        using (var archive = new ZipArchive(resource, ZipArchiveMode.Read))
        {
            if (archive.Entries.Count != 167) throw new IOException("Unexpected reference assembly inventory.");
            if (!already) Directory.CreateDirectory(stage);
            long remaining = 7L * 1024 * 1024;
            foreach (var e in archive.Entries)
            {
                if (!Regex.IsMatch(e.FullName, @"\A[A-Za-z0-9_.-]+\.dll\z") ||
                    e.Length <= 0 || e.Length > remaining)
                    throw new IOException("Unexpected reference assembly.");
                remaining -= e.Length;
                using (var stream = e.Open())
                {
                    if (already)
                    {
                        string current = Path.Combine(dest, e.FullName);
                        if ((File.GetAttributes(current) & FileAttributes.ReparsePoint) != 0)
                            throw new IOException("Redirected reference assembly is not supported.");
                        using (var file = File.OpenRead(current))
                            if (!Hash(stream).Equals(Hash(file), StringComparison.Ordinal))
                                throw new IOException("����� ��������⮢ 㦥 ����, �� �⫨砥���. ��祣� �� ��������.");
                    }
                    else
                    {
                        using (var output = new FileStream(Path.Combine(stage, e.FullName), FileMode.CreateNew, FileAccess.Write, FileShare.None))
                            stream.CopyTo(output);
                    }
                }
            }
        }
        if (!already) Directory.Move(stage, dest);
        return !already;
    }

    [STAThread]
    static int Main(string[] args)
    {
        bool silent = args.Length == 1 && args[0] == "--quiet";
        try
        {
            if (args.Length != 0 && !silent) throw new ArgumentException("Unexpected arguments.");
            bool applied = Apply(FindRuntime());
            if (!silent) MessageBox.Show(applied ? "��ࠢ����� ��⠭������. ���ன � ������ ��ன ��� Battle Brothers - Co-op." :
                "��ࠢ����� 㦥 ��⠭������. ��ன ��� Battle Brothers - Co-op.", "Battle Brothers Co-op", MessageBoxButtons.OK, MessageBoxIcon.Information);
            return 0;
        }
        catch (Exception ex)
        {
            if (!silent) MessageBox.Show(ex.Message, "Battle Brothers Co-op", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }
}