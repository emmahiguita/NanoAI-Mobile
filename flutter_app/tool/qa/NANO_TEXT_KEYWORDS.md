# Escritura verificada Android

En una compilación debug de Nano, abre **Automatización → Dev → Escritura verificada**. El caso `assets/config/nano_text_keyword_case.json` reemplaza el contenido inicial de un editor de diagnóstico por `José 🧪` y comprueba el texto completo. La prueba queda dentro de Nano.

- **Ejecutar en Nano** ejecuta una escritura. **Comparar latencia en Nano** alterna 20 intentos con lectura separada y 20 con lectura compartida en la misma compilación. Ambas rutas usan la misma comprobación de foco y texto.
- **Restaurar campo** repone el texto inicial. La restauración queda fuera del intervalo medido.
- El teclado Nano es un respaldo cuando ya está seleccionado y la escritura accesible no está disponible. Se exige que el editor, su paquete y su texto previo coincidan. El respaldo no se activa tras una escritura incierta.

Desde el PC, con el campo de diagnóstico abierto, ejecuta estos comandos en `flutter_app`:

```powershell
python -m pip install -r tool/qa/nano-text-requirements.txt
adb devices -l
python tool/qa/nano_text_keywords.py --case assets/config/nano_text_keyword_case.json --serial SERIAL --package dev.nanoai.mobile --runs 20
```

El proceso emite JSON con escrituras confirmadas, fallos, mediana y p95. `--runs` mayor que uno restablece el editor antes de cada intento. Para una sola ejecución, usa `--reset` si quieres restablecerlo automáticamente. El tiempo mide la keyword hasta verificar el texto y excluye el arranque de la sesión ADB. Para una compilación `personalValidation`, usa `--package dev.nanoai.mobile.validation`.

Katalon puede importar `tool/qa/katalon/nano/NanoAndroidKeywords.groovy` bajo `Keywords/nano`. Invoca `nano.NanoAndroidKeywords.setTextVerified` con la ruta de Python, el ejecutor, el caso JSON, el serial y el paquete. La ejecución local desde el PC es independiente de la licencia de Katalon.
