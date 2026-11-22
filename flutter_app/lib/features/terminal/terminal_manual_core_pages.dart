/// Definición de tipo y páginas de manual para comandos de sistema, IA y DevOps.
library;

/// Entrada inmutable de manual para un comando de NanoTerminal.
typedef TerminalManualPage = ({String desc, String usage, String example});

/// Páginas de manual para categorías `sistema`, `ia` y `devops`.
const Map<String, TerminalManualPage> kTerminalManualCorePages = {
  'help': (
    desc: 'Muestra el índice general de comandos o la guía de una categoría.',
    usage: 'help [categoría]',
    example: 'help ia  |  help devops  |  help archivos',
  ),
  'man': (
    desc:
        'Muestra la página de manual detallada con sintaxis y ejemplos de un comando.',
    usage: 'man <comando>',
    example: 'man ai  |  man docker  |  man grep  |  man kali',
  ),
  'clear': (
    desc: 'Limpia todas las líneas del buffer visual de la terminal.',
    usage: 'clear',
    example: 'clear',
  ),
  'date': (
    desc: 'Muestra la fecha y hora actual del sistema en formato local o UTC.',
    usage: 'date [--utc]',
    example: 'date  |  date --utc',
  ),
  'whoami': (
    desc:
        'Muestra el nombre del usuario o UID real de Android que ejecuta la app.',
    usage: 'whoami',
    example: 'whoami',
  ),
  'uname': (
    desc:
        'Imprime información del kernel Linux, arquitectura de CPU y release del SO.',
    usage: 'uname [-a | -r | -m | -n]',
    example: 'uname -a  |  uname -m',
  ),
  'hostname': (
    desc: 'Muestra el nombre de host configurado en el dispositivo.',
    usage: 'hostname',
    example: 'hostname',
  ),
  'uptime': (
    desc:
        'Indica el tiempo que el dispositivo lleva encendido de forma continua.',
    usage: 'uptime',
    example: 'uptime',
  ),
  'id': (
    desc:
        'Muestra el UID, GID y los grupos suplementarios reales asignados al proceso.',
    usage: 'id',
    example: 'id',
  ),
  'env': (
    desc:
        'Lista todas las variables de entorno o muestra el valor de una en específico.',
    usage: 'env [variable]',
    example: 'env  |  env PATH  |  env HOME',
  ),
  'export': (
    desc: 'Define o actualiza una variable de entorno para la sesión actual.',
    usage: 'export CLAVE=VALOR',
    example: 'export MI_VAR=123  |  export PATH=/usr/bin:\$PATH',
  ),
  'alias': (
    desc: 'Crea o visualiza atajos rápidos de comandos en la terminal.',
    usage: 'alias [nombre=comando]',
    example: 'alias  |  alias ll="ls -la"',
  ),
  'which': (
    desc: 'Localiza la ruta del binario ejecutable en el PATH.',
    usage: 'which <comando>',
    example: 'which bash  |  which python',
  ),
  'type': (
    desc:
        'Describe cómo se interpretaría un nombre de comando (alias, built-in o binario).',
    usage: 'type <comando>',
    example: 'type ls  |  type ll',
  ),
  'desktop': (
    desc: 'Navega a la pantalla del entorno de escritorio gráfico X11/VNC.',
    usage: 'desktop',
    example: 'desktop',
  ),
  'sleep': (
    desc: 'Pausa la ejecución durante el número de segundos especificado.',
    usage: 'sleep <segundos>',
    example: 'sleep 2',
  ),
  'ai': (
    desc: 'Consulta al motor LLM local mediante prompt en lenguaje natural.',
    usage: 'ai <pregunta o instrucción>',
    example: 'ai ¿cómo crear un socket en C?  |  ai explica qué es un kernel',
  ),
  'infer': (
    desc:
        'Ejecuta inferencia directa midiendo latencia en milisegundos y velocidad en tokens/s.',
    usage: 'infer <prompt>',
    example: 'infer "Resume en tres viñetas las leyes de la termodinámica"',
  ),
  'tune': (
    desc:
        'Diagnóstico integral de hardware (RAM, cores, temperatura) y benchmark TPS con sugerencias de optimización.',
    usage: 'tune',
    example: 'tune',
  ),
  'gpu': (
    desc:
        'Inspecciona el chip gráfico GPU, frecuencia actual, temperatura y carga de trabajo.',
    usage: 'gpu',
    example: 'gpu',
  ),
  'nvtop': (
    desc: 'Monitor visual de estado de GPU en tiempo real.',
    usage: 'nvtop',
    example: 'nvtop',
  ),
  'docker': (
    desc: 'Gestor de contenedores aislados ARM64 mediante PRoot.',
    usage: 'docker [pull | run | ps | images | stop | rm] [args...]',
    example: 'docker pull alpine  |  docker run alpine echo "hola"',
  ),
  'kali': (
    desc:
        'Entorno Kali Linux ARM64 completo con suite de herramientas de seguridad.',
    usage: 'kali [install | shell | run <cmd> | audit]',
    example: 'kali install  |  kali shell  |  kali run nmap -sV 192.168.1.1',
  ),
  'crontab': (
    desc: 'Programa tareas periódicas en segundo plano dentro de la sesión.',
    usage: 'crontab [list | add <min> <cmd> | remove <id> | clear]',
    example: 'crontab add 5 "stat --all"  |  crontab list',
  ),
  'watch': (
    desc:
        'Ejecuta un comando repetidamente a intervalos regulares mostrando la salida.',
    usage: 'watch <segundos> <comando>',
    example: 'watch 2 "free"  |  watch 5 "gpu"',
  ),
  'bootstrap': (
    desc: 'Descarga e inicializa el rootfs Termux completo (~30 MB).',
    usage: 'bootstrap',
    example: 'bootstrap',
  ),
};
