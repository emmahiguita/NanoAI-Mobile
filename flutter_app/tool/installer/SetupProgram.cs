// QUÉ HACE: Punto de entrada y asistente gráfico WinForms oscuro para instalar NanoAI Flutter en Windows.
// CÓMO FUNCIONA: Presenta ruta de destino, opciones de acceso directo/autoarranque y barra de progreso asíncrona; soporta modo silencioso /S.
// POR QUÉ EXISTE: Entrega un ejecutable único NanoAI_Flutter_Setup.exe listo para instalar con doble clic sin dependencias externas (< 200 líneas).

using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Threading;
using System.Windows.Forms;

namespace NanoInstaller
{
    internal sealed class SetupForm : Form
    {
        private readonly TextBox _pathBox;
        private readonly CheckBox _desktopCheck;
        private readonly CheckBox _launchCheck;
        private readonly ProgressBar _progressBar;
        private readonly Label _statusLabel;
        private readonly Button _installBtn;
        private readonly Button _closeBtn;

        internal SetupForm()
        {
            Text = "Instalador — " + InstallerEngine.AppName + " v" + InstallerEngine.AppVersion;
            ClientSize = new Size(520, 315);
            FormBorderStyle = FormBorderStyle.FixedDialog;
            MaximizeBox = false;
            StartPosition = FormStartPosition.CenterScreen;
            BackColor = Color.FromArgb(15, 19, 30);
            ForeColor = Color.FromArgb(236, 241, 250);
            Font = new Font("Segoe UI", 9.5f, FontStyle.Regular);
            try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { }

            Color muted = Color.FromArgb(165, 178, 204);
            PictureBox logoBox = new PictureBox
            {
                Location = new Point(24, 18),
                Size = new Size(46, 46),
                SizeMode = PictureBoxSizeMode.Zoom,
                BackColor = Color.Transparent
            };
            if (Icon != null) logoBox.Image = Icon.ToBitmap();
            Label title = MakeLabel("NanoAI Flutter para Windows (x64)", 80, 18, Color.White,
                new Font("Segoe UI Semibold", 15f, FontStyle.Bold));
            Label subtitle = MakeLabel(
                "Instala la aplicación nativa con Liquid Glass, WebView2 y núcleo Rust.", 80, 48, muted, null);
            Label dirLabel = MakeLabel("Carpeta de instalación:", 24, 86, ForeColor, null);

            _pathBox = new TextBox
            {
                Text = InstallerEngine.DefaultInstallDir(),
                Location = new Point(24, 114),
                Size = new Size(382, 26),
                BackColor = Color.FromArgb(25, 32, 48),
                ForeColor = Color.White,
                BorderStyle = BorderStyle.FixedSingle
            };
            Button browseBtn = MakeButton("Cambiar...", 414, 112, 82, 27, Color.FromArgb(30, 40, 62));
            browseBtn.Click += OnBrowseClick;

            _desktopCheck = new CheckBox { Text = "Crear acceso directo en el Escritorio", Checked = true, Location = new Point(24, 154), AutoSize = true };
            _launchCheck = new CheckBox { Text = "Iniciar NanoAI al finalizar la instalación", Checked = true, Location = new Point(24, 182), AutoSize = true };
            _statusLabel = new Label { Text = "Listo para instalar.", ForeColor = muted, Location = new Point(24, 218), Size = new Size(472, 20) };
            _progressBar = new ProgressBar { Location = new Point(24, 242), Size = new Size(472, 14), Minimum = 0, Maximum = 100 };

            _installBtn = MakeButton("Instalar ahora", 366, 270, 130, 32, Color.FromArgb(56, 116, 255));
            _installBtn.Font = new Font("Segoe UI Semibold", 9.5f, FontStyle.Bold);
            _installBtn.FlatAppearance.BorderSize = 0;
            _installBtn.Click += OnInstallClick;

            _closeBtn = MakeButton("Cancelar", 272, 270, 86, 32, Color.FromArgb(28, 35, 52));
            _closeBtn.Click += delegate { Close(); };

            Controls.AddRange(new Control[] {
                logoBox, title, subtitle, dirLabel, _pathBox, browseBtn,
                _desktopCheck, _launchCheck, _statusLabel, _progressBar, _closeBtn, _installBtn
            });
        }

        private static Label MakeLabel(string text, int x, int y, Color color, Font font)
        {
            Label lbl = new Label { Text = text, Location = new Point(x, y), ForeColor = color, AutoSize = true };
            if (font != null) lbl.Font = font;
            return lbl;
        }

        private static Button MakeButton(string text, int x, int y, int w, int h, Color bg)
        {
            return new Button
            {
                Text = text, Location = new Point(x, y), Size = new Size(w, h),
                FlatStyle = FlatStyle.Flat, BackColor = bg, ForeColor = Color.White
            };
        }

        private void OnBrowseClick(object sender, EventArgs e)
        {
            using (FolderBrowserDialog dlg = new FolderBrowserDialog { SelectedPath = _pathBox.Text })
            {
                if (dlg.ShowDialog(this) == DialogResult.OK) _pathBox.Text = dlg.SelectedPath;
            }
        }

        private void OnInstallClick(object sender, EventArgs e)
        {
            string targetDir = _pathBox.Text.Trim();
            bool createDesktop = _desktopCheck.Checked;
            bool launchAfter = _launchCheck.Checked;
            _installBtn.Enabled = false;
            _pathBox.ReadOnly = true;

            Thread worker = new Thread(delegate()
            {
                try
                {
                    string exe = InstallerEngine.Install(targetDir, createDesktop, UpdateProgress);
                    BeginInvoke((MethodInvoker)delegate
                    {
                        _closeBtn.Text = "Cerrar";
                        if (launchAfter && File.Exists(exe))
                        {
                            Process.Start(new ProcessStartInfo(exe) { WorkingDirectory = targetDir });
                        }
                        MessageBox.Show(this, "NanoAI Flutter se instaló correctamente en:\n" + targetDir,
                            InstallerEngine.AppName, MessageBoxButtons.OK, MessageBoxIcon.Information);
                        Close();
                    });
                }
                catch (Exception ex)
                {
                    BeginInvoke((MethodInvoker)delegate
                    {
                        _installBtn.Enabled = true;
                        _statusLabel.Text = "Error: " + ex.Message;
                        MessageBox.Show(this, ex.Message, "Error de instalación", MessageBoxButtons.OK, MessageBoxIcon.Error);
                    });
                }
            });
            worker.IsBackground = true;
            worker.Start();
        }

        private void UpdateProgress(int pct, string msg)
        {
            if (IsDisposed) return;
            BeginInvoke((MethodInvoker)delegate
            {
                _progressBar.Value = Math.Max(0, Math.Min(100, pct));
                _statusLabel.Text = msg;
            });
        }

        [STAThread]
        private static int Main(string[] args)
        {
            if (args != null && args.Length > 0 && string.Equals(args[0], "/S", StringComparison.OrdinalIgnoreCase))
            {
                InstallerEngine.Install(InstallerEngine.DefaultInstallDir(), true, null);
                return 0;
            }
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            using (SetupForm form = new SetupForm()) { Application.Run(form); }
            return 0;
        }
    }
}
