using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using Microsoft.Win32;
using Microsoft.Win32.SafeHandles;

[assembly: AssemblyCompany("One More Shift")]
[assembly: AssemblyProduct("One More Shift")]
[assembly: AssemblyVersion("0.3.5.2")]
[assembly: AssemblyFileVersion("0.3.5.2")]
[assembly: AssemblyInformationalVersion("0.3.5.2")]
#if REMOVE
[assembly: AssemblyTitle("Uninstall One More Shift")]
[assembly: AssemblyDescription("Uninstall One More Shift")]
#else
[assembly: AssemblyTitle("One More Shift Setup")]
[assembly: AssemblyDescription("One More Shift Setup")]
#endif

namespace OneMoreShift {
    internal sealed class Entry {
        internal readonly string Name, Hash;
        internal readonly long Size;
        internal Entry(string name, string hash, long size) { Name = name; Hash = hash; Size = size; }
    }

    // Only the known folders for the current Windows profile are used. The validation mode
    // accepts a GUID, never a path, and substitutes a private user root and registry hive.
    internal sealed class Profile {
        internal const string Title = "One More Shift";
        internal const string Version = "0.3.5.2";
        internal const string Game = "OneMoreShift.exe";
        internal const string Uninstaller = "OneMoreShift-Uninstall.exe";
        internal const string RegistryPath = @"Software\Microsoft\Windows\CurrentVersion\Uninstall\OneMoreShift";
        const string Identity = "65d05031-057a-48b6-9202-1160004e8359";
        internal readonly string User, Root, Programs, Menu, Desktop, Data, Token;
        internal readonly Dictionary<string,string> Links = new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase);
        internal readonly Dictionary<string,string> LegacyLinks = new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase);
        internal readonly string DesktopLink;
        internal static string Self { get { return Assembly.GetExecutingAssembly().Location; } }
        internal bool IsTest { get { return Token.Length != 0; } }

        internal Profile(string token) {
            Token = token;
            if (IsTest) {
                Guid parsed;
                Require(Guid.TryParseExact(token, "N", out parsed) && token == parsed.ToString("N"),
                    "Invalid test profile identifier.");
                User = Path.GetFullPath(Path.Combine(Path.GetTempPath(), "OneMoreShift-Validation-" + token));
                Require(Directory.Exists(User), "The test profile is missing.");
            } else {
                User = Known(Environment.SpecialFolder.UserProfile);
            }
            Guard(User);
            var local = Path.Combine(User, @"AppData\Local");
            var roaming = Path.Combine(User, @"AppData\Roaming");
            if (!IsTest) {
                Require(Same(local, Known(Environment.SpecialFolder.LocalApplicationData)) &&
                        Same(roaming, Known(Environment.SpecialFolder.ApplicationData)),
                        "Redirected AppData folders are not changed for security reasons.");
            }
            Root = Path.Combine(local, @"Programs\One More Shift");
            Data = Path.Combine(roaming, @"Godot\app_userdata\Endless FPS");
            Programs = IsTest ? Path.Combine(roaming, @"Microsoft\Windows\Start Menu\Programs")
                              : Known(Environment.SpecialFolder.Programs);
            Desktop = IsTest ? Path.Combine(User, "Desktop") : Known(Environment.SpecialFolder.DesktopDirectory);
            Menu = Path.Combine(Programs, Title);
            DesktopLink = Path.Combine(Desktop, Title + ".lnk");
            Require(Under(Programs, roaming) && Under(Desktop, User), "Unsupported Windows profile path.");
            Guard(Root);
            Guard(Menu);
            Links.Add(Path.Combine(Menu, Title + ".lnk"), Game);
            Links.Add(Path.Combine(Menu, "Uninstall " + Title + ".lnk"), Uninstaller);
            Links.Add(Path.Combine(Menu, "Game Guide.lnk"), "GUIDE.txt");
            Links.Add(Path.Combine(Menu, "Licenses.lnk"), "licenses");
            // Names created by 0.3.1 and 0.3.2, checked and replaced during an upgrade.
            LegacyLinks.Add(Path.Combine(Menu, Title + ".lnk"), Game);
            LegacyLinks.Add(Path.Combine(Menu, Title + " entfernen.lnk"), Uninstaller);
            LegacyLinks.Add(Path.Combine(Menu, "Spielanleitung.lnk"), "ANLEITUNG.txt");
            LegacyLinks.Add(Path.Combine(Menu, "Lizenzen.lnk"), "licenses");
        }

        static string Known(Environment.SpecialFolder kind) {
            var path = Environment.GetFolderPath(kind, Environment.SpecialFolderOption.DoNotVerify);
            Require(!String.IsNullOrEmpty(path) && Path.IsPathRooted(path), "Windows profile path is missing.");
            return Path.GetFullPath(path);
        }
        internal static void Require(bool ok, string error) {
            if (!ok) throw new InvalidOperationException(error);
        }
        internal static bool Same(string a, string b) {
            return String.Equals(a, b, StringComparison.OrdinalIgnoreCase);
        }
        internal static bool Under(string path, string parent) {
            return Path.GetFullPath(path).StartsWith(Path.GetFullPath(parent) + Path.DirectorySeparatorChar,
                                                      StringComparison.OrdinalIgnoreCase);
        }
        // Reject junctions, symbolic links and mount points even on a parent of the target.
        // GetAttributes also catches broken links that File.Exists would silently skip.
        internal static void Guard(string path) {
            string full = Path.GetFullPath(path);
            string volume = Path.GetPathRoot(full);
            Require(Same(path, full) && volume.Length == 3 && volume[1] == ':' && full.Length > volume.Length &&
                    full.IndexOf(':', 2) < 0 && !full.EndsWith(".") && !full.EndsWith(" "),
                    "Not a safe local path: " + path);
            for (var p = full; p != null && p.Length > volume.Length; p = Path.GetDirectoryName(p)) {
                try {
                    Require((File.GetAttributes(p) & FileAttributes.ReparsePoint) == 0,
                            "Linked folders or files are left untouched: " + p);
                } catch (FileNotFoundException) {
                } catch (DirectoryNotFoundException) { }
            }
        }
        internal static string Child(string parent, string name) {
            string path = Path.Combine(parent, name);
            Require(Under(path, parent), "File outside the target folder.");
            Guard(path);
            return path;
        }
        internal static string Sha(string path) {
            Guard(path);
            using (var stream = File.OpenRead(path))
            using (var hash = SHA256.Create())
                return BitConverter.ToString(hash.ComputeHash(stream)).Replace("-", "");
        }
        internal static void RemoveEmpty(string path) {
            Guard(path);
            if (Directory.Exists(path) && Directory.GetFileSystemEntries(path).Length == 0)
                Directory.Delete(path, false);
        }
        internal static void RemoveFile(string path) {
            Guard(path);
            if (File.Exists(path)) File.Delete(path);
        }

        [DllImport("advapi32.dll", CharSet = CharSet.Unicode)]
        static extern int RegLoadAppKey(string file, out SafeRegistryHandle result, int access, int options, int reserved);
        internal RegistryKey RegistryRoot() {
            if (!IsTest) return RegistryKey.OpenBaseKey(RegistryHive.CurrentUser, RegistryView.Registry64);
            SafeRegistryHandle handle;
            int error = RegLoadAppKey(Child(User, "Private.hiv"), out handle, 0x2001F, 0, 0);
            if (error != 0) throw new Win32Exception(error);
            return RegistryKey.FromHandle(handle);
        }
        string Command { get { return "\"" + Path.Combine(Root, Uninstaller) + "\""; } }
        internal bool Registered() {
            using (var hive = RegistryRoot())
            using (var key = hive.OpenSubKey(RegistryPath)) {
                if (key == null) return false;
                Require(Same(key.GetValue("InstallLocation") as string, Root) &&
                        Same(key.GetValue("UninstallString") as string, Command) &&
                        Same(key.GetValue("PackageIdentity") as string, Identity),
                        "The existing Windows entry belongs to a different installation.");
                return true;
            }
        }
        [DllImport("shell32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
        static extern void SHChangeNotify(int change, uint flags, string path, IntPtr unused);

        internal void Register(long bytes, bool desktop) {
            Require(!Registered(), "This version is already registered.");
            using (var hive = RegistryRoot())
            using (var key = hive.CreateSubKey(RegistryPath)) {
                key.SetValue("PackageIdentity", Identity);
                key.SetValue("InstallLocation", Root);
                key.SetValue("UninstallString", Command);
                key.SetValue("DisplayName", Title);
                key.SetValue("DisplayVersion", Version);
                key.SetValue("DisplayIcon", Path.Combine(Root, "OneMoreShift.ico") + ",0");
                key.SetValue("Publisher", Title);
                key.SetValue("InstallDate", DateTime.Now.ToString("yyyyMMdd"));
                key.SetValue("EstimatedSize", (int)((bytes + 1023) / 1024));
                key.SetValue("DesktopShortcut", desktop ? 1 : 0);
                key.SetValue("NoModify", 1);
                key.SetValue("NoRepair", 1);
            }
        }
        internal void Unregister() {
            if (!Registered()) return;
            using (var hive = RegistryRoot()) hive.DeleteSubKey(RegistryPath, false);
        }

        // Resolve an existing .lnk before removal. Preserve replacements and user-created links.
        internal bool Shortcut(string path, string file, bool create, bool oldLink = false) {
            Guard(path);
            string target = Child(Root, file);
            if (create) {
                Require(!File.Exists(path) && !Directory.Exists(path), "Shortcut already exists: " + path);
                Directory.CreateDirectory(Path.GetDirectoryName(path));
            } else if (!File.Exists(path)) return false;
            dynamic shell = null, link = null;
            try {
                shell = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell", true));
                link = shell.CreateShortcut(path);
                if (create) {
                    link.TargetPath = target;
                    link.WorkingDirectory = Root;
                    link.Description = Path.GetFileNameWithoutExtension(path);
                    if (file == Game || file == Uninstaller)
                        link.IconLocation = Path.Combine(Root, "OneMoreShift.ico") + ",0";
                    link.Save();
                    if (file == Game) {
                        try { Require(Taskbar.Match(path, true), "The taskbar ID could not be saved."); }
                        catch { RemoveFile(path); throw; }
                    }
                    if (!IsTest) {
                        SHChangeNotify(2, 5, path, IntPtr.Zero); // SHCNE_CREATE, SHCNF_PATHW
                        if (file == Game) {
                            SHChangeNotify(0x2000, 5, target, IntPtr.Zero);
                            SHChangeNotify(0x2000, 5, path, IntPtr.Zero);
                        }
                    }
                }
                if (file == Game || file == Uninstaller) {
                    string icon = (string)link.IconLocation;
                    int cut = icon.LastIndexOf(',');
                    if (cut < 1 || icon.Substring(cut + 1).Trim() != "0" ||
                        !Same(icon.Substring(0,cut).Trim(' ', '"'), Path.Combine(Root, "OneMoreShift.ico"))) return false;
                }
                if (file == Game && !oldLink && !Taskbar.Match(path, false)) return false;
                return Same((string)link.TargetPath, target) && String.IsNullOrEmpty((string)link.Arguments);
            } finally {
                if (link != null) Marshal.FinalReleaseComObject(link);
                if (shell != null) Marshal.FinalReleaseComObject(shell);
            }
        }
        internal void DeleteLinks() {
            foreach (var link in Links)
                if (Shortcut(link.Key, link.Value, false)) RemoveFile(link.Key);
            using (var hive = RegistryRoot())
            using (var key = hive.OpenSubKey(RegistryPath)) {
                if (key != null && Equals(key.GetValue("DesktopShortcut"), 1) && Shortcut(DesktopLink, Game, false))
                    RemoveFile(DesktopLink);
            }
            RemoveEmpty(Menu);
        }
    }
}
