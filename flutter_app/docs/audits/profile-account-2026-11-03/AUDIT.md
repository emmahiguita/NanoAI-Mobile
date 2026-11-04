# Centro de cuenta Nano — auditoría y edición, 3 de noviembre de 2026

## Alcance y evidencia

Revisión de código y edición exclusivamente. No se ejecutaron análisis Dart, pruebas,
compilaciones, instalaciones, ARTEMIS ni recorridos de dispositivo. La solicitud
anterior de solo edición se conserva frente a las recomendaciones genéricas del prompt.
No hay capturas del resultado ni evidencia de funcionamiento en ejecución.

Referencia de diseño: https://github.com/flutter/samples/tree/main/material_3_demo
Se reutilizan componentes Material y el tema Nano; no se añade una librería visual.
El grafo codebase-memory localizó AccountCenterScreen y los controladores. Los
adaptadores actuales se leyeron directamente para distinguir sus nombres de su función.

## Matriz de auditoría

| Módulo | Estado encontrado en código | Problema confirmado | Edición / límite |
| --- | --- | --- | --- |
| Perfil | Persistencia local implementada; ejecución no verificada | La cabecera leía un borrador compartido, Cancelar no lo descartaba; reabrir sesión sobrescribía nombre y correo de contacto; escritura ignoraba resultado falso | Cabecera desde sesión; borrador propio por editor; página con Guardar/Cancelar; error de almacenamiento propagado; bootstrap conserva datos editados |
| Google | SDK oficial google_sign_in; identidad y sesión local; no backend Firebase Auth | El diálogo aceptaba nombre/correo manual como vinculación; perfil auxiliar no acreditaba OAuth | El acceso del centro y la entrada antigua muestran la sesión existente; no se ofrece vinculación ni revocación independiente inexistente |
| Suscripción | Parcial: enlace a Google Play; cliente Billing y validación ausentes | Catálogo y precios fijos, activación Pro simulada en memoria, restauración sin consulta real | Se retiran productos y compra simulada; contrato responde indisponibilidad; plan local se etiqueta como tal; se conserva enlace oficial con error visible |
| Dispositivos | Registro local; sin servicio remoto de sesiones en este repositorio | Fecha de alta inventada, nombre solo en memoria, borrar lista se presentaba como revocar sesión | Fecha real del registro y nombre persistido; UI explica alcance local; no ofrece revocación remota ficticia |
| Soporte | Aporte voluntario existente; sin canal de soporte configurado encontrado | La ruta /account/support es mecenazgo, no asistencia | Se preserva Apoyar a Nano con etiqueta explícita; guía local y estado de canal no configurado; no se inventa contacto ni envío |

«Implementado» en esta tabla significa localizado y revisado en fuente, no probado.
No se encontró enlace entre DeviceManagementAdapter y emparejamiento Nano PC.
Eso no implica eliminar o declarar inexistente la funcionalidad de otros productos.

## Decisiones de presentación

- Página Mi perfil con identidad, Cuenta, Nano, Ayuda y cierre de sesión.
- Una superficie GlassSurface por sección, divisores discretos y filas compartidas.
- NanoAccountTile conserva API compatible, mínimo 56 dp, texto sin elipsis,
  estados de carga, semántica y disposición vertical del estado con poco ancho.
- Iconos existentes y tema compartido: no dependencia Lucide ni paleta global nueva.
- Información personal es una página normal. La foto también necesita Guardar.
- Datos adicionales opcionales preservados: nacimiento, género, teléfono y ubicación.
- Correo de contacto se distingue del correo de autenticación.
- Eliminación de acceso local en Seguridad, con confirmación y alcance explícito.
- Acerca de Nano usa las licencias nativas de Flutter y AppBuildInfo.appVersion;
  no muestra 0.0.0 como una versión comprobada. El pie comparte ese componente.

## Archivos de la edición

Bajo lib/features/account:

- presentation/screens/account_center_screen.dart
- presentation/screens/account_detail_screen.dart (nuevo)
- presentation/screens/devices_screen.dart
- presentation/screens/subscription_plans_screen.dart
- presentation/widgets/nano_account_tile.dart
- presentation/widgets/nano_account_section.dart (nuevo)
- presentation/widgets/profile_identity_header.dart (nuevo)
- presentation/widgets/profile_edit_sheet.dart
- presentation/controllers/profile_editor_draft.dart
- presentation/widgets/profile_additional_fields.dart (nuevo)
- presentation/widgets/profile_essential_fields.dart
- presentation/widgets/account_action_groups.dart
- presentation/widgets/profile_account_actions.dart
- presentation/widgets/account_version_label.dart (nuevo)
- presentation/widgets/google_account_dialog.dart
- infrastructure/local_account_storage.dart
- infrastructure/firestore_account_adapter.dart
- infrastructure/device_management_adapter.dart
- infrastructure/google_play_billing_adapter.dart
- application/session_gate_controller.dart

Cada archivo está por debajo de 200 líneas en la inspección de fuente. Se reutilizan
ProfileEditorDraft, ProfileMediaPicker, los campos existentes, SessionGateNotifier,
los repositorios de cuenta, el router existente y GlassSurface. No se introduce
Firebase, una pasarela de pagos, un backend ni un protocolo de emparejamiento nuevo.

## Riesgos detectados y pendientes

1. LocalAuthAdapter no es un backend de autenticación. En acceso por correo, si no
   existe hash local almacena el recibido; marca el correo como verificado.
   sendPasswordResetEmail/sendEmailVerification no implementan envío real y
   reloadUser cambia verificación localmente. No debe presentarse como autenticación
   remota segura. Requiere trabajo dedicado de contrato de acceso y migración.
2. La sesión AuthUser se hidrata desde SharedPreferences. Hay SecureStorageAdapter
   respaldado por Keystore para credenciales; esto no equivale a validación remota
   de una sesión ni control de expiración/revocación OAuth. La seguridad integral
   de autenticación no queda certificada por este rediseño.
3. El proveedor Google comprueba la existencia de un ID token del SDK, pero no se
   encontró verificación backend ni refresh/revocación de cuenta remota en el centro.
   La UI habla de sesión en este dispositivo, no de permisos Gmail/Drive.
4. GoogleAccountNotifier conserva API heredada manual para compatibilidad de código;
   el centro y el antiguo diálogo ya no la invocan para autenticar identidades.
5. Billing real requiere cliente oficial, catálogo, comprobantes, reconocimiento y
   verificación confiable antes de ofrecer compra o recuperar derechos.
6. Dispositivos remotos requieren un servicio autenticado de registro/revocación.
   Cambiar el nombre local o cerrar Nano no equivale a revocar Google o Nano PC.
7. Soporte, enlaces legales y documentación remota no están configurados en este
   centro. La guía integrada no se presenta como un servicio de atención.
8. La versión depende de APP_VERSION suministrada por el sistema de build existente;
   cuando falta se informa expresamente. No se leyó la versión instalada.
9. Faltan compilación, comprobación de accesibilidad y validación visual en claro,
   oscuro, orientación horizontal, pantalla pequeña y fuente ampliada.
10. No se actualizó el grafo mediante procesos de fondo en esta edición; las clases
    nuevas pueden no figurar todavía en el índice. No se creó una skill con afirmaciones
    de funcionamiento no verificadas.

## Resultado verificable permitido

Se inspeccionaron contratos, referencias, rutas y tamaño de los archivos en fuente.
No hay resultados de pruebas ni certificación de ausencia de errores.

## Revisión independiente por lectura

Se detectó y corrigió el riesgo de aplicar un borrador a otra cuenta si cambiaba
la sesión con el editor abierto. El borrador conserva su UID original y el editor
lo contrasta antes de guardar; el controlador vuelve a validar la sesión.
La segunda lectura independiente confirmó la corrección de ese hallazgo.
No se ejecutaron pruebas ni análisis CLI como parte de esa revisión.
