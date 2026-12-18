// Read-only PE resource and window checks for the same executable used by the bot.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Runtime.InteropServices;
using System.Security.Cryptography;

public static class ReleaseIcon {
    delegate bool EachName(IntPtr module, IntPtr type, IntPtr name, IntPtr user);
    delegate bool EachWindow(IntPtr window, IntPtr user);
    [DllImport("kernel32", CharSet=CharSet.Unicode, SetLastError=true)] static extern IntPtr LoadLibraryEx(string path, IntPtr file, uint flags);
    [DllImport("kernel32")] static extern bool FreeLibrary(IntPtr module);
    [DllImport("kernel32", CharSet=CharSet.Unicode)] static extern bool EnumResourceNames(IntPtr module, IntPtr type, EachName callback, IntPtr user);
    [DllImport("kernel32", CharSet=CharSet.Unicode)] static extern IntPtr FindResource(IntPtr module, IntPtr name, IntPtr type);
    [DllImport("kernel32")] static extern IntPtr LoadResource(IntPtr module, IntPtr resource);
    [DllImport("kernel32")] static extern IntPtr LockResource(IntPtr handle);
    [DllImport("kernel32")] static extern uint SizeofResource(IntPtr module, IntPtr resource);
    [DllImport("user32")] static extern bool EnumDesktopWindows(IntPtr desktop, EachWindow callback, IntPtr user);
    [DllImport("user32")] static extern bool IsWindowVisible(IntPtr hwnd);
    [DllImport("user32")] static extern uint GetWindowThreadProcessId(IntPtr hwnd, out int pid);
    [DllImport("user32", CharSet=CharSet.Unicode)] static extern IntPtr SendMessageTimeout(IntPtr hwnd, uint msg, IntPtr kind, IntPtr parameter, uint flags, uint ms, out IntPtr result);
    [DllImport("user32", EntryPoint="GetClassLongPtrW")] static extern IntPtr ClassIcon(IntPtr hwnd, int index);

    static byte[] Resource(IntPtr module, IntPtr id, int kind) {
        IntPtr found = FindResource(module, id, (IntPtr)kind);
        if (found == IntPtr.Zero) throw new InvalidDataException("Missing PE icon resource");
        int length = checked((int)SizeofResource(module, found));
        if (length <= 0 || length > 1048576) throw new InvalidDataException("Bad PE icon length");
        byte[] data = new byte[length];
        Marshal.Copy(LockResource(LoadResource(module, found)), data, 0, length);
        return data;
    }
    static int Edge(byte value) { return value == 0 ? 256 : value; }
    static string Hash(byte[] bytes) {
        using (var h = SHA256.Create()) return BitConverter.ToString(h.ComputeHash(bytes)).Replace("-", "");
    }
    public static string Verify(string exe, string ico, string png) {
        byte[] source = File.ReadAllBytes(ico);
        var frames = new Dictionary<int, string>();
        if (BitConverter.ToUInt32(source, 0) != 65536) throw new InvalidDataException("Expected a Windows icon");
        for (int i = 0; i < BitConverter.ToUInt16(source, 4); ++i) {
            int p = 6 + i * 16;
            int edge = Edge(source[p]);
            byte[] data = new byte[BitConverter.ToInt32(source, p + 8)];
            Buffer.BlockCopy(source, BitConverter.ToInt32(source, p + 12), data, 0, data.Length);
            frames.Add(edge, Hash(data));
        }
        if (frames[256] != Hash(File.ReadAllBytes(png))) throw new InvalidDataException("PNG differs from ICO master");
        IntPtr module = LoadLibraryEx(exe, IntPtr.Zero, 0x22); // data file and image resources only
        if (module == IntPtr.Zero) throw new IOException("Cannot read PE resources");
        try {
            var images = new SortedSet<int>();
            string error = null;
            bool ok = EnumResourceNames(module, (IntPtr)14, delegate(IntPtr m, IntPtr t, IntPtr id, IntPtr u) {
                try {
                    byte[] group = Resource(m, id, 14);
                    for (int i = 0; i < BitConverter.ToUInt16(group, 4); ++i) {
                        int p = 6 + i * 14;
                        int edge = Edge(group[p]);
                        int entry = BitConverter.ToUInt16(group, p + 12);
                        byte[] image = Resource(m, (IntPtr)entry, 3);
                        if (!frames.ContainsKey(edge) || edge != Edge(group[p + 1]) || Hash(image) != frames[edge])
                            throw new InvalidDataException("PE icon differs from ICO at " + edge + " px");
                        images.Add(edge);
                    }
                    return true;
                } catch (Exception ex) { error = ex.Message; return false; }
            }, IntPtr.Zero);
            if (!ok) throw new InvalidDataException(error ?? "Missing PE icon group");
            foreach (int size in new int[] {16,32,48,64,128,256})
                if (!images.Contains(size)) throw new InvalidDataException("Missing PE icon " + size + " px");
            return "PE icon frames match ICO SHA-256 at " + string.Join(", ", images) + " px. PNG equals 256 px master.";
        } finally { FreeLibrary(module); }
    }

    static string expectedExe;
    static Bitmap expectedImage;
    public static Func<IntPtr, string> Observe(string exe, string png) {
        expectedExe = Path.GetFullPath(exe);
        expectedImage = new Bitmap(png);
        return ReadWindow;
    }
    // Compare the actual HICON against the master at the window's DPI. Allow resampling at edges.
    static string Compare(IntPtr window, bool large) {
        IntPtr handle;
        SendMessageTimeout(window, 0x007F, (IntPtr)(large ? 1 : 0), IntPtr.Zero, 2, 150, out handle);
        if (handle == IntPtr.Zero) handle = ClassIcon(window, large ? -14 : -34);
        if (handle == IntPtr.Zero) return null;
        using (Icon icon = Icon.FromHandle(handle))
        using (Bitmap actual = icon.ToBitmap())
        using (Bitmap reference = new Bitmap(expectedImage, actual.Size)) {
            long sum = 0;
            for (int y = 0; y < actual.Height; y++) for (int x = 0; x < actual.Width; x++) {
                Color a = actual.GetPixel(x, y), b = reference.GetPixel(x, y);
                sum += Math.Abs(a.R - b.R) + Math.Abs(a.G - b.G) + Math.Abs(a.B - b.B);
            }
            double mae = (double)sum / (3.0 * actual.Width * actual.Height);
            if (mae > 16.0 || actual.Width != actual.Height) return null;
            return actual.Width + "px RGB mean error " + mae.ToString("F2", System.Globalization.CultureInfo.InvariantCulture);
        }
    }
    static string ReadWindow(IntPtr desktop) {
        string result = null;
        EnumDesktopWindows(desktop, delegate(IntPtr hwnd, IntPtr user) {
            if (!IsWindowVisible(hwnd)) return true;
            int pid;
            GetWindowThreadProcessId(hwnd, out pid);
            try {
                using (Process p = Process.GetProcessById(pid))
                    if (!String.Equals(p.MainModule.FileName, expectedExe, StringComparison.OrdinalIgnoreCase)) return true;
                string large = Compare(hwnd, true), small = Compare(hwnd, false);
                if (large != null && small != null) {
                    result = "WINDOW ICON big " + large + ", small " + small;
                    return false;
                }
            } catch (System.ComponentModel.Win32Exception) {} catch (ArgumentException) {} catch (InvalidOperationException) {}
            return true;
        }, IntPtr.Zero);
        return result;
    }
}
