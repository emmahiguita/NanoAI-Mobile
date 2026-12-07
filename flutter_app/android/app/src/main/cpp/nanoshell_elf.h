/*
 * nanoshell_elf.h — Resolución de entry-point ELF (_start) y trampolín ARM64.
 *
 * Permite ejecutar binarios C++ (apt, openbox, tint2) que no exportan "main"
 * sino únicamente e_entry en su cabecera ELF, construyendo el stack inicial
 * que espera bionic en ARM64.
 */

#pragma once
#ifndef NANOSHELL_ELF_H
#define NANOSHELL_ELF_H

#ifdef __cplusplus
extern "C" {
#endif

/**
 * Busca la dirección en memoria de e_entry para un binario ya cargado con dlopen().
 * Si handle != NULL, intenta primero dlinfo(RTLD_DI_LINKMAP) y luego dl_iterate_phdr().
 */
void* nanoshell_resolve_elf_entry(void* handle, const char* path);

#if defined(__aarch64__)
/**
 * Salta al _start (e_entry) de un binario ARM64 construyendo el stack ABI
 * de bionic: sp[0]=argc, sp[1..argc]=argv, sp[argc+1]=NULL, sp[argc+2]=NULL.
 */
int nanoshell_call_stack_entry(void* entry, int argc, char** argv);
#endif

#ifdef __cplusplus
}
#endif

#endif // NANOSHELL_ELF_H
