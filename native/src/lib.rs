//! Minimal C ABI over the `flashraw` crate for Dart FFI.
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::ffi::c_void;
use std::{ptr, slice};

use flashraw::{DecodeOptions, FlashRaw, Limits, OutputFormat};

extern "C" {
    fn malloc(size: usize) -> *mut c_void;
    fn free(ptr: *mut c_void);
}

/// Width * height * components cap for untrusted files (~100 MP RGBA).
const MAX_SAMPLES: u64 = 400_000_000;

#[repr(C)]
pub struct FlashrawDartImage {
    pub width: u32,
    pub height: u32,
    /// `width * height * 4` bytes of sRGB RGBA, orientation applied. Free with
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

/// Develop `data` to 8-bit sRGB RGBA. Returns 0 on success; otherwise writes a
/// NUL-terminated UTF-8 message into `error` (capacity `error_len`) and returns 1.
///
/// # Safety
/// `data` must point to `len` readable bytes, `out` must be writable and `error`
/// must point to `error_len` writable bytes.
#[no_mangle]
pub unsafe extern "C" fn flashraw_dart_decode(
    data: *const u8,
    len: usize,
    out: *mut FlashrawDartImage,
    error: *mut u8,
    error_len: usize,
) -> i32 {
    let bytes = slice::from_raw_parts(data, len);
    let result = catch_unwind(AssertUnwindSafe(|| decode(bytes)))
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

fn decode(bytes: &[u8]) -> Result<FlashrawDartImage, String> {
    let limits = Limits::default().with_max_samples(MAX_SAMPLES);
    let raw = FlashRaw::open_with(bytes, limits).map_err(|e| e.to_string())?;
    let mut options = DecodeOptions::default();
    options.output = OutputFormat::Rgba8;
    options.limits = limits;
    let frame = raw.decode(options).map_err(|e| e.to_string())?;
    let pixels = frame.as_u8().ok_or("RAW decoder returned no 8-bit pixels")?;
    let (width, height) = (frame.width(), frame.height());
    if pixels.len() != width as usize * height as usize * 4 {
        return Err("RAW decoder returned a malformed frame".into());
    }
    // malloc so Dart can hand the buffer to a single-argument NativeFinalizer.
    let rgba = unsafe { malloc(pixels.len()) }.cast::<u8>();
    if rgba.is_null() {
        return Err("Not enough memory to decode this RAW photo".into());
    }
    unsafe { ptr::copy_nonoverlapping(pixels.as_ptr(), rgba, pixels.len()) };
    Ok(FlashrawDartImage { width, height, rgba })
}
