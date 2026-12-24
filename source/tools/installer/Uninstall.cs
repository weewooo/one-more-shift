using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Text.RegularExpressions;

namespace OneMoreShift {
    internal static class Operation {
        internal static readonly bool Removal = true;
        internal const string Verb = "Uninstall";
        internal const string Action = "Uninstallation";
        internal static long Bytes { get { return 0; } }

        // Restrict cleanup to named application files. A user's own files inside a game
        // directory, any neighbouring project and the Godot parent folders are preserved.
        static bool GameFile(string group, string name) {
            const RegexOptions flags = RegexOptions.CultureInvariant | RegexOptions.IgnoreCase;
            string pattern;
            switch (group.ToLowerInvariant()) {
                case "":
                    pattern = @"^((player_card|account|arena_best|attachments|loadout|push_board|push_halls|records|records_push|records_roaming|" +
                              @"renderer|roaming_board|settings|survival)\.cfg((\.bak)?(\.tmp)?|(\.bak)?\.corrupt(\.[0-9]+){0,2})|" +
                              @"(last_patch_notes|graphics_ready|pending_update)\.txt|custom_(route|course)\.json(\.bak)?(\.tmp)?|godot(\.[\d_-]+)?\.log|crash[\w.-]*\.(dmp|log|txt)|pipeline_cache[\w.-]*|stuck\.png)$";
                    break;
                case "logs":
                case "crash":
                case "crashes":
                    pattern = @"^(godot|crash|onemoreshift|endlessfps)[\w. -]*\.(log|dmp|txt|log\.bak)$";
                    break;
                case "perf":
                    pattern = @"^((perf|genprof)_[\w. -]+\.csv|perf_[\w. -]+_summary\.txt)$";
                    break;
                case "objectdb_snapshots":
                    pattern = @"^[\w. -]+\.(snapshot|bin|json)$";
                    break;
                case "bot":
                    pattern = @"^(bot_[\w. -]+|latest)\.json$";
                    break;
                case "cache":
                case "shader_cache":
                case "pipeline_cache":
                case "vulkan":
                    pattern = @"^[\w. -]+\.(cache|bin|dat|spv|cache\.[\w.-]+)$";
                    break;
                default: return false;
            }
            return Regex.IsMatch(name, pattern, flags);
        }

        static void ScanData(Profile p, string dir, string group, int depth, List<string> files, List<string> dirs) {
            Profile.Require(depth < 16 && (Profile.Same(dir, p.Data) || Profile.Under(dir, p.Data)),
                            "Unexpected structure in the save data folder.");
            Profile.Guard(dir);
            if (!Directory.Exists(dir)) return;
            foreach (string file in Directory.GetFiles(dir)) {
                if (!GameFile(group, Path.GetFileName(file))) continue;
                Profile.Guard(file);
                files.Add(file);
            }
            foreach (string child in Directory.GetDirectories(dir)) {
                var next = depth == 0 ? Path.GetFileName(child).ToLowerInvariant() : group;
                if (depth == 0 && !Regex.IsMatch(next, "^(logs|crash|crashes|perf|bot|cache|shader_cache|pipeline_cache|vulkan|objectdb_snapshots)$"))
                    continue;
                if (depth > 0 && next != "shader_cache" && next != "pipeline_cache" && next != "vulkan" && next != "cache")
                    continue;
                Profile.Guard(child);
                ScanData(p, child, next, depth + 1, files, dirs);
            }
            dirs.Add(dir);
        }

        // Windows locks the executable until it exits. A fixed, reviewable script in the
        // executable removes this single image and its empty directory after the last handle
        // is closed. No mutable script on disk, command from the registry or input path.
        static Process PrepareFinalizer(Profile p) {
            string script;
            using (var data = Assembly.GetExecutingAssembly().GetManifestResourceStream("Finalize.ps1"))
            using (var reader = new StreamReader(data)) script = reader.ReadToEnd();
            Profile.Require(!script.Contains("\""), "Invalid finalization routine.");
            var shell = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.System),
                                     @"WindowsPowerShell\v1.0\powershell.exe");
            var start = new ProcessStartInfo(shell, "-NoProfile -NonInteractive -Command \"" + script + "\"") {
                CreateNoWindow = true, UseShellExecute = false, RedirectStandardInput = true,
                RedirectStandardOutput = true, RedirectStandardError = true,
                WorkingDirectory = Environment.GetFolderPath(Environment.SpecialFolder.System)
            };
            start.EnvironmentVariables["OMS_VALIDATION"] = p.Token;
            start.EnvironmentVariables["OMS_UNINSTALL_PID"] = Process.GetCurrentProcess().Id.ToString();
            start.EnvironmentVariables["OMS_UNINSTALL_HASH"] = Profile.Sha(Profile.Self);
            var child = Process.Start(start);
            try {
                var ready = child.StandardOutput.ReadLineAsync();
                bool ok = ready.Wait(20000) && ready.Result == "READY";
                if (!ok) {
                    var detail = p.IsTest && child.WaitForExit(2000) ? child.StandardError.ReadToEnd() : "";
                    throw new InvalidOperationException("Windows PowerShell could not start the final check. Nothing was removed. " + detail);
                }
                return child;
            } catch {
                child.StandardInput.Close();
                child.Dispose();
                throw;
            }
        }

        internal static string Perform(Profile p, bool complete, Action<int> progress) {
            Profile.Require(Profile.Same(Profile.Self, Profile.Child(p.Root, Profile.Uninstaller)) && p.Registered(),
                            "Please start the uninstaller from the installed version's entry.");
            var program = new List<string>();
            var saves = new List<string>();
            var dirs = new List<string>();
            if (complete) ScanData(p, p.Data, "", 0, saves, dirs);
            foreach (var item in Payload.Files) {
                var path = Profile.Child(p.Root, item.Name);
                if (!File.Exists(path)) continue;
                // Refuse to remove a changed file with the same name as a packaged file.
                if (new FileInfo(path).Length != item.Size || Profile.Sha(path) != item.Hash) continue;
                using (File.Open(path, FileMode.Open, FileAccess.Read, FileShare.None)) { }
                program.Add(path);
            }
            foreach (var file in saves)
                using (File.Open(file, FileMode.Open, FileAccess.Read, FileShare.None)) { }
            foreach (var link in p.Links) Profile.Guard(link.Key);
            Profile.Guard(p.DesktopLink);
            progress(45);
            using (var finalizer = PrepareFinalizer(p)) {
                try {
                    Profile.Require(!finalizer.HasExited, "The finalization process was terminated.");
                    p.DeleteLinks();
                    foreach (var file in program) Profile.RemoveFile(file);
                    Profile.RemoveEmpty(Path.Combine(p.Root, "licenses"));
                    progress(80);
                    foreach (var file in saves) Profile.RemoveFile(file);
                    foreach (var dir in dirs) Profile.RemoveEmpty(dir);
                    bool retained = complete && Directory.Exists(p.Data);
                    foreach (var path in Directory.GetFileSystemEntries(p.Root))
                        if (!Profile.Same(path, Profile.Self)) retained = true;
                    p.Unregister();
                    finalizer.StandardInput.WriteLine("FINISH");
                    finalizer.StandardInput.Flush();
                    progress(100);
                    if (retained) return "Modified and unrelated files are kept. Closing removes the uninstaller.";
                    return complete ? "Game data removed. Closing removes the uninstaller."
                                    : "Saves and settings are kept. Closing removes the uninstaller.";
                } finally {
                    finalizer.StandardInput.Close();
                }
            }
        }
    }
}
