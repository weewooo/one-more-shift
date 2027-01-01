using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Threading;

namespace OneMoreShift {
    internal static class Proof {
        static void Check(bool success, string message) { Profile.Require(success, "VALIDATION: " + message); }

        static void Reject(Action action, string message) {
            try { action(); } catch (InvalidOperationException) { return; }
            throw new InvalidOperationException("Accepted unsafe path: " + message);
        }

        static void Fixture(string file) {
            Profile.Guard(file);
            Directory.CreateDirectory(Path.GetDirectoryName(file));
            using (var stream = new FileStream(file, FileMode.CreateNew))
            using (var writer = new StreamWriter(stream)) writer.Write("unrelated-or-saved");
        }

        static void CheckRemoval(Profile p, bool full) {
            string self = Profile.Child(p.Root, Profile.Uninstaller);
            var info = new ProcessStartInfo(self, (full ? "--verify-full " : "--verify-keep ") + p.Token) {
                UseShellExecute = false, CreateNoWindow = true, WorkingDirectory = p.User
            };
            using (var child = Process.Start(info)) {
                Check(child.WaitForExit(90000), "Timed out waiting for removal.");
                Check(child.ExitCode == 0, "Uninstaller failed, exit " + child.ExitCode);
            }
            // The finalizer waits on the image handle. Bound this filesystem notification check.
            var deadline = Stopwatch.StartNew();
            while ((File.Exists(self) || (!full && Directory.Exists(p.Root))) && deadline.ElapsedMilliseconds < 20000)
                Thread.Sleep(100);
            Check(!File.Exists(self) && !p.Registered(), "Installer residue or private registration still present.");
            Check(!File.Exists(p.DesktopLink) && !Directory.Exists(p.Menu), "Shortcut residue.");
            foreach (var item in Payload.Files) Check(!File.Exists(Profile.Child(p.Root, item.Name)), item.Name + " still present.");
            Check(!Directory.Exists(Path.Combine(p.Root, "licenses")), "License residue.");
        }

        // Use the published SFX as read-only data, never execute a previous setup.
        // Old and current installs share the same registration identity and link names.
        static void VerifyUpgrade(Profile p, string version, List<string> report) {
            Check(p.IsTest && Upgrade.Supports(version), "Invalid upgrade fixture.");
            var previous = Upgrade.Previous[version];
            string archive = Path.Combine(Environment.GetEnvironmentVariable("OMS_VERIFY_ARCHIVES"), "OMS-" + version, "OneMoreShift-Setup.exe");
            Profile.Guard(archive);
            long bytes = 0;
            using (var stream = File.OpenRead(archive))
            using (var zip = new ZipArchive(stream, ZipArchiveMode.Read)) {
                Check(zip.Entries.Count == previous.Count, "Wrong archive member count.");
                foreach (var item in Payload.Files) Profile.RemoveFile(Profile.Child(p.Root, item.Name));
                foreach (var item in previous) {
                    var entry = zip.GetEntry(item.Key.Replace('\\', '/'));
                    Check(entry != null, "Missing published member " + item.Key);
                    var path = Profile.Child(p.Root, item.Key);
                    using (var input = entry.Open())
                    using (var output = new FileStream(path, FileMode.CreateNew, FileAccess.Write))
                        input.CopyTo(output);
                    bytes += entry.Length;
                }
            }
            int size = (int)((bytes + 1023) / 1024);
            using (var hive = p.RegistryRoot())
            using (var key = hive.OpenSubKey(Profile.RegistryPath, true)) {
                key.SetValue("DisplayVersion", version);
                key.SetValue("EstimatedSize", size);
            }
            var note = Profile.Child(p.Root, "personal-note.txt");
            Fixture(note);
            var build = Profile.Child(p.Root, "BUILD.txt");
            var original = File.ReadAllBytes(build);
            File.AppendAllText(build, "modified");
            Reject(delegate { Operation.Perform(p, false, delegate(int value) { }); }, "modified previous package");
            Check(File.ReadAllText(build).EndsWith("modified"), "Changed user file overwritten.");
            File.WriteAllBytes(build, original);

            bool interrupted = false;
            try {
                Operation.Perform(p, false, delegate(int value) {
                    if (version == "0.3.4" && value < 100) return;
                    interrupted = true;
                    throw new OperationCanceledException("Synthetic interruption");
                });
            } catch (OperationCanceledException) { }
            Check(interrupted && p.Registered(), "Upgrade interruption was not handled.");
            using (var hive = p.RegistryRoot())
            using (var key = hive.OpenSubKey(Profile.RegistryPath))
                Check(Equals(key.GetValue("DisplayVersion"), version) && Equals(key.GetValue("EstimatedSize"), size),
                      "Rollback failed to restore registration.");
            foreach (var item in previous)
                Check(item.Value == Profile.Sha(Profile.Child(p.Root, item.Key)), "Rollback failed for " + item.Key);
            foreach (var item in p.Links)
                Check(p.Shortcut(item.Key, item.Value, false), "Rollback failed for " + item.Key);
            if (version == "0.4.2" || version == "0.4.3" || version == "0.4.4") {
                Upgrade.UpdateAndRestart(p, "2147483647"); // Already exited. Test profiles never launch the game.
                var changed = Profile.Child(p.Root, "BUILD.txt");
                byte[] saved = File.ReadAllBytes(changed);
                File.AppendAllText(changed, "modified");
                Reject(delegate { Upgrade.RestartVerified(p); }, "tampered restart");
                File.WriteAllBytes(changed, saved);
                Reject(delegate { Upgrade.UpdateAndRestart(p, "2147483647"); }, "same version restart");
                report.Add("PASS restart guards, registered upgrade and verified launch target without starting a game");
            } else Operation.Perform(p, false, delegate(int value) { });
            Check(File.ReadAllText(note) == "unrelated-or-saved", "Upgrade touched foreign data.");
            foreach (var item in Payload.Files)
                Check(item.Hash == Profile.Sha(Profile.Child(p.Root, item.Name)), "Upgrade from " + version + " failed for " + item.Name);
            Profile.RemoveFile(note);
            report.Add("PASS upgrade from " + version + ", " + previous.Count +
                       " published hashes, modified file refusal, rollback, private registry and foreign sentinel");
        }

        internal static void Run(Profile p) {
            Check(p.IsTest && !Directory.Exists(Path.Combine(p.User, "AppData")) &&
                  !File.Exists(Path.Combine(p.User, "Private.hiv")), "A fresh synthetic profile is required.");
            foreach (var arg in new [] { "", "0", "012", "+1", "-1", " 1", "1 ", "2147483648", "foo.exe" })
                Reject(delegate { Upgrade.WaitForGame(p, arg); }, "invalid game PID");
            using (var self = Process.GetCurrentProcess())
                Reject(delegate { Upgrade.WaitForGame(p, self.Id.ToString()); }, "foreign process");
            Reject(delegate { Profile.Guard(Path.GetPathRoot(p.User)); }, "drive root");
            Reject(delegate { Profile.Child(p.Root, @"..\other"); }, "outside package");
            string link = Path.Combine(p.User, "TestJunction");
            Check((File.GetAttributes(link) & FileAttributes.ReparsePoint) != 0, "Junction fixture absent.");
            Reject(delegate { Profile.Guard(Path.Combine(link, "settings.cfg")); }, "junction parent");

            var report = new List<string> { "One More Shift " + Profile.Version, "PASS private profile, root, traversal and junction defenses" };
            string[] fixtures = {
                "player_card.cfg", "player_card.cfg.tmp", "player_card.cfg.bak", "player_card.cfg.bak.tmp",
                "player_card.cfg.corrupt.1797779856.123",
                "arena_best.cfg", "survival.cfg", "last_patch_notes.txt",
                "account.cfg", "account.cfg.bak", "push_halls.cfg", "records_push.cfg", "records_push.cfg.bak", "records_roaming.cfg",
                "roaming_board.cfg", "renderer.cfg", "attachments.cfg.bak", "survival.cfg.bak", "graphics_ready.txt",
                "custom_course.json", "custom_course.json.bak", "custom_route.json", "custom_route.json.bak",
                "custom_route.json.bak.tmp", "custom_course.json.tmp",
                "settings.cfg", "records.cfg", "loadout.cfg", "push_board.cfg", "attachments.cfg", "attachments.cfg.tmp",
                @"shader_cache\CanvasShader\variant\42.cache", @"cache\shader.bin",
                @"logs\godot.log", @"logs\godot.2026-12-17_21-20-00.log", @"crashes\crash_42.dmp",
                @"perf\perf_2026-12-17.csv", @"perf\perf_2026-12-17_summary.txt", @"perf\genprof_42.csv",
                @"bot\latest.json", @"vulkan\pipelines.forward_plus.test_gpu.cache",
                @"shader_cache\BlitShaderRD\variant\8305c75c1294a9f00656f0f14344bb8bedcfe4e7.vulkan.cache",
                @"objectdb_snapshots\engine.snapshot"
            };
            foreach (var name in fixtures) Fixture(Profile.Child(p.Data, name));
            string neighbour = Profile.Child(Path.GetDirectoryName(p.Data), @"Other Project\settings.cfg");
            string unrelated = Profile.Child(p.Data, "personal-note.txt");
            string foreignCard = Profile.Child(p.Data, "player_card.cfg.corrupt.personal");
            Fixture(foreignCard);
            Fixture(neighbour);
            Fixture(unrelated);

            foreach (bool full in new bool[] { false, true }) {
                Operation.Perform(p, !full, delegate(int value) { });
                Check(p.Registered(), "Uninstall record missing.");
                var installed = Profile.Child(p.Root, Profile.Game);
                if (!full) VerifyUpgrade(p, "0.4.2", report);
                if (!full) VerifyUpgrade(p, "0.4.4", report);
                if (!full) VerifyUpgrade(p, "0.4.3", report);
                VerifyUpgrade(p, full ? "0.4.0" : "0.4.1", report);
                VerifyUpgrade(p, full ? "0.3.5.1" : "0.3.5.2", report);
                VerifyUpgrade(p, full ? "0.3.4.1" : "0.3.5", report);
                VerifyUpgrade(p, full ? "0.3.3" : "0.3.4", report);
                var stamp = File.GetLastWriteTimeUtc(installed);
                Operation.Perform(p, false, delegate(int value) { });
                Check(stamp == File.GetLastWriteTimeUtc(installed), "Repeat setup modified existing files.");
                using (var hive = p.RegistryRoot())
                using (var key = hive.OpenSubKey(Profile.RegistryPath))
                    Check((string)key.GetValue("DisplayVersion") == Profile.Version &&
                          (string)key.GetValue("DisplayName") == Profile.Title, "Version or title mismatch.");
                foreach (var shortcut in p.Links)
                    Check(p.Shortcut(shortcut.Key, shortcut.Value, false), "Start menu link mismatch.");
                Check(p.Shortcut(p.DesktopLink, Profile.Game, false) == !full, "Optional desktop choice ignored.");
                foreach (var item in Payload.Files)
                    Check(item.Hash == Profile.Sha(Profile.Child(p.Root, item.Name)), item.Name + " hash mismatch.");
                foreach (var name in fixtures)
                    Check(File.ReadAllText(Profile.Child(p.Data, name)) == "unrelated-or-saved", "Setup modified user data.");
                report.Add("PASS installed " + Payload.Files.Length + " file hashes, repeat setup unchanged, private registry, Start menu, desktop=" + (!full));
                report.Add("EXE SHA256 " + Profile.Sha(Profile.Child(p.Root, Profile.Game)));
                string extra = Profile.Child(p.Root, "do-not-remove.txt");
                if (full) Fixture(extra);
                CheckRemoval(p, full);
                foreach (var name in fixtures) Check(File.Exists(Profile.Child(p.Data, name)) == !full, "Save policy: " + name);
                foreach (var sentinel in new string[] { neighbour, unrelated, foreignCard })
                    Check(File.ReadAllText(sentinel) == "unrelated-or-saved", "Foreign file changed.");
                if (full) {
                    Check(File.ReadAllText(extra) == "unrelated-or-saved", "Foreign installation file changed.");
                    Profile.RemoveFile(extra);
                    Profile.RemoveFile(unrelated);
                    Profile.RemoveFile(foreignCard);
                    Profile.RemoveEmpty(p.Root);
                    Profile.RemoveEmpty(p.Data);
                    Check(!Directory.Exists(p.Data), "Known app data residue.");
                }
                Check(!Directory.Exists(p.Root), "Installation directory residue.");
                report.Add("PASS uninstall " + (full ? "complete" : "preserving saves") +
                           ", uninstaller, shortcuts, registry and " + fixtures.Length + " data-policy checks, foreign sentinels");
            }
            Profile.RemoveFile(neighbour);
            using (var output = new StreamWriter(new FileStream(Profile.Child(p.User, "Validation.txt"), FileMode.CreateNew)))
                foreach (var line in report) output.WriteLine(line);
        }
    }
}
