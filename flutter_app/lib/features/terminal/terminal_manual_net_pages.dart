/// Páginas de manual para red, monitor del sistema, paquetes y terminal PTY.
library;

import 'terminal_manual_core_pages.dart';

/// Documentación de referencia para `red`, `monitor`, `paquetes` y `terminal`.
const Map<String, TerminalManualPage> kTerminalManualNetPages = {
  'wifi': (
    desc:
        'Consulta estado de la conexión WiFi, SSID, intensidad de señal dBm e IP.',
    usage: 'wifi',
    example: 'wifi',
  ),
  'battery': (
    desc:
        'Lee el nivel porcentual, temperatura y estado de carga de la batería del kernel.',
    usage: 'battery',
    example: 'battery',
  ),
  'weather': (
    desc:
        'Consulta el pronóstico meteorológico en vivo para tu ubicación o ciudad.',
    usage: 'weather [ciudad]',
    example: 'weather  |  weather Madrid  |  weather Tokyo',
  ),
  'ping': (
    desc: 'Verifica conectividad y latencia hacia una dirección IP o dominio.',
    usage: 'ping <host>',
    example: 'ping 8.8.8.8  |  ping google.com',
  ),
  'ipinfo': (
    desc: 'Consulta ASN y prefijo BGP reales de una IP usando la API pública RIPEstat.',
    usage: 'ipinfo <ip>',
    example: 'ipinfo 8.8.8.8  |  ipinfo 1.1.1.1',
  ),
  'curl': (
    desc: 'Realiza peticiones HTTP y muestra el contenido recibido.',
    usage: 'curl [-s] <url>',
    example: 'curl https://httpbin.org/ip',
  ),
  'wget': (
    desc: 'Descarga archivos desde una URL web hacia el disco.',
    usage: 'wget <url>',
    example: 'wget https://ejemplo.com/archivo.zip',
  ),
  'share': (
    desc:
        'Inicia un servidor HTTP local en el puerto indicado para compartir archivos.',
    usage: 'share [puerto]',
    example: 'share 8080',
  ),
  'sshd': (
    desc: 'Controla el servidor de acceso seguro SSH en el puerto 8022.',
    usage: 'sshd [start]',
    example: 'sshd  |  sshd start',
  ),
  'free': (
    desc:
        'Muestra la memoria RAM total, usada, libre y buffers/caché reales.',
    usage: 'free [-m | -g | -h]',
    example: 'free  |  free -m',
  ),
  'df': (
    desc:
        'Muestra el espacio total, usado y disponible en los sistemas de archivos montados.',
    usage: 'df [-h]',
    example: 'df -h',
  ),
  'top': (
    desc: 'Muestra los procesos en ejecución y consumo de recursos.',
    usage: 'top',
    example: 'top',
  ),
  'ps': (
    desc: 'Lista los procesos del sistema con su PID, usuario y comando.',
    usage: 'ps [aux]',
    example: 'ps  |  ps aux',
  ),
  'kill': (
    desc: 'Envía una señal de terminación a un proceso por su PID.',
    usage: 'kill [-9] <pid>',
    example: 'kill 1234  |  kill -9 1234',
  ),
  'dmesg': (
    desc: 'Muestra los mensajes del buffer circular del kernel Linux.',
    usage: 'dmesg',
    example: 'dmesg',
  ),
  'pkg': (
    desc:
        'Gestor de paquetes de Termux para instalar herramientas y bibliotecas.',
    usage: 'pkg [install | update | upgrade | search | remove] <paquete>',
    example: 'pkg update  |  pkg install git  |  pkg install nodejs',
  ),
  'apt': (
    desc: 'Interfaz APT para gestión de paquetes debian en el rootfs.',
    usage: 'apt [update | install | remove] <paquete>',
    example: 'apt update  |  apt install python',
  ),
  'pip': (
    desc: 'Gestor de paquetes de Python en el rootfs.',
    usage: 'pip [install | list | uninstall] <paquete>',
    example: 'pip install numpy  |  pip list',
  ),
  'npm': (
    desc: 'Gestor de paquetes de Node.js en el rootfs.',
    usage: 'npm [install | run] <paquete>',
    example: 'npm install express',
  ),
  'pty': (
    desc:
        'Abre una sesión interactiva en un pseudo-terminal real con emulación ANSI VT100.',
    usage: 'pty [binario]',
    example: 'pty bash  |  pty python  |  pty htop',
  ),
  'bash': (
    desc: 'Ejecuta el shell GNU Bash en modo interactivo o script.',
    usage: 'bash [-c "comando"]',
    example: 'bash  |  bash -c "echo hola"',
  ),
  'toybox': (
    desc: 'Invoca utilidades directas de Toybox.',
    usage: 'toybox [utilidad] [args...]',
    example: 'toybox uname -a',
  ),
  'vim': (
    desc: 'Editor de texto visual interactivo (requiere sesión PTY).',
    usage: 'vim <archivo>',
    example: 'pty vim notas.txt',
  ),
  'nano': (
    desc: 'Editor de texto sencillo para terminal (requiere sesión PTY).',
    usage: 'nano <archivo>',
    example: 'pty nano config.ini',
  ),
  'python': (
    desc: 'Inicia el intérprete interactivo REPL de Python.',
    usage: 'python [script.py]',
    example: 'pty python',
  ),
};
