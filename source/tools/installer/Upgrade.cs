using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;

namespace OneMoreShift {
    internal static class Upgrade {
        // These manifests describe only the published 0.3.1 and 0.3.2 packages. They do
        // not trust a manifest from the old installation or any external input.
        static Dictionary<string,string> Package(string build, string uninstall, string game) {
            var files = new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase) {
            { @"ANLEITUNG.txt", "2E436DFC1B6FC50D56FD7CE71946E85E2A531286ACD8318786D39C7D74943FB9" },
            { @"KNOWN_ISSUES.txt", "391CAB64AF0A74D202E8D8E8154348BD84A2EE6D13C8201C82B26A82FC75598E" },
            { @"OneMoreShift.ico", "413331C0887944A174C5A90CE176B12FB57AB47E3843957B8E8FADEE13DF6A98" },
            { @"licenses\ASSET_LICENSES.md", "26EFDA64496DBB013ABB15B1CF72E4A8A7EEA6F7C4904FE1A3B3F1D7F740188B" },
            { @"licenses\credits.json", "74529C51C5A6DCA47D005E277E6FAC34CBF81AC76385F5880DB0C1DC96E5A78C" },
            { @"licenses\Godot-COPYRIGHT.txt", "6ACD88CFABBCDCA0E435CB90B2F90145E06BDD84231B63A420A9EE3585F1A07A" },
            { @"licenses\Godot-LICENSE.txt", "B0435E3B3E4E55238F05F4B306F30524A1B2E20147810D436EAA554FA6855C80" },
            { @"licenses\OFL_Barlow.txt", "B4CC842153E834885F3F9385CE26DE4E1213D3FFBE473A6C0519E5522A8E3608" },
            };
            files.Add(@"BUILD.txt", build);
            files.Add(@"OneMoreShift-Uninstall.exe", uninstall);
            files.Add(@"OneMoreShift.exe", game);
            return files;
        }
        static readonly Dictionary<string,Dictionary<string,string>> Previous = new Dictionary<string,Dictionary<string,string>> {
            { "0.3.1", Package("3D6BFDE8DB7F7D94C2EE621597A999FBCAB163C8D0812461B1BC15578EED62D7",
                               "8C74E9828213CFC39E9D27BB896660EA00A68F87C513317ECD8B816ECC1A79BE",
                               "10721198AEEFE6B1310285A784F5951DE5007933B14B159A9032B1EE961EBEBC") },
            { "0.3.2", Package("864AA1621792C1B2AEC4CC1171FAA2A2AA69D4AC6F09E9DC16C8FCCC12A1D0CA",
                               "FA5F87D5FB53E9FFE72373FE4C9CE91EAF0954F3AE8F2CA2552E1CB5A6952115",
                               "0B8298C7E18F10D4492E6CC175CB2755ABD255069D0CB23FB4947272E89E0C82") },
        };
        // Version being replaced by the running upgrade; used to verify and roll back the registry entry.
        internal static string From;
        internal static bool Supports(string version) { return version != null && Previous.ContainsKey(version); }

        internal static string Run(Profile p, string from, Action<int> progress) {
            From = from;
            bool desktop;
            using (var hive = p.RegistryRoot())
            using (var key = hive.OpenSubKey(Profile.RegistryPath))
                desktop = Equals(key.GetValue("DesktopShortcut"), 1);
            var expected = p.IsTest ? Payload.Files.ToDictionary(f => f.Name, f => f.Hash) : Previous[from];
            var files = new List<string>();
            foreach (var item in expected) {
                var path = Profile.Child(p.Root, item.Key);
                Profile.Require(File.Exists(path) && Profile.Sha(path) == item.Value,
                    "The existing installation has been modified. Nothing was overwritten.");
                files.Add(path);
            }
            // Earlier packages created German Start menu names; the new package creates English ones.
            var links = new Dictionary<string,string>(p.IsTest ? p.Links : p.LegacyLinks);
            if (desktop) links.Add(p.DesktopLink, Profile.Game);
            foreach (var item in links)
                Profile.Require(p.Shortcut(item.Key, item.Value, false, true), "A shortcut has been modified.");
            // Refuse to touch a running copy. Never interrupt a game or its save operations.
            string game = Profile.Child(p.Root, Profile.Game);
            try {
                using (var handle = File.Open(game, FileMode.Open, FileAccess.ReadWrite, FileShare.None)) { }
            } catch (IOException) {
                throw new InvalidOperationException("Please close One More Shift and start the update again.");
            }
            string suffix = ".oms-" + Guid.NewGuid().ToString("N") + ".bak";
            var saved = new List<string>();
            try {
                foreach (string original in files.Concat(links.Keys)) {
                    Profile.Guard(original);
                    Profile.Guard(original + suffix);
                    File.Move(original, original + suffix);
                    saved.Add(original);
                }
                Operation.Extract(p, desktop, progress, true);
            } catch {
                foreach (var original in saved) {
                    Profile.Guard(original);
                    Profile.Guard(original + suffix);
                    File.Move(original + suffix, original);
                }
                throw;
            }
            foreach (var original in saved) Profile.RemoveFile(original + suffix);
            return "One More Shift has been updated. Your saves are kept.";
        }
    }
}
