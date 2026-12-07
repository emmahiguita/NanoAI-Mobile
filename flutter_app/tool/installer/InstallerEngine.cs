// QUÉ HACE: Motor de instalación de NanoAI Flutter para Windows x64 (extracción, accesos directos y registro).
// CÓMO FUNCIONA: Extrae el ZIP embebido preservando sesiones WebView2, genera accesos .lnk vía WScript.Shell y registra desinstalador en HKCU.
// POR QUÉ EXISTE: Aísla la lógica de sistema de archivos y registro de Windows respecto a la interfaz gráfica (SRP, < 200 líneas).

using System;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using Microsoft.Win32;

namespace NanoInstaller
{
    internal static class InstallerEngine
    {
        internal const string AppName = "NanoAI Flutter";
        internal const string AppVersion = "1.2.2";
        private const string ResourceName = "NanoAI.Payload.zip";
        private const string UninstallKey = @"Software\Microsoft\Windows\CurrentVersion\Uninstall\NanoAI";

        internal static string DefaultInstallDir()
        {
            return Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "Programs",
                "NanoAI");
        }

        /// Ejecuta la extracción atómica del paquete embebido reportando progreso (0..100).
        internal static string Install(string installDir, bool desktopShortcut, Action<int, string> onProgress)
        {
            installDir = ValidateInstallDir(installDir);
            Report(onProgress, 5, "Cerrando instancias activas de NanoAI...");
            StopRunningProcesses();

            Directory.CreateDirectory(installDir);
            Assembly asm = Assembly.GetExecutingAssembly();
            using (Stream payload = asm.GetManifestResourceStream(ResourceName))
            {
                if (payload == null)
                {
                    throw new InvalidOperationException("No se encontró el paquete embebido en el instalador.");
                }
                using (ZipArchive archive = new ZipArchive(payload, ZipArchiveMode.Read))
                {
                    int total = Math.Max(1, archive.Entries.Count);
                    int index = 0;
                    foreach (ZipArchiveEntry entry in archive.Entries)
                    {
                        index++;
                        string relative = entry.FullName.Replace('/', Path.DirectorySeparatorChar);
                        if (relative.StartsWith("nanoai.exe.WebView2", StringComparison.OrdinalIgnoreCase))
                        {
                            continue;
                        }
                        string destPath = Path.GetFullPath(Path.Combine(installDir, relative));
                        string rootFull = Path.GetFullPath(installDir + Path.DirectorySeparatorChar);
                        if (!destPath.StartsWith(rootFull, StringComparison.OrdinalIgnoreCase))
                        {
                            throw new InvalidDataException("El paquete contiene una ruta fuera de la carpeta de instalación.");
                        }
                        if (string.IsNullOrEmpty(entry.Name))
                        {
                            Directory.CreateDirectory(destPath);
                        }
                        else
                        {
                            string parent = Path.GetDirectoryName(destPath);
                            if (!string.IsNullOrEmpty(parent)) Directory.CreateDirectory(parent);
                            entry.ExtractToFile(destPath, true);
                        }
                        int pct = 10 + (int)((index * 75.0) / total);
                        if (index % 12 == 0 || index == total)
                        {
                            Report(onProgress, pct, "Instalando archivos (" + index + "/" + total + ")...");
                        }
                    }
                }
            }

            string exePath = Path.Combine(installDir, "nanoai.exe");
            string iconPath = Path.Combine(installDir, "app_icon.ico");

            Report(onProgress, 90, "Creando accesos directos en Windows...");
            string startMenuLnk = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.Programs),
                "NanoAI.lnk");
            CreateShortcut(startMenuLnk, exePath, installDir, iconPath);

            if (desktopShortcut)
            {
                string desktopLnk = Path.Combine(
                    Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory),
                    "NanoAI Flutter.lnk");
                CreateShortcut(desktopLnk, exePath, installDir, iconPath);
            }

            Report(onProgress, 96, "Registrando aplicación en Windows...");
            RegisterUninstaller(installDir, iconPath);
            Report(onProgress, 100, "Instalación completada.");
            return exePath;
        }

        private static void StopRunningProcesses()
        {
            foreach (string name in new[] { "nanoai", "nanortime" })
            {
                foreach (Process proc in Process.GetProcessesByName(name))
                {
                    try { proc.Kill(); proc.WaitForExit(3000); }
                    catch { }
                    finally { proc.Dispose(); }
                }
            }
            System.Threading.Thread.Sleep(600);
        }

        private static void CreateShortcut(string lnkPath, string targetExe, string workDir, string iconPath)
        {
            Type shellType = Type.GetTypeFromProgID("WScript.Shell");
            if (shellType == null) return;
            object shell = Activator.CreateInstance(shellType);
            object sc = shellType.InvokeMember("CreateShortcut", BindingFlags.InvokeMethod, null, shell, new object[] { lnkPath });
            Type scType = sc.GetType();
            scType.InvokeMember("TargetPath", BindingFlags.SetProperty, null, sc, new object[] { targetExe });
            scType.InvokeMember("WorkingDirectory", BindingFlags.SetProperty, null, sc, new object[] { workDir });
            if (File.Exists(iconPath))
            {
                scType.InvokeMember("IconLocation", BindingFlags.SetProperty, null, sc, new object[] { iconPath + ",0" });
            }
            scType.InvokeMember("Description", BindingFlags.SetProperty, null, sc, new object[] { "NanoAI Flutter Desktop (Windows x64)" });
            scType.InvokeMember("Save", BindingFlags.InvokeMethod, null, sc, null);
        }

        private static void RegisterUninstaller(string installDir, string iconPath)
        {
            string script = "$installDir = '" + installDir.Replace("'", "''") + "'; "
                + "Stop-Process -Name nanoai,nanortime -Force -ErrorAction SilentlyContinue; "
                + "Remove-Item -LiteralPath $installDir -Recurse -Force -ErrorAction SilentlyContinue; "
                + "Remove-Item -LiteralPath ([IO.Path]::Combine([Environment]::GetFolderPath('Desktop'),'NanoAI Flutter.lnk')) -Force -ErrorAction SilentlyContinue; "
                + "Remove-Item -LiteralPath ([IO.Path]::Combine([Environment]::GetFolderPath('Programs'),'NanoAI.lnk')) -Force -ErrorAction SilentlyContinue; "
                + "Remove-Item -LiteralPath 'HKCU:\\" + UninstallKey + "' -Force -ErrorAction SilentlyContinue";
            string encoded = Convert.ToBase64String(System.Text.Encoding.Unicode.GetBytes(script));
            string uninstallCmd = "powershell.exe -NoProfile -EncodedCommand " + encoded;
            using (RegistryKey key = Registry.CurrentUser.CreateSubKey(UninstallKey))
            {
                if (key == null) return;
                key.SetValue("DisplayName", AppName);
                key.SetValue("DisplayVersion", AppVersion);
                key.SetValue("Publisher", "NanoAI");
                key.SetValue("InstallLocation", installDir);
                key.SetValue("DisplayIcon", iconPath);
                key.SetValue("UninstallString", uninstallCmd);
                key.SetValue("NoModify", 1, RegistryValueKind.DWord);
                key.SetValue("NoRepair", 1, RegistryValueKind.DWord);
            }
        }

        private static void Report(Action<int, string> cb, int pct, string msg)
        {
            if (cb != null) cb(pct, msg);
        }

        /// Valida la carpeta y bloquea raíces o directorios críticos antes de instalar.
        private static string ValidateInstallDir(string installDir)
        {
            if (string.IsNullOrWhiteSpace(installDir))
                throw new ArgumentException("Indica una carpeta de instalación válida.", "installDir");
            string full = Path.GetFullPath(installDir.Trim()).TrimEnd(Path.DirectorySeparatorChar);
            string root = Path.GetPathRoot(full).TrimEnd(Path.DirectorySeparatorChar);
            if (string.Equals(full, root, StringComparison.OrdinalIgnoreCase))
                throw new ArgumentException("No se puede instalar en la raíz de una unidad.", "installDir");
            string[] protectedDirs = {
                Environment.GetFolderPath(Environment.SpecialFolder.Windows),
                Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles),
                Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86)
            };
            foreach (string protectedDir in protectedDirs)
            {
                if (!string.IsNullOrEmpty(protectedDir) &&
                    (string.Equals(full, protectedDir, StringComparison.OrdinalIgnoreCase) ||
                     full.StartsWith(protectedDir.TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar,
                         StringComparison.OrdinalIgnoreCase)))
                    throw new ArgumentException("Elige una carpeta fuera de los directorios del sistema.", "installDir");
            }
            return full;
        }
    }
}
