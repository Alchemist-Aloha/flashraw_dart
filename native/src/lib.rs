//! Minimal C ABI over the `flashraw` crate for Dart FFI.
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::ffi::c_void;
use std::{ptr, slice};

use flashraw::{DecodeOptions, Demosaic, FlashRaw, Limits, OutputFormat};

extern "C" {
    fn malloc(size: usize) -> *mut c_void;
    fn free(ptr: *mut c_void);
}

/// Width * height * components cap for untrusted files (~100 MP RGBA).
const MAX_SAMPLES: u64 = 400_000_000;

/// 8-bit sRGB RGBA.
pub const FORMAT_RGBA8: u32 = 0;
/// The same image as 32-bit float RGBA (16-bit precision), for Flutter's
/// `PixelFormat.rgbaFloat32`.
pub const FORMAT_RGBA_F32: u32 = 1;

#[repr(C)]
pub struct FlashrawDartImage {
    pub width: u32,
    pub height: u32,
    /// `width * height * 4` sRGB RGBA samples, orientation applied: `u8` for
    /// [`FORMAT_RGBA8`], `f32` in `[0, 1]` for [`FORMAT_RGBA_F32`]. Free with
    /// `flashraw_dart_free`.
    pub rgba: *mut u8,
}

/// Whether `data` looks like a RAW file flashraw can decode (header sniff only).
///
/// # Safety
/// `data` must point to `len` readable bytes (or be null).
#[no_mangle]
pub unsafe extern "C" fn flashraw_dart_supports(data: *const u8, len: usize) -> bool {
    if data.is_null() {
        return false;
    }
    let bytes = slice::from_raw_parts(data, len);
    catch_unwind(|| flashraw::supports(bytes).is_some()).unwrap_or(false)
}

/// Develop `data` to sRGB RGBA in `format` (`FORMAT_*`). Returns 0 on success; otherwise writes a
/// NUL-terminated UTF-8 message into `error` (capacity `error_len`) and returns 1.
///
/// # Safety
/// `data` must point to `len` readable bytes, `out` must be writable and `error`
/// must point to `error_len` writable bytes.
#[no_mangle]
pub unsafe extern "C" fn flashraw_dart_decode(
    data: *const u8,
    len: usize,
    format: u32,
    out: *mut FlashrawDartImage,
    error: *mut u8,
    error_len: usize,
) -> i32 {
    let bytes = slice::from_raw_parts(data, len);
    let result = catch_unwind(AssertUnwindSafe(|| decode(bytes, format)))
        .unwrap_or_else(|_| Err("RAW decoder panicked".into()));
    match result {
        Ok(image) => {
            *out = image;
            0
        }
        Err(message) => {
            let n = message.len().min(error_len.saturating_sub(1));
            ptr::copy_nonoverlapping(message.as_ptr(), error, n);
            *error.add(n) = 0;
            1
        }
    }
}

/// Free an `rgba` buffer from `flashraw_dart_decode` (null is ignored).
///
/// # Safety
/// `rgba` must be null or a buffer from `flashraw_dart_decode` not yet freed.
#[no_mangle]
pub unsafe extern "C" fn flashraw_dart_free(rgba: *mut u8) {
    if !rgba.is_null() {
        free(rgba.cast());
    }
}

fn decode(bytes: &[u8], format: u32) -> Result<FlashrawDartImage, String> {
    let limits = Limits::default().with_max_samples(MAX_SAMPLES);
    let raw = FlashRaw::open_with(bytes, limits).map_err(|e| e.to_string())?;
    let output = match format {
        FORMAT_RGBA8 => OutputFormat::Rgba8,
        // Rgb16 has Rgba8's tone curve and orientation at 16-bit precision.
        FORMAT_RGBA_F32 => OutputFormat::Rgb16,
        _ => return Err(format!("Unknown output format {format}")),
    };
    let options = DecodeOptions {
        // Keep the previous speed/quality tradeoff; Auto uses AHD on Bayer.
        demosaic: Demosaic::Bilinear,
        limits,
        ..DecodeOptions::new(output)
    };
    let frame = raw.decode(options).map_err(|e| e.to_string())?;
    let (width, height) = (frame.width(), frame.height());
    let pixels = width as usize * height as usize;
    let rgba = if format == FORMAT_RGBA8 {
        let src = frame.as_u8().ok_or("RAW decoder returned no 8-bit pixels")?;
        if src.len() != pixels * 4 {
            return Err("RAW decoder returned a malformed frame".into());
        }
        let dst = alloc::<u8>(src.len())?;
        dst.copy_from_slice(src);
        dst.as_mut_ptr()
    } else {
        let src = frame.as_u16().ok_or("RAW decoder returned no 16-bit pixels")?;
        if src.len() != pixels * 3 {
            return Err("RAW decoder returned a malformed frame".into());
        }
        let dst = alloc::<f32>(pixels * 4)?;
        for (rgb, out) in src.chunks_exact(3).zip(dst.chunks_exact_mut(4)) {
            out[0] = rgb[0] as f32 / 65535.0;
            out[1] = rgb[1] as f32 / 65535.0;
            out[2] = rgb[2] as f32 / 65535.0;
            out[3] = 1.0;
        }
        dst.as_mut_ptr().cast()
    };
    Ok(FlashrawDartImage { width, height, rgba })
}

/// `len` zeroed elements from malloc, so Dart can hand
/// the buffer to a single-argument NativeFinalizer.
fn alloc<T: Copy>(len: usize) -> Result<&'static mut [T], String> {
    let ptr = unsafe { malloc(len * std::mem::size_of::<T>()) }.cast::<T>();
    if ptr.is_null() {
        return Err("Not enough memory to decode this RAW photo".into());
    }
    unsafe { ptr::write_bytes(ptr, 0, len) };
    Ok(unsafe { slice::from_raw_parts_mut(ptr, len) })
}
