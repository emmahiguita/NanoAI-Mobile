/// noar_builtin_commands.dart — Biblioteca canónica de comandos para Noar Panel.
///
/// QUÉ HACE:
/// Define el catálogo curado de comandos útiles, seguros y verificados disponibles
/// en Nano Mobile (incluyendo Antigravity CLI `agy`, bots y binarios del rootfs).
///
/// CÓMO FUNCIONA:
/// Provee una lista inmutable de mapas con comando, descripción pedagógica,
/// etiqueta de categorización y parámetros para autocompletado y ejecución rápida.
///
/// POR QUÉ:
/// Ofrece al usuario una guía visual rápida e interactiva para operar la terminal
/// sin tener que memorizar sintaxis compleja ni rutas del sistema Linux/Nano.
library;

const List<Map<String, dynamic>> noarBuiltinCommands = [
  // ── Antigravity CLI (agy) ──
  {
    'cmd': 'agy',
    'desc': 'Iniciar la interfaz interactiva TUI de Antigravity CLI en la consola.',
    'tag': 'bot',
  },
  {
    'cmd': 'agy -p "Hola, resume el estado de este entorno"',
    'desc': 'Ejecutar un prompt directo no interactivo con Antigravity CLI.',
    'tag': 'bot',
  },
  {
    'cmd': 'agy models',
    'desc': 'Listar los modelos de IA disponibles en Antigravity CLI.',
    'tag': 'bot',
  },
  {
    'cmd': 'agy mcp list',
    'desc': 'Consultar los servidores MCP configurados en Antigravity CLI.',
    'tag': 'bot',
  },

  // ── Bots & Agentes ──
  {
    'cmd': 'bot list',
    'desc': 'Listar todos los bots y asistentes configurados con sus canales y estado.',
    'tag': 'bot',
  },
  {
    'cmd': 'bot run bot_personal_default "Hola, ¿cuál es tu objetivo?"',
    'desc': 'Ejecutar una orden agéntica sobre el asistente personal con memoria y tono.',
    'tag': 'bot',
  },
  {
    'cmd': 'bot info bot_personal_default',
    'desc': 'Ver permisos de seguridad (Linux, UI, Web), rol y habilidades del bot.',
    'tag': 'bot',
  },
  {
    'cmd': 'tool list',
    'desc': 'Consultar el catálogo canónico de herramientas Nano y niveles de riesgo.',
    'tag': 'bot',
  },

  // ── Diagnóstico & Monitoreo ──
  {
    'cmd': 'stat',
    'desc': 'Diagnóstico completo de CPU, GPU, memoria y procesos del runtime Nano.',
    'tag': 'monitor',
  },
  {
    'cmd': 'battery',
    'desc': 'Estado de batería en tiempo real: nivel, temperatura y salud térmica.',
    'tag': 'monitor',
  },
  {
    'cmd': 'wifi',
    'desc': 'Información de red inalámbrica: SSID conectado, señal RSSI e IP local.',
    'tag': 'monitor',
  },
  {
    'cmd': 'free',
    'desc': 'Memoria RAM disponible, en uso y buffers (datos reales de /proc/meminfo).',
    'tag': 'monitor',
  },
  {
    'cmd': 'df -h',
    'desc': 'Espacio libre y ocupado en todas las particiones del sistema de archivos.',
    'tag': 'monitor',
  },
  {
    'cmd': 'top',
    'desc': 'Monitor de procesos en tiempo real con consumo de CPU (presiona "q" para salir).',
    'tag': 'monitor',
  },
  {
    'cmd': 'uname -a',
    'desc': 'Versión del kernel Android y arquitectura del procesador (aarch64).',
    'tag': 'monitor',
  },

  // ── Red & Servidores ──
  {
    'cmd': 'sshd status',
    'desc': 'Verificar si el servidor SSH local en puerto 8022 está activo.',
    'tag': 'remote',
  },
  {
    'cmd': 'sshd',
    'desc': 'Iniciar servidor SSH local seguro con autenticación de claves en puerto 8022.',
    'tag': 'remote',
  },
  {
    'cmd': 'share 8080',
    'desc': 'Servir el directorio actual por HTTP en segundo plano en el puerto 8080.',
    'tag': 'remote',
  },
  {
    'cmd': 'share stop',
    'desc': 'Detener el servidor HTTP local en segundo plano.',
    'tag': 'remote',
  },
  {
    'cmd': 'curl -I https://google.com',
    'desc': 'Probar conectividad de red inspeccionando encabezados HTTP sin descargar cuerpo.',
    'tag': 'remote',
  },
  {
    'cmd': 'git clone <url_del_repositorio>',
    'desc': 'Clonar un proyecto Git en el almacenamiento interno de Nano.',
    'tag': 'remote',
  },

  // ── Paquetes & Linux ──
  {
    'cmd': 'apt update',
    'desc': 'Actualizar lista de paquetes disponibles del rootfs Termux (requiere WiFi).',
    'tag': 'pkgs',
  },
  {
    'cmd': 'apt list --installed | head -20',
    'desc': 'Ver los primeros 20 paquetes de software instalados en el entorno.',
    'tag': 'pkgs',
  },
  {
    'cmd': 'apt install python',
    'desc': 'Instalar el intérprete Python 3 completo en el rootfs del dispositivo.',
    'tag': 'pkgs',
  },
  {
    'cmd': 'apt install git',
    'desc': 'Instalar herramienta de control de versiones Git en el entorno Linux.',
    'tag': 'pkgs',
  },

  // ── Archivos & Sistema ──
  {
    'cmd': 'ls -la ~',
    'desc': 'Listar archivos y carpetas del home con permisos detallados y elementos ocultos.',
    'tag': 'fs',
  },
  {
    'cmd': 'cat ~/.bashrc',
    'desc': 'Ver la configuración de variables de entorno y alias del shell.',
    'tag': 'fs',
  },
  {
    'cmd': 'du -sh ~',
    'desc': 'Calcular el tamaño total en disco que ocupa el directorio de usuario.',
    'tag': 'fs',
  },
  {
    'cmd': 'find ~ -maxdepth 2 -type f | head -15',
    'desc': 'Buscar los primeros 15 archivos en los directorios del usuario.',
    'tag': 'fs',
  },

  // ── Shell & Scripts ──
  {
    'cmd': 'python3 -c "print(\'Nano Python OK\')"',
    'desc': 'Comprobar ejecución del intérprete Python en el dispositivo.',
    'tag': 'shell',
  },
  {
    'cmd': 'nano ~/nota.txt',
    'desc': 'Editor interactivo de terminal (Ctrl+O para guardar, Ctrl+X para salir).',
    'tag': 'shell',
  },
  {
    'cmd': 'date',
    'desc': 'Mostrar fecha, hora y zona horaria actual del sistema.',
    'tag': 'shell',
  },
  {
    'cmd': 'clear',
    'desc': 'Limpiar la pantalla de la terminal PTY activa.',
    'tag': 'shell',
  },
];
