# QUÉ HACE: Parchea en tiempo de configuración CMake bugs críticos de flutter_inappwebview_windows.
# CÓMO FUNCIONA: Genera copias saneadas en build/pwv/sub sin mutar PubCache global y redirige SOURCES.
# POR QUÉ EXISTE: Corrige el crash nativo 0xc0000005 en PermissionRequestCallback::decodeResult(nullptr)
#   cuando una web (ej. WhatsApp Web) dispara ICoreWebView2::PermissionRequested en Windows.

if(TARGET flutter_inappwebview_windows_plugin)
  set(_INAPP_ORIG_DIR
    "${FLUTTER_MANAGED_DIR}/ephemeral/.plugin_symlinks/flutter_inappwebview_windows/windows")
  set(_INAPP_PATCH_DIR "${CMAKE_BINARY_DIR}/pwv/sub")
  file(MAKE_DIRECTORY "${_INAPP_PATCH_DIR}")

  # Función auxiliar idempotente: solo escribe en disco si el contenido cambió para no invalidar MSBuild.
  function(_nano_write_if_changed DEST_FILE NEW_CONTENT)
    set(_SHOULD_WRITE TRUE)
    if(EXISTS "${DEST_FILE}")
      file(READ "${DEST_FILE}" _EXISTING_CONTENT)
      if(_EXISTING_CONTENT STREQUAL NEW_CONTENT)
        set(_SHOULD_WRITE FALSE)
      endif()
    endif()
    if(_SHOULD_WRITE)
      file(WRITE "${DEST_FILE}" "${NEW_CONTENT}")
    endif()
  endfunction()

  # 1. Blindar PermissionRequestCallback::decodeResult frente a puntero nulo o tipo inesperado.
  set(_DELEGATE_ORIG "${_INAPP_ORIG_DIR}/in_app_webview/webview_channel_delegate.cpp")
  set(_DELEGATE_DEST "${_INAPP_PATCH_DIR}/webview_channel_delegate.cpp")
  file(READ "${_DELEGATE_ORIG}" _DELEGATE_SRC)
  set(_BUGGY_DECODE
    "return std::make_shared<PermissionResponse>(std::get<flutter::EncodableMap>(*value));")
  set(_SAFE_DECODE
    "return value == nullptr || value->IsNull() || !std::holds_alternative<flutter::EncodableMap>(*value) ? std::optional<std::shared_ptr<PermissionResponse>>{} : std::make_shared<PermissionResponse>(std::get<flutter::EncodableMap>(*value));")
  string(FIND "${_DELEGATE_SRC}" "${_BUGGY_DECODE}" _DECODE_IDX)
  if(_DECODE_IDX EQUAL -1)
    string(FIND "${_DELEGATE_SRC}" "${_SAFE_DECODE}" _SAFE_IDX)
    if(_SAFE_IDX EQUAL -1)
      message(FATAL_ERROR "No se encontró PermissionRequestCallback::decodeResult esperado en ${_DELEGATE_ORIG}")
    endif()
  else()
    string(REPLACE "${_BUGGY_DECODE}" "${_SAFE_DECODE}" _DELEGATE_SRC "${_DELEGATE_SRC}")
  endif()
  _nano_write_if_changed("${_DELEGATE_DEST}" "${_DELEGATE_SRC}")

  # 2. Usar prompt nativo de Chromium WebView2 (DEFAULT) cuando el canal Dart omite onPermissionRequest.
  set(_WEBVIEW_ORIG "${_INAPP_ORIG_DIR}/in_app_webview/in_app_webview.cpp")
  set(_WEBVIEW_DEST "${_INAPP_PATCH_DIR}/in_app_webview.cpp")
  file(READ "${_WEBVIEW_ORIG}" _WEBVIEW_SRC)
  set(_OLD_PERM_DEFAULT
"          auto defaultBehaviour = [this, deferral, args](const std::optional<const std::shared_ptr<PermissionResponse>> permissionResponse)\n            {\n              failedLog(args->put_State(COREWEBVIEW2_PERMISSION_STATE_DENY));\n              failedLog(deferral->Complete());\n            };")
  set(_NEW_PERM_DEFAULT
"          auto defaultBehaviour = [this, deferral, args](const std::optional<const std::shared_ptr<PermissionResponse>> permissionResponse)\n            {\n              failedLog(args->put_State(COREWEBVIEW2_PERMISSION_STATE_DEFAULT));\n              failedLog(deferral->Complete());\n            };")
  string(FIND "${_WEBVIEW_SRC}" "${_OLD_PERM_DEFAULT}" _PERM_IDX)
  if(NOT _PERM_IDX EQUAL -1)
    string(REPLACE "${_OLD_PERM_DEFAULT}" "${_NEW_PERM_DEFAULT}" _WEBVIEW_SRC "${_WEBVIEW_SRC}")
  endif()
  _nano_write_if_changed("${_WEBVIEW_DEST}" "${_WEBVIEW_SRC}")

  # 3. Redirigir únicamente las dos unidades de traducción parcheadas manteniendo encabezados relativos.
  get_target_property(_INAPP_SRCS flutter_inappwebview_windows_plugin SOURCES)
  set(_NEW_INAPP_SRCS)
  set(_REPLACED_COUNT 0)
  foreach(_SRC IN LISTS _INAPP_SRCS)
    if(_SRC MATCHES "(^|/)in_app_webview/webview_channel_delegate\\.cpp$")
      list(APPEND _NEW_INAPP_SRCS "${_DELEGATE_DEST}")
      math(EXPR _REPLACED_COUNT "${_REPLACED_COUNT} + 1")
    elseif(_SRC MATCHES "(^|/)in_app_webview/in_app_webview\\.cpp$")
      list(APPEND _NEW_INAPP_SRCS "${_WEBVIEW_DEST}")
      math(EXPR _REPLACED_COUNT "${_REPLACED_COUNT} + 1")
    else()
      list(APPEND _NEW_INAPP_SRCS "${_SRC}")
    endif()
  endforeach()
  if(NOT _REPLACED_COUNT EQUAL 2)
    message(FATAL_ERROR "Parche WebView2 incompleto: se reemplazaron ${_REPLACED_COUNT}/2 fuentes.")
  endif()
  set_target_properties(flutter_inappwebview_windows_plugin PROPERTIES SOURCES "${_NEW_INAPP_SRCS}")
  target_include_directories(flutter_inappwebview_windows_plugin PRIVATE "${_INAPP_ORIG_DIR}/in_app_webview")
endif()
