//! QUÉ HACE: Captura de pantalla primaria Windows vía GDI escalada a BGRA.
//! CÓMO FUNCIONA: Copia pantalla con `StretchBlt` y lee píxeles tras deseleccionar el bitmap.
//! POR QUÉ: Separa la lógica gráfica GDI para mantener cada módulo < 200 líneas.

use std::ffi::c_void;

#[repr(C)]
struct BitmapInfoHeader {
    bi_size: u32,
    bi_width: i32,
    bi_height: i32,
    bi_planes: u16,
    bi_bit_count: u16,
    bi_compression: u32,
    bi_size_image: u32,
    bi_xpels_per_meter: i32,
    bi_ypels_per_meter: i32,
    bi_clr_used: u32,
    bi_clr_important: u32,
}

#[repr(C)]
struct BitmapInfo {
    bmi_header: BitmapInfoHeader,
    bmi_colors: [u32; 1],
}

#[link(name = "user32")]
extern "system" {
    fn GetSystemMetrics(nIndex: i32) -> i32;
    fn GetDC(hWnd: *mut c_void) -> *mut c_void;
    fn ReleaseDC(hWnd: *mut c_void, hDC: *mut c_void) -> i32;
    fn GetForegroundWindow() -> *mut c_void;
    fn PrintWindow(hwnd: *mut c_void, hdc_blt: *mut c_void, n_flags: u32) -> i32;
}

#[link(name = "gdi32")]
extern "system" {
    fn CreateCompatibleDC(hdc: *mut c_void) -> *mut c_void;
    fn DeleteDC(hdc: *mut c_void) -> i32;
    fn CreateCompatibleBitmap(hdc: *mut c_void, cx: i32, cy: i32) -> *mut c_void;
    fn SelectObject(hdc: *mut c_void, h: *mut c_void) -> *mut c_void;
    fn DeleteObject(ho: *mut c_void) -> i32;
    fn SetStretchBltMode(hdc: *mut c_void, mode: i32) -> i32;
    fn StretchBlt(
        hdc_dest: *mut c_void,
        x_dest: i32,
        y_dest: i32,
        w_dest: i32,
        h_dest: i32,
        hdc_src: *mut c_void,
        x_src: i32,
        y_src: i32,
        w_src: i32,
        h_src: i32,
        rop: u32,
    ) -> i32;
    fn GetDIBits(
        hdc: *mut c_void,
        hbm: *mut c_void,
        start: u32,
        c_lines: u32,
        lpv_bits: *mut c_void,
        lpbmi: *mut BitmapInfo,
        usage: u32,
    ) -> i32;
}

const SRCCOPY: u32 = 0x00CC_0020;
const COLORONCOLOR: i32 = 3;

/// Captura el escritorio primario escalado y devuelve `[w_le, h_le, BGRA...]`.
pub fn capture_screen_bgra(max_dim: i32) -> Option<Vec<u8>> {
    let max_d = max_dim.clamp(64, 3840);
    unsafe {
        let src_w = GetSystemMetrics(0);
        let src_h = GetSystemMetrics(1);
        if src_w <= 0 || src_h <= 0 {
            return None;
        }
        let scale = (max_d as f64 / src_w.max(src_h) as f64).min(1.0);
        let dst_w = ((src_w as f64 * scale).round() as i32).max(1);
        let dst_h = ((src_h as f64 * scale).round() as i32).max(1);

        let screen_dc = GetDC(std::ptr::null_mut());
        if screen_dc.is_null() {
            return None;
        }
        let mem_dc = CreateCompatibleDC(screen_dc);
        let bmp = CreateCompatibleBitmap(screen_dc, dst_w, dst_h);
        if mem_dc.is_null() || bmp.is_null() {
            if !bmp.is_null() { DeleteObject(bmp); }
            if !mem_dc.is_null() { DeleteDC(mem_dc); }
            ReleaseDC(std::ptr::null_mut(), screen_dc);
            return None;
        }
        let old = SelectObject(mem_dc, bmp);
        SetStretchBltMode(mem_dc, COLORONCOLOR);
        let mut ok = StretchBlt(mem_dc, 0, 0, dst_w, dst_h, screen_dc, 0, 0, src_w, src_h, SRCCOPY);
        if ok == 0 {
            let fg = GetForegroundWindow();
            if !fg.is_null() {
                ok = PrintWindow(fg, mem_dc, 2);
            }
        }
        // MSDN: GetDIBits requiere que el HBITMAP no esté seleccionado en el DC origen.
        SelectObject(mem_dc, old);
        let mut out = if ok != 0 {
            let px_bytes = (dst_w as usize) * (dst_h as usize) * 4;
            let mut buf = vec![0u8; 8 + px_bytes];
            buf[..4].copy_from_slice(&(dst_w as u32).to_le_bytes());
            buf[4..8].copy_from_slice(&(dst_h as u32).to_le_bytes());
            let mut bmi = BitmapInfo {
                bmi_header: BitmapInfoHeader {
                    bi_size: std::mem::size_of::<BitmapInfoHeader>() as u32,
                    bi_width: dst_w,
                    bi_height: -dst_h,
                    bi_planes: 1,
                    bi_bit_count: 32,
                    bi_compression: 0,
                    bi_size_image: px_bytes as u32,
                    bi_xpels_per_meter: 0,
                    bi_ypels_per_meter: 0,
                    bi_clr_used: 0,
                    bi_clr_important: 0,
                },
                bmi_colors: [0],
            };
            let rows = GetDIBits(mem_dc, bmp, 0, dst_h as u32, buf[8..].as_mut_ptr().cast(), &mut bmi, 0);
            if rows != 0 { Some(buf) } else { None }
        } else {
            None
        };
        DeleteObject(bmp);
        DeleteDC(mem_dc);
        ReleaseDC(std::ptr::null_mut(), screen_dc);
        out.take()
    }
}
