using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Linq;

namespace OneMoreShift {
    internal static class Operation {
        internal static readonly bool Removal = false;
        internal const string Verb = "Install";
        internal const string Action = "Installation";
        internal static long Bytes { get { return Payload.Files.Sum(f => f.Size); } }

        internal static string Perform(Profile p, bool desktop, Action<int> progress) {
            if (p.Registered()) {
                string current;
                using (var hive = p.RegistryRoot())
                using (var key = hive.OpenSubKey(Profile.RegistryPath))
                    current = key.GetValue("DisplayVersion") as string;
                if (Upgrade.Supports(current)) return Upgrade.Run(p, current, progress);
                Profile.Require(Profile.Same(current, Profile.Version),
                        "A different version is already installed. Remove it first in Windows Apps.");
                foreach (var item in Payload.Files) {
                    var existing = Profile.Child(p.Root, item.Name);
                    Profile.Require(File.Exists(existing) && new FileInfo(existing).Length == item.Size && Profile.Sha(existing) == item.Hash,
                                    "The existing installation has been modified. Nothing was overwritten.");
                }
                foreach (var link in p.Links)
                    Profile.Require(p.Shortcut(link.Key,link.Value,false), "The existing Start menu entries have been modified.");
                progress(100);
                return "This version is already installed.";
            }
            Profile.Require(!Directory.Exists(p.Root) || Directory.GetFileSystemEntries(p.Root).Length == 0,
                            "The target folder is not empty. Existing files are not overwritten.");
            return Extract(p, desktop, progress, false);
        }

        internal static string Extract(Profile p, bool desktop, Action<int> progress, bool upgrade) {
            if (desktop) Profile.Guard(p.DesktopLink);
            long bytes = Bytes;
            var volume = new DriveInfo(Path.GetPathRoot(p.Root));
            Profile.Require(volume.AvailableFreeSpace >= bytes + 32L * 1024 * 1024,
                            "There is not enough free space on the Windows drive.");
            var files = new List<string>();
            var links = new List<string>();
            bool registering = false;
            object previousSize = null;
            try {
                long done = 0;
                var buffer = new byte[256 * 1024];
                // The build appends a standard ZIP. The compiled table, never the ZIP index,
                // controls all output names, sizes and digests.
                using (var stream = File.OpenRead(Profile.Self))
                using (var archive = new ZipArchive(stream, ZipArchiveMode.Read)) {
                    Profile.Require(archive.Entries.Count == Payload.Files.Length, "Incomplete installation package.");
                    foreach (var item in Payload.Files) {
                        var entry = archive.GetEntry(item.Name.Replace('\\','/'));
                        Profile.Require(entry != null && entry.Length == item.Size, "Invalid file in package: " + item.Name);
                        string path = Profile.Child(p.Root, item.Name);
                        Directory.CreateDirectory(Path.GetDirectoryName(path));
                        Profile.Guard(path);
                        using (var input = entry.Open())
                        using (var output = new FileStream(path, FileMode.CreateNew, FileAccess.Write, FileShare.None)) {
                            files.Add(path);
                            long left = item.Size;
                            int n;
                            while ((n = input.Read(buffer, 0, buffer.Length)) > 0) {
                                left -= n;
                                Profile.Require(left >= 0, "Invalid size in installation package.");
                                output.Write(buffer, 0, n);
                                done += n;
                                progress((int)(done * 85 / bytes));
                            }
                            Profile.Require(left == 0, "The installation is incomplete.");
                        }
                        Profile.Require(item.Hash == Profile.Sha(path), "Checksum mismatch: " + item.Name);
                    }
                }
                progress(90);
                var choices = new Dictionary<string, string>(p.Links);
                if (desktop) choices.Add(p.DesktopLink, Profile.Game);
                foreach (var link in choices) {
                    var ok = p.Shortcut(link.Key, link.Value, true);
                    links.Add(link.Key);
                    Profile.Require(ok, "Shortcut could not be verified: " + link.Key);
                }
                if (upgrade) {
                    using (var hive = p.RegistryRoot())
                    using (var key = hive.OpenSubKey(Profile.RegistryPath, true)) {
                        Profile.Require(key != null && Equals(key.GetValue("DisplayVersion"), Upgrade.From),
                                        "The existing Windows registration has been modified.");
                        previousSize = key.GetValue("EstimatedSize");
                        registering = true;
                        key.SetValue("DisplayVersion", Profile.Version);
                        key.SetValue("EstimatedSize", (int)((bytes + 1023) / 1024));
                    }
                } else {
                    registering = true;
                    p.Register(bytes, desktop);
                }
                Profile.Require(p.Registered(), "Windows registration failed.");
                progress(100);
                return "The game, the guide and the uninstaller are now in the Start menu.";
            } catch {
                if (registering && !upgrade) p.Unregister();
                if (registering && upgrade) {
                    using (var hive = p.RegistryRoot())
                    using (var key = hive.OpenSubKey(Profile.RegistryPath,true)) {
                        key.SetValue("DisplayVersion", Upgrade.From);
                        if (previousSize == null) key.DeleteValue("EstimatedSize", false);
                        else key.SetValue("EstimatedSize", previousSize);
                    }
                }
                foreach (string link in links) Profile.RemoveFile(link);
                foreach (string file in files) Profile.RemoveFile(file);
                Profile.RemoveEmpty(Path.Combine(p.Root, "licenses"));
                Profile.RemoveEmpty(p.Root);
                Profile.RemoveEmpty(p.Menu);
                throw;
            }
        }
    }
}
