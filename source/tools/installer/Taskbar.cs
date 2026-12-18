using System;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.ComTypes;

namespace OneMoreShift {
    // Match Godot's window PKEY_AppUserModel_ID. Windows can then use the installed
    // shortcut (including its explicit ICO) for the corresponding taskbar group.
    internal static class Taskbar {
        internal const string AppId = "Godot.OneMoreShift." + Profile.Version;
        [StructLayout(LayoutKind.Sequential)]
        struct PropertyKey {
            internal Guid Format;
            internal uint Id;
        }
        [StructLayout(LayoutKind.Explicit, Size=24)]
        struct PropVariant {
            [FieldOffset(0)] internal ushort Type;
            [FieldOffset(8)] internal IntPtr Text;
        }
        [ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface IPropertyStore {
            void GetCount(out uint count);
            void GetAt(uint n, out PropertyKey key);
            void GetValue(ref PropertyKey key, out PropVariant value);
            void SetValue(ref PropertyKey key, ref PropVariant value);
            void Commit();
        }
        [DllImport("ole32.dll")] static extern int PropVariantClear(ref PropVariant value);
        internal static bool Match(string path, bool write) {
            Profile.Guard(path);
            object link = Activator.CreateInstance(Type.GetTypeFromCLSID(new Guid("00021401-0000-0000-C000-000000000046"),true));
            try {
                var file = (IPersistFile)link;
                file.Load(path, write ? 2 : 0);
                var store = (IPropertyStore)link;
                var key = new PropertyKey {Format = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"), Id = 5};
                if (write) {
                    var value = new PropVariant { Type = 31, Text = Marshal.StringToCoTaskMemUni(AppId) };
                    try {
                        store.SetValue(ref key, ref value);
                        store.Commit();
                        file.Save(path, true);
                    } finally { PropVariantClear(ref value); }
                }
                PropVariant current;
                store.GetValue(ref key, out current);
                try { return current.Type == 31 && Marshal.PtrToStringUni(current.Text) == AppId; }
                finally { PropVariantClear(ref current); }
            } finally { Marshal.FinalReleaseComObject(link); }
        }
    }
}
