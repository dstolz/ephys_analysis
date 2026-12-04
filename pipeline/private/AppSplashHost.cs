// AppSplashHost: the startup window of the apps (AppSplash.m) on Windows, on a thread of its own.
//
// Above the other windows: Windows lets a process change the z-order (TopMost included) only when it
// may take the foreground, and ignores the request without an error otherwise. Since R2025a
// MATLAB's desktop is a process of its own (MATLABWindow), so MATLAB.exe, where this window lives,
// usually may not: the form asked for TopMost and opened behind the desktop. Pin() asks again twice
// a second and, when still refused, shares the foreground thread's input for the moment of the
// call (AttachThreadInput), which gives that right; the focus stays where it is.
//
// The window lives on its own STA thread with its own message loop, so it paints and answers
// Windows while MATLAB is busy building the app (never "Not Responding"), and its Skip button takes
// a click at once. MATLAB calls the public methods from its own thread; each is passed to the
// window's thread (BeginInvoke) and returns at once.
//
// AppSplash.m compiles this file once (CSharpCodeProvider) into a DLL under tempdir, named by a
// hash of this text, and loads it; it falls back to a uifigure when that fails.
// Sizes are at 96 dpi (scaled by the screen's DPI); colors are 0xRRGGBB.

using System;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

namespace EphysAnalysis
{
    public sealed class AppSplashHost
    {
        [DllImport("user32.dll")]
        private static extern bool SetWindowPos(IntPtr hWnd, IntPtr after, int x, int y, int cx, int cy, uint flags);
        [DllImport("user32.dll", EntryPoint = "GetWindowLongPtr")]
        private static extern IntPtr GetWindowLongPtr(IntPtr hWnd, int index);
        [DllImport("user32.dll")]
        private static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")]
        private static extern uint GetWindowThreadProcessId(IntPtr hWnd, IntPtr processId);
        [DllImport("kernel32.dll")]
        private static extern uint GetCurrentThreadId();
        [DllImport("user32.dll")]
        private static extern bool AttachThreadInput(uint attach, uint attachTo, bool on);
        private long hwnd;
        private static readonly IntPtr HWND_TOPMOST = new IntPtr(-1);
        private const uint SWP_NOSIZE = 0x1, SWP_NOMOVE = 0x2, SWP_NOACTIVATE = 0x10;

        private readonly string name, version;
        private readonly int width, height, background, edge, barColor, trackColor;
        private readonly ManualResetEvent ready = new ManualResetEvent(false);
        private Thread thread;
        private Form form;
        private Panel inner, fill;
        private Label stepLabel, noteLabel;
        private CheckBox skip;
        private System.Windows.Forms.Timer pin;
        private float scale = 1f;
        private int barWidth;
        private volatile bool skipped, closed;
        private Exception startError;

        public AppSplashHost(string name, string version, int width, int height,
                             int background, int edge, int barColor, int trackColor)
        {
            this.name = name; this.version = version; this.width = width; this.height = height;
            this.background = background; this.edge = edge; this.barColor = barColor; this.trackColor = trackColor;
        }

        /// <summary>Open the window on its thread; return once it shows (or throw what stopped it).</summary>
        public void Open(int timeoutMs)
        {
            thread = new Thread(Run);
            thread.SetApartmentState(ApartmentState.STA);
            thread.IsBackground = true;   // never holds MATLAB open
            thread.Name = "AppSplash";
            thread.Start();
            if (!ready.WaitOne(timeoutMs)) throw new TimeoutException("The startup window did not open.");
            if (startError != null) throw startError;
        }

        /// <summary>The calling thread's desktop has a foreground window: false on a desktop that takes no
        /// input (the test runner's hidden one), where Windows lets no window be made topmost.</summary>
        public static bool DesktopHasForeground { get { return GetForegroundWindow() != IntPtr.Zero; } }

        public bool IsOpen { get { return !closed; } }
        public bool SkipRequested { get { return skipped; } }

        /// <summary>The window is topmost (its WS_EX_TOPMOST style), as Windows has it.</summary>
        public bool IsTopmost
        {
            get
            {
                try { return !closed && (GetWindowLongPtr(new IntPtr(hwnd), -20).ToInt64() & 0x8) != 0; }
                catch { return false; }
            }
        }

        /// <summary>Show TEXT (null or empty: keep the text shown) and set the bar to FRAC (0-1).</summary>
        public void SetStep(string text, double frac)
        {
            Post(delegate
            {
                if (!string.IsNullOrEmpty(text)) stepLabel.Text = text;
                fill.Width = (int)Math.Round(Math.Max(0, Math.Min(1, frac)) * barWidth);
            });
        }

        /// <summary>The line under the version (the check for a newer version), in COLOR (0xRRGGBB).</summary>
        public void SetNote(string text, int color, bool bold)
        {
            Post(delegate
            {
                noteLabel.Text = text ?? "";
                noteLabel.ForeColor = Rgb(color);
                noteLabel.Font = MakeFont(12, bold);
            });
        }

        /// <summary>Add the Skip button under the bar: the window grows by EXTRA px (96 dpi).</summary>
        public void OfferSkip(string text, int extra)
        {
            Post(delegate
            {
                if (skip != null) return;
                form.ClientSize = new Size(Px(width), Px(height + extra));
                inner.Size = new Size(Px(width) - 2, Px(height + extra) - 2);
                // A CheckBox drawn as a button: pressed, it stays pressed.
                CheckBox b = new CheckBox();
                b.Appearance = Appearance.Button;
                b.FlatStyle = FlatStyle.Flat;
                b.TextAlign = ContentAlignment.MiddleCenter;
                b.Location = new Point(Px(width - 20 - 150), Px(height - 4));
                b.Size = new Size(Px(150), Px(34));
                b.Font = MakeFont(14, true);
                b.BackColor = Rgb(barColor);
                b.ForeColor = Color.White;
                b.Text = text;
                b.CheckedChanged += delegate
                {
                    if (!b.Checked || skipped) return;
                    skipped = true;
                    b.Text = "Skipping ...";
                    b.Enabled = false;
                };
                inner.Controls.Add(b);
                skip = b;
                Pin();
            });
        }

        /// <summary>Close the window and end its thread (waits at most TIMEOUTMS for it).</summary>
        public void Close(int timeoutMs)
        {
            if (closed) return;
            closed = true;
            Post(delegate { form.Close(); });
            if (thread != null && thread != Thread.CurrentThread) thread.Join(timeoutMs);
        }

        // ---- the window's thread ----

        private void Run()
        {
            try
            {
                Build();
                form.Shown += delegate { Pin(); ready.Set(); if (closed) form.Close(); };   // closed: Open gave up waiting
                form.FormClosed += delegate { closed = true; pin.Stop(); };
                Application.Run(form);
            }
            catch (Exception e)
            {
                startError = e;
            }
            finally
            {
                closed = true;
                ready.Set();
                if (form != null) form.Dispose();
            }
        }

        private void Build()
        {
            form = new Form();
            using (Graphics g = form.CreateGraphics()) scale = g.DpiX / 96f;
            form.AutoScaleMode = AutoScaleMode.None;
            form.FormBorderStyle = FormBorderStyle.None;
            form.StartPosition = FormStartPosition.CenterScreen;
            form.ClientSize = new Size(Px(width), Px(height));
            form.Text = name;
            form.ShowInTaskbar = true;
            form.TopMost = true;
            form.BackColor = Rgb(edge);
            inner = new Panel();
            inner.Location = new Point(1, 1);
            inner.Size = new Size(Px(width) - 2, Px(height) - 2);
            inner.BackColor = Rgb(background);
            form.Controls.Add(inner);
            int pad = 20;
            AddLabel(name, 22, true, 0x1A1A1A, pad, 14, width - 2 * pad, 32);
            AddLabel(version, 12, false, 0x666673, pad, 48, width - 2 * pad, 20);
            noteLabel = AddLabel("", 12, false, 0x666673, pad, 70, width - 2 * pad, 20);
            stepLabel = AddLabel("Starting ...", 14, false, 0x262626, pad, 104, width - 2 * pad, 22);
            Panel track = new Panel();
            track.Location = new Point(Px(pad), Px(132));
            track.Size = new Size(Px(width - 2 * pad), Px(12));
            track.BackColor = Rgb(trackColor);
            inner.Controls.Add(track);
            fill = new Panel();
            fill.Location = new Point(0, 0);
            fill.Size = new Size(0, Px(12));
            fill.BackColor = Rgb(barColor);
            track.Controls.Add(fill);
            barWidth = Px(width - 2 * pad);
            pin = new System.Windows.Forms.Timer();
            pin.Interval = 500;
            pin.Tick += delegate { Pin(); };
            pin.Start();
        }

        private void Pin()
        {
            // Back to the top of the topmost windows, without taking the focus.
            if (form != null && !form.IsDisposed && form.IsHandleCreated)
            {
                hwnd = form.Handle.ToInt64();
                SetWindowPos(form.Handle, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
                if (IsTopmost) return;
                // Refused without a word: only a process allowed to take the foreground may change the
                // z-order, and the foreground is MATLAB's desktop, a process of its own (MATLABWindow).
                // Sharing its thread's input for the moment of the call gives that right; the focus stays.
                uint me = GetCurrentThreadId();
                uint fg = GetWindowThreadProcessId(GetForegroundWindow(), IntPtr.Zero);
                if (fg == 0 || fg == me || !AttachThreadInput(me, fg, true)) return;
                try { SetWindowPos(form.Handle, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE); }
                finally { AttachThreadInput(me, fg, false); }
            }
        }

        private void Post(MethodInvoker action)
        {
            try
            {
                if (form != null && !form.IsDisposed && form.IsHandleCreated) form.BeginInvoke(action);
            }
            catch (InvalidOperationException) { }   // closing meanwhile (ObjectDisposedException is one too)
        }

        private Label AddLabel(string text, int sizePx, bool bold, int color, int x, int y, int w, int h)
        {
            Label L = new Label();
            L.AutoSize = false;
            L.AutoEllipsis = true;
            L.Location = new Point(Px(x), Px(y));
            L.Size = new Size(Px(w), Px(h));
            L.Font = MakeFont(sizePx, bold);
            L.ForeColor = Rgb(color);
            L.BackColor = Color.Transparent;
            L.Text = text;
            inner.Controls.Add(L);
            return L;
        }

        private Font MakeFont(int sizePx, bool bold)
        {
            return new Font("Segoe UI", Px(sizePx), bold ? FontStyle.Bold : FontStyle.Regular, GraphicsUnit.Pixel);
        }

        private int Px(double x) { return (int)Math.Round(x * scale); }

        private static Color Rgb(int rgb) { return Color.FromArgb((rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF); }
    }
}
