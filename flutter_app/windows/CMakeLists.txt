# QUÉ HACE: Configuración raíz CMake para compilar y empaquetar NanoAI en Windows x64.
# CÓMO FUNCIONA: Enlaza el runner Win32, plugins C++/FFI, assets de Flutter y librerías Rust nativas.
# POR QUÉ EXISTE: Genera el ejecutable autónomo nanoai.exe con soporte para VS Build Tools estándar.
cmake_minimum_required(VERSION 3.14)
project(nanoai LANGUAGES CXX)

# The name of the executable created for the application. Change this to change
# the on-disk name of your application.
set(BINARY_NAME "nanoai")

# Explicitly opt in to modern CMake behaviors to avoid warnings with recent
# versions of CMake.
cmake_policy(VERSION 3.14...3.25)

# Firebase C++ SDK (extraído por su plugin) declara `cmake_minimum_required`
# anterior a 3.5 y CMake 4 lo rechaza. Declarar el mínimo de política permite
# configurar el SDK sin degradar CMake ni parchear archivos generados.
set(CMAKE_POLICY_VERSION_MINIMUM 3.5 CACHE STRING "Compatibilidad Firebase C++" FORCE)

# `printing` fija PDFium 5200, cuyo tag ya no existe en bblanchon/pdfium-binaries
# y hace fallar la configuración con 404 en un build limpio. Se usa el release
# "latest" del upstream salvo que el usuario fije una versión explícita.
if(NOT DEFINED PDFIUM_VERSION OR PDFIUM_VERSION STREQUAL "5200")
  set(PDFIUM_VERSION "latest" CACHE STRING "Versión de PDFium usada por printing" FORCE)
endif()

# En Windows, CMake inicializa el prefijo de instalación en `C:/Program Files/...`
# y el bundle de Flutter debe quedar junto al ejecutable; sin esto el paso
# INSTALL falla por permisos o por una expresión de generador no resuelta.
if(CMAKE_INSTALL_PREFIX MATCHES "^[A-Za-z]:/Program Files")
  set(CMAKE_INSTALL_PREFIX "${CMAKE_BINARY_DIR}/runner/Release"
    CACHE PATH "Carpeta del bundle de escritorio" FORCE)
endif()

# Define build configuration option.
get_property(IS_MULTICONFIG GLOBAL PROPERTY GENERATOR_IS_MULTI_CONFIG)
if(IS_MULTICONFIG)
  set(CMAKE_CONFIGURATION_TYPES "Debug;Profile;Release"
    CACHE STRING "" FORCE)
else()
  if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE "Debug" CACHE
      STRING "Flutter build mode" FORCE)
    set_property(CACHE CMAKE_BUILD_TYPE PROPERTY STRINGS
      "Debug" "Profile" "Release")
  endif()
endif()
# Define settings for the Profile build mode.
set(CMAKE_EXE_LINKER_FLAGS_PROFILE "${CMAKE_EXE_LINKER_FLAGS_RELEASE}")
set(CMAKE_SHARED_LINKER_FLAGS_PROFILE "${CMAKE_SHARED_LINKER_FLAGS_RELEASE}")
set(CMAKE_C_FLAGS_PROFILE "${CMAKE_C_FLAGS_RELEASE}")
set(CMAKE_CXX_FLAGS_PROFILE "${CMAKE_CXX_FLAGS_RELEASE}")

# Use Unicode for all projects.
add_definitions(-DUNICODE -D_UNICODE)

# Compilation settings that should be applied to most targets.
#
# Be cautious about adding new options here, as plugins use this function by
# default. In most cases, you should add new options to specific targets instead
# of modifying this function.
function(APPLY_STANDARD_SETTINGS TARGET)
  target_compile_features(${TARGET} PUBLIC cxx_std_17)
  target_compile_options(${TARGET} PRIVATE /W4 /WX /wd"4100")
  target_compile_options(${TARGET} PRIVATE /EHsc)
  target_compile_definitions(${TARGET} PRIVATE "_HAS_EXCEPTIONS=0")
  target_compile_definitions(${TARGET} PRIVATE "$<$<CONFIG:Debug>:_DEBUG>")
endfunction()

# Flutter library and tool build rules.
set(FLUTTER_MANAGED_DIR "${CMAKE_CURRENT_SOURCE_DIR}/flutter")
add_subdirectory(${FLUTTER_MANAGED_DIR})

# Application build; see runner/CMakeLists.txt.
add_subdirectory("runner")


# Provee shim ligero de atlstr.h, NuGet local y rutas cortas MSBuild (< 260 chars).
include_directories("${CMAKE_CURRENT_SOURCE_DIR}/compat")
if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/../buildtools/nuget/nuget.exe")
  set(NUGET "${CMAKE_CURRENT_SOURCE_DIR}/../buildtools/nuget/nuget.exe" CACHE FILEPATH "NuGet CLI" FORCE)
endif()
file(WRITE "${CMAKE_BINARY_DIR}/Directory.Build.targets"
"<Project>\n"
"  <PropertyGroup>\n"
"    <IntDir>$(Platform)\\$(Configuration)\\i\\</IntDir>\n"
"    <TLogLocation>$(IntDir)t\\</TLogLocation>\n"
"    <LastBuildState>$(TLogLocation)s.state</LastBuildState>\n"
"    <LastBuildUnsuccessful>$(TLogLocation)s.unsuccessful</LastBuildUnsuccessful>\n"
"  </PropertyGroup>\n"
"  <Target Name=\"_EnsureShortTLogDirs\" BeforeTargets=\"PrepareForBuild\">\n"
"    <MakeDir Directories=\"$(IntDir);$(TLogLocation)\" />\n"
"  </Target>\n"
"</Project>\n")

# Generated plugin build rules, which manage building the plugins and adding
# them to the application.
include(flutter/generated_plugins.cmake)
include(cmake/patch_inappwebview_windows.cmake)


# === Installation ===
# Support files are copied into place next to the executable, so that it can
# run in place. This is done instead of making a separate bundle (as on Linux)
# so that building and running from within Visual Studio will work.
set(BUILD_BUNDLE_DIR "$<TARGET_FILE_DIR:${BINARY_NAME}>")
# Make the "install" step default, as it's required to run.
set(CMAKE_VS_INCLUDE_INSTALL_TO_DEFAULT_BUILD 1)
if(CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
  set(CMAKE_INSTALL_PREFIX "${BUILD_BUNDLE_DIR}" CACHE PATH "..." FORCE)
endif()

set(INSTALL_BUNDLE_DATA_DIR "${CMAKE_INSTALL_PREFIX}/data")
set(INSTALL_BUNDLE_LIB_DIR "${CMAKE_INSTALL_PREFIX}")

install(TARGETS ${BINARY_NAME} RUNTIME DESTINATION "${CMAKE_INSTALL_PREFIX}"
  COMPONENT Runtime)

install(FILES "${FLUTTER_ICU_DATA_FILE}" DESTINATION "${INSTALL_BUNDLE_DATA_DIR}"
  COMPONENT Runtime)

install(FILES "${FLUTTER_LIBRARY}" DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
  COMPONENT Runtime)

if(PLUGIN_BUNDLED_LIBRARIES)
  install(FILES "${PLUGIN_BUNDLED_LIBRARIES}"
    DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
    COMPONENT Runtime)
endif()

# Copy the native assets provided by the build.dart from all packages.
# Flutter solo crea `native_assets/windows` cuando algún paquete declara assets
# nativos; sin ellos el path no existe y `install(DIRECTORY)` abortaba el bundle.
set(NATIVE_ASSETS_DIR "${PROJECT_BUILD_DIR}native_assets/windows/")
if(EXISTS "${NATIVE_ASSETS_DIR}")
  install(DIRECTORY "${NATIVE_ASSETS_DIR}"
    DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
    COMPONENT Runtime)
endif()

# Fully re-copy the assets directory on each build to avoid having stale files
# from a previous install.
set(FLUTTER_ASSET_DIR_NAME "flutter_assets")
install(CODE "
  file(REMOVE_RECURSE \"${INSTALL_BUNDLE_DATA_DIR}/${FLUTTER_ASSET_DIR_NAME}\")
  " COMPONENT Runtime)
install(DIRECTORY "${PROJECT_BUILD_DIR}/${FLUTTER_ASSET_DIR_NAME}"
  DESTINATION "${INSTALL_BUNDLE_DATA_DIR}" COMPONENT Runtime)

# Install the AOT library on non-Debug builds only.
install(FILES "${AOT_LIBRARY}" DESTINATION "${INSTALL_BUNDLE_DATA_DIR}"
  CONFIGURATIONS Profile;Release
  COMPONENT Runtime)
