using System;
using System.Drawing;
using System.IO;
using System.Reflection;
using System.Security.Principal;
using System.Threading;
using System.Windows.Forms;

namespace OneMoreShift {
    internal sealed class Wizard : Form {
        static readonly Color Ink = Color.FromArgb(9,14,16), Panel = Color.FromArgb(18,25,27),
            TextColor = Color.FromArgb(241,245,244), Dim = Color.FromArgb(184,197,198),
            Accent = Color.FromArgb(245,168,56), Danger = Color.FromArgb(255,82,66);
        readonly Profile profile;
        readonly Label status;
        readonly Button confirm, close, licenses;
        readonly CheckBox choice;
        readonly ProgressBar progress;
        bool busy;

        Label Copy(string text, int x, int y, int w, int h, float size, Color color, bool bold) {
            var label = new Label { Text = text, AutoSize = false, Bounds = new Rectangle(x,y,w,h),
                UseMnemonic = false, ForeColor = color, BackColor = Color.Transparent,
                Font = new Font("Segoe UI",size,bold ? FontStyle.Bold : FontStyle.Regular) };
            Controls.Add(label);
            return label;
        }

        Button ActionButton(string caption, int x, int width, Color back, Color fore) {
            var button = new Button { Text = caption, Bounds = new Rectangle(x,394,width,44),
                BackColor = back, ForeColor = fore, FlatStyle = FlatStyle.Flat,
                Font = new Font("Segoe UI",10,FontStyle.Bold), Cursor = Cursors.Hand };
            button.FlatAppearance.BorderSize = 0;
            Controls.Add(button);
            return button;
        }

        internal Wizard(Profile p) {
            profile = p;
            bool removing = Operation.Removal;
            SuspendLayout();
            Text = Profile.Title + " · " + Operation.Action;
            Icon = System.Drawing.Icon.ExtractAssociatedIcon(Profile.Self);
            AutoScaleDimensions = new SizeF(96,96);
            AutoScaleMode = AutoScaleMode.Dpi;
            Font = new Font("Segoe UI",10);
            FormBorderStyle = FormBorderStyle.FixedDialog;
            MaximizeBox = false;
            ClientSize = new Size(640,464);
            BackColor = Panel;
            ForeColor = TextColor;
            StartPosition = FormStartPosition.CenterScreen;
            Controls.Add(new System.Windows.Forms.Panel { BackColor = Accent, Bounds = new Rectangle(0,0,640,5) });
            Copy("WINDOWS  x64     /     " + Profile.Version,28,25,584,20,9,Accent,true);
            Copy(Profile.Title + (removing ? " uninstall" : " setup"),26,51,590,53,22,TextColor,true);
            string summary = removing
                ? "The game and its shortcuts are removed from this Windows account. Your personal game data is kept by default."
                : "This installation replaces an existing installation for this Windows account. Find the game and guide in the Start menu.";
            Copy(summary,29,111,580,55,11,TextColor,false);
            var pathTitle = removing ? "INSTALL FOLDER" :
                "INSTALL FOLDER     /     " + ((Operation.Bytes + 1048575) / 1048576) + " MiB";
            Copy(pathTitle,30,169,580,20,9,Dim,true);
            Controls.Add(new TextBox { ReadOnly = true, Text = profile.Root, BorderStyle = BorderStyle.FixedSingle,
                BackColor = Ink, ForeColor = TextColor, Bounds = new Rectangle(30,193,580,30),
                TabStop = false, AccessibleName = "Install folder" });
            choice = new CheckBox { Text = removing ? "Remove completely" : "Create a desktop shortcut",
                ForeColor = TextColor, Bounds = new Rectangle(30,236,580,29), Checked = false, TabIndex = 0 };
            Controls.Add(choice);
            status = Copy(removing
                ? "Complete removal deletes the player profile, saves, custom maps and routes, scores, settings, caches and logs for all versions."
                : "Saves and settings stay unchanged. The game only starts when you open it yourself.",
                30,275,580,68,10,Dim,false);
            progress = new ProgressBar { Bounds = new Rectangle(30,355,580,8), Visible = false, Style = ProgressBarStyle.Continuous };
            Controls.Add(progress);
            licenses = ActionButton("Licenses",30,113,Ink,Dim);
            close = ActionButton("Cancel",313,131,Ink,TextColor);
            confirm = ActionButton(Operation.Verb,455,155,Accent,Ink);
            confirm.TabIndex = 1;
            close.TabIndex = 2;
            licenses.TabIndex = 3;
            close.Click += delegate { Close(); };
            licenses.Click += delegate { ShowNotices(); };
            choice.CheckedChanged += delegate { confirm.BackColor = removing && choice.Checked ? Danger : Accent; };
            confirm.Click += delegate { BeginOperation(); };
            FormClosing += (s,e) => { if (busy) e.Cancel = true; };
            CancelButton = close;
            AcceptButton = removing ? close : confirm;
            ActiveControl = choice;
            ResumeLayout(true);
        }

        void ShowNotices() {
            using (var stream = Assembly.GetExecutingAssembly().GetManifestResourceStream("Notices"))
            using (var text = new StreamReader(stream))
            using (var window = new Form { Text = Profile.Title + " · Licenses and credits",
                    StartPosition = FormStartPosition.CenterParent, Size = new Size(790,600), Icon = Icon }) {
                window.Controls.Add(new TextBox { Multiline = true, ReadOnly = true, WordWrap = true, Dock = DockStyle.Fill,
                    ScrollBars = ScrollBars.Vertical, BackColor = Panel, ForeColor = TextColor, Font = Font,
                    Text = text.ReadToEnd().Replace("\r\n","\n").Replace("\n","\r\n"), SelectionStart = 0 });
                window.ShowDialog(this);
            }
        }

        void BeginOperation() {
            bool optional = choice.Checked;
            if (Operation.Removal && optional &&
                MessageBox.Show(this, "Permanently delete your One More Shift player profile, saves, custom maps and routes, scores, settings, caches and logs?\r\n\r\n"
                    + profile.Data + "\r\n\r\nOlder versions use this folder too. This cannot be undone.",
                    "Confirm complete removal", MessageBoxButtons.YesNo, MessageBoxIcon.Warning,
                    MessageBoxDefaultButton.Button2) != DialogResult.Yes) return;
            busy = true;
            close.Enabled = confirm.Enabled = choice.Enabled = licenses.Enabled = false;
            progress.Visible = true;
            status.Text = "Checking files. Please wait a moment.";
            var worker = new Thread(delegate() {
                int previous = -1;
                try {
                    string message = Operation.Perform(profile, optional, delegate(int value) {
                        if (previous == value) return;
                        previous = value;
                        BeginInvoke(new Action(delegate { progress.Value = value; }));
                    });
                    BeginInvoke(new Action(delegate { Finish(true, message); }));
                } catch (Exception ex) {
                    BeginInvoke(new Action(delegate { Finish(false, ex.Message); }));
                }
            });
            worker.SetApartmentState(ApartmentState.STA);
            worker.Start();
        }

        void Finish(bool ok, string detail) {
            busy = false;
            close.Enabled = licenses.Enabled = true;
            close.Text = "Close";
            confirm.Visible = false;
            AcceptButton = close;
            close.Select();
            progress.Visible = ok;
            status.ForeColor = ok ? TextColor : Danger;
            status.Text = ok ? detail : Operation.Action + " not completed.";
            if (!ok) MessageBox.Show(this, detail + "\r\n\r\nPlease close the game and try again.",
                                       Text, MessageBoxButtons.OK, MessageBoxIcon.Error);
            Environment.ExitCode = ok ? 0 : 1;
        }

        [STAThread]
        static int Main(string[] args) {
            bool currentUser = false;
            bool restart = false;
#if !REMOVE
            // Explicit per-user install only. No path argument, elevation, desktop link or game start.
            currentUser = args.Length == 1 && args[0] == "--install-current-user";
            restart = args.Length == 2 && args[0] == "--update-and-restart";
#endif
            if (args.Length != 0 && !currentUser && !restart) {
                if (args.Length != 2) return 2;
                Profile test = null;
                try {
                    if (String.IsNullOrEmpty(args[1])) return 2;
                    test = new Profile(args[1]);
#if REMOVE
                    if (args[0] != "--verify-keep" && args[0] != "--verify-full") return 2;
                    Operation.Perform(test, args[0] == "--verify-full", delegate(int value) { });
#else
                    if (args[0] != "--verify") return 2;
                    Proof.Run(test);
#endif
                    return 0;
                } catch (Exception e) {
                    if (test != null && test.IsTest) {
                        try {
                            using (var output = new StreamWriter(new FileStream(Profile.Child(test.User,
                                Operation.Action + ".error.txt"), FileMode.CreateNew))) output.WriteLine(e);
                        } catch { }
                    }
                    return 1;
                }
            }
            if (!currentUser) {
                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);
            }
            try {
                string key = @"Local\OneMoreShift.Setup." + WindowsIdentity.GetCurrent().User.Value;
                bool first;
                using (var gate = new Mutex(true, key, out first)) {
                    Profile.Require(first, "An installation or uninstallation is already running.");
                    var profile = new Profile("");
#if !REMOVE
                    if (restart) {
                        Upgrade.UpdateAndRestart(profile, args[1]);
                        return 0;
                    }
                    if (currentUser) {
                        Operation.Perform(profile, false, delegate(int value) { });
                        return 0;
                    }
#endif
                    Environment.ExitCode = 1602; // The window closed without completing the requested operation.
                    using (var wizard = new Wizard(profile)) Application.Run(wizard);
                    return Environment.ExitCode;
                }
            } catch (Exception e) {
                if (currentUser) Console.Error.WriteLine(e.Message);
                else MessageBox.Show(e.Message + (restart ?
                    "\r\n\r\nClose the game and run the verified installer manually. If already updated, use the Start menu." : ""),
                    Profile.Title, MessageBoxButtons.OK, MessageBoxIcon.Error);
                return 1;
            }
        }
    }
}
