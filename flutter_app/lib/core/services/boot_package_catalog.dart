/// Catálogo de paquetes y versión de assets administrados durante el arranque
/// bajo demanda de NanoLinux.
///
/// Se separa de `BootOrchestrator` para mantener listas declarativas aisladas
/// de la lógica de coordinación y facilitar auditorías de dependencias.
class BootPackageCatalog {
  const BootPackageCatalog._();

  /// Versión de los assets administrados en `~/.nano-managed/desktop-assets.version`.
  static const int desktopAssetsVersion = 2;

  /// Paquetes base mínimos requeridos para la terminal de Nano.
  static const List<String> essentialPackages = ['python', 'htop', 'git'];

  /// Librerías de runtime completas para que programas Linux generales funcionen.
  ///
  /// El `DebInstaller` resuelve dependencias recursivamente, por lo que aquí
  /// solo van objetivos top-level presentes en el índice embebido (sin
  /// `python3`, `gcc`, `g++`, `man-db` ni `gpg`, cuya ausencia abortaba el lote).
  static const List<String> runtimePackages = [
    // Multimedia / codecs
    'ffmpeg', 'gstreamer', 'gst-plugins-base', 'gst-plugins-good',
    'libvorbis', 'libogg', 'flac', 'opus-tools', 'libopus',
    'libx264', 'libx265', 'libvpx',
    // Formatos de imagen
    'libjpeg-turbo', 'libwebp', 'libtiff', 'librsvg',
    // Red / cripto
    'openssl', 'openssh', 'libgnutls', 'curl', 'wget', 'rsync',
    'netcat-openbsd', 'socat', 'nmap', 'tcpdump',
    // X11 extra (input, randr, composite, etc.)
    'libxcursor', 'libxrandr', 'libxinerama', 'libxfixes', 'libxcomposite',
    'libxi', 'libxtst', 'libxdamage',
    'xorg-xrandr', 'xorg-xdpyinfo', 'xdotool',
    // Terminal / texto
    'ncurses', 'readline', 'pcre', 'pcre2', 'libedit', 'less', 'man-db',
    'tmux', 'screen', 'tree', 'procps', 'util-linux', 'file', 'grep', 'sed',
    'gawk', 'findutils', 'diffutils', 'patch',
    // Compresión / archivado
    'zstd', 'xz-utils', 'p7zip', 'unzip', 'zip', 'bzip2', 'tar',
    // XML / DB
    'sqlite', 'libxml2', 'libxslt',
    // Dev / scripting
    'python', 'perl', 'ruby', 'nodejs', 'npm', 'git', 'make', 'pkg-config',
    // Crypto / audit
    'gnupg',
    // Desktop integration
    'xdg-utils', 'xdg-user-dirs',
  ];
}
