// QUÉ HACE: Provee conversores ligeros CA2W y CW2A compatibles con Win32 sin requerir ATL.
// CÓMO FUNCIONA: Envuelve MultiByteToWideChar y WideCharToMultiByte sobre std::wstring y std::string.
// POR QUÉ EXISTE: Permite compilar flutter_secure_storage_windows en VS Build Tools sin instalar ATL opcional.
#pragma once

#include <windows.h>
#include <string>

/// Convierte cadenas ANSI/UTF-8 estrechas a UTF-16 (`LPWSTR`) con memoria gestionada por RAII.
class CA2W {
 public:
  explicit CA2W(const char* src, UINT code_page = CP_ACP) : m_psz(nullptr) {
    if (src != nullptr && *src != '\0') {
      const int len = ::MultiByteToWideChar(code_page, 0, src, -1, nullptr, 0);
      if (len > 0) {
        buffer_.resize(static_cast<size_t>(len));
        ::MultiByteToWideChar(code_page, 0, src, -1, buffer_.data(), len);
      }
    }
    // Buffer propio también para cadenas vacías: evita compartir un estático mutable.
    if (buffer_.empty()) buffer_.assign(1, L'\0');
    m_psz = buffer_.data();
  }

  CA2W(const CA2W&) = delete;
  CA2W& operator=(const CA2W&) = delete;

  operator LPCWSTR() const noexcept { return m_psz; }

  LPWSTR m_psz;

 private:
  std::wstring buffer_;
};

/// Convierte cadenas UTF-16 (`LPCWSTR`) a `char*` con memoria gestionada por RAII.
class CW2A {
 public:
  explicit CW2A(const wchar_t* src, UINT code_page = CP_ACP) : m_psz(nullptr) {
    if (src != nullptr && *src != L'\0') {
      const int len = ::WideCharToMultiByte(
          code_page, 0, src, -1, nullptr, 0, nullptr, nullptr);
      if (len > 0) {
        buffer_.resize(static_cast<size_t>(len));
        ::WideCharToMultiByte(
            code_page, 0, src, -1, buffer_.data(), len, nullptr, nullptr);
      }
    }
    if (buffer_.empty()) buffer_.assign(1, '\0');
    m_psz = buffer_.data();
  }

  CW2A(const CW2A&) = delete;
  CW2A& operator=(const CW2A&) = delete;

  operator const char*() const noexcept { return m_psz; }

  LPSTR m_psz;

 private:
  std::string buffer_;
};
