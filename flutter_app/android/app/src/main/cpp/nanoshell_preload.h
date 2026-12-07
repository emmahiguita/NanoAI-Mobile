/*
 * nanoshell_preload.h — Precarga de librerías base Termux y namespaces Android.
 *
 * Aísla la carga controlada de dependencias compartidas de usr/lib y la
 * creación de namespaces (android_create_namespace + android_dlopen_ext).
 */

#pragma once
#ifndef NANOSHELL_PRELOAD_H
#define NANOSHELL_PRELOAD_H

#ifdef __cplusplus
extern "C" {
#endif

/**
 * Precarga las librerías base esenciales del rootfs en el namespace del APK
 * (classloader-namespace) para satisfacer DT_NEEDED de binarios Termux.
 */
void nanoshell_preload_rootfs_libs(const char* dir);

/**
 * Abre dl_path usando un namespace aislado con permitted_paths = usr/lib
 * cuando está disponible en Android, cayendo a dlopen() estándar si falla.
 */
void* nanoshell_dlopen_rootfs(const char* dl_path);

#ifdef __cplusplus
}
#endif

#endif // NANOSHELL_PRELOAD_H
