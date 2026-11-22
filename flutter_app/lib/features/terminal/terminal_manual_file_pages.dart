/// Páginas de manual para comandos de manipulación de archivos y texto.
library;

import 'terminal_manual_core_pages.dart';

/// Documentación de referencia para la categoría `archivos`.
const Map<String, TerminalManualPage> kTerminalManualFilePages = {
  'ls': (
    desc:
        'Lista los archivos y subdirectorios del directorio actual o especificado.',
    usage: 'ls [-l | -a | -la | -lh | -R] [ruta]',
    example: 'ls  |  ls -la  |  ls /home/nanoai',
  ),
  'cd': (
    desc: 'Cambia el directorio de trabajo actual.',
    usage: 'cd [ruta | .. | ~]',
    example: 'cd ..  |  cd /home  |  cd subcarpeta',
  ),
  'pwd': (
    desc: 'Imprime la ruta absoluta del directorio de trabajo actual.',
    usage: 'pwd',
    example: 'pwd',
  ),
  'mkdir': (
    desc: 'Crea uno o varios directorios en el almacenamiento.',
    usage: 'mkdir [-p] <directorio>',
    example: 'mkdir mis_archivos  |  mkdir -p proyectos/nano/src',
  ),
  'touch': (
    desc:
        'Crea un archivo vacío o actualiza la fecha de modificación de uno existente.',
    usage: 'touch <archivo>',
    example: 'touch notas.txt  |  touch script.py',
  ),
  'cp': (
    desc: 'Copia archivos o directorios de origen a destino.',
    usage: 'cp <origen> <destino>',
    example: 'cp config.json config.backup.json',
  ),
  'mv': (
    desc: 'Mueve o renombra un archivo o directorio.',
    usage: 'mv <origen> <destino>',
    example: 'mv viejo.txt nuevo.txt  |  mv data.csv /home/nanoai/',
  ),
  'rm': (
    desc: 'Elimina archivos o árboles de directorios.',
    usage: 'rm [-r | -f | -rf] <archivo/carpeta>',
    example: 'rm temp.log  |  rm -r carpeta_vieja',
  ),
  'cat': (
    desc:
        'Lee y muestra el contenido completo de uno o más archivos de texto.',
    usage: 'cat <archivo>',
    example: 'cat README.md  |  cat /proc/cpuinfo',
  ),
  'head': (
    desc: 'Imprime las primeras N líneas de un archivo (10 por defecto).',
    usage: 'head [-n líneas] <archivo>',
    example: 'head -n 5 log.txt',
  ),
  'tail': (
    desc: 'Imprime las últimas N líneas de un archivo (10 por defecto).',
    usage: 'tail [-n líneas] <archivo>',
    example: 'tail -n 20 error.log',
  ),
  'grep': (
    desc: 'Busca patrones de texto o expresiones regulares dentro de archivos.',
    usage: 'grep [-i] [-n] [-v] <patrón> <archivo>',
    example: 'grep ERROR log.txt  |  grep -i "token" main.dart',
  ),
  'find': (
    desc:
        'Busca archivos y carpetas de forma recursiva en el árbol de directorios.',
    usage: 'find [ruta] [-name patrón]',
    example: 'find .  |  find /home -name "*.py"',
  ),
  'tree': (
    desc: 'Muestra una representación visual en árbol jerárquico de carpetas.',
    usage: 'tree [directorio]',
    example: 'tree  |  tree /home/nanoai',
  ),
  'diff': (
    desc: 'Compara dos archivos línea por línea y muestra las divergencias.',
    usage: 'diff <archivo1> <archivo2>',
    example: 'diff version1.txt version2.txt',
  ),
  'wc': (
    desc: 'Cuenta líneas (-l), palabras (-w) o bytes (-c) de un archivo.',
    usage: 'wc [-l | -w | -c] <archivo>',
    example: 'wc -l dataset.csv',
  ),
  'source': (
    desc: 'Lee y ejecuta comandos secuencialmente desde un archivo de script.',
    usage: 'source <archivo.sh>',
    example: 'source setup.sh',
  ),
  'chmod': (
    desc:
        'Cambia los permisos de lectura, escritura y ejecución de un archivo.',
    usage: 'chmod <permisos> <archivo>',
    example: 'chmod +x run.sh  |  chmod 755 binary',
  ),
  'stat': (
    desc:
        'Muestra el estado detallado de un archivo o del sistema NanoRuntime.',
    usage: 'stat [--all | --memory | --cpu] [archivo]',
    example: 'stat --all  |  stat notas.txt',
  ),
};
