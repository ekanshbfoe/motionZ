//! JNI entry points for `app.motionz.engine.PreviewBridge` (Kotlin), which hands over the
//! Flutter `SurfaceProducer`'s `Surface`.

use jni::objects::{JClass, JObject};
use jni::sys::{jboolean, jint, JNI_FALSE, JNI_TRUE};
use jni::JNIEnv;
use mz_player::{Output, Player};

use jni::objects::JString;

use crate::{perf_state, preview_state};

/// Sends Rust panics (message and source line) to logcat under the tag `motionz`, after the
/// hook already installed: Android drops stderr, so they would otherwise leave no trace.
pub fn log_panics() {
    #[link(name = "log")]
    extern "C" {}
    let prev = std::panic::take_hook();
    std::panic::set_hook(Box::new(move |info| {
        let thread = std::thread::current().name().unwrap_or("?").to_owned();
        let text = format!("panic on {thread}: {info}");
        if let (Ok(tag), Ok(msg)) = (
            std::ffi::CString::new("motionz"),
            std::ffi::CString::new(text.replace('\0', " ")),
        ) {
            unsafe {
                ndk_sys::__android_log_write(
                    ndk_sys::android_LogPriority::ANDROID_LOG_ERROR.0 as i32,
                    tag.as_ptr(),
                    msg.as_ptr(),
                )
            };
        }
        prev(info);
    }));
}

/// Takes the player and its window out of the preview state. Stopping a player joins its
/// render thread, which can be busy for a while (a stalled decoder), so that happens after the
/// preview lock is released: every preview call from the UI waits on that lock.
fn take(s: &mut preview_state::PreviewState) -> (Option<Player>, usize) {
    let window = std::mem::take(&mut s.window);
    (s.player.take(), window)
}

fn stop((player, window): (Option<Player>, usize)) {
    // Stop the render thread (it owns the EGL surface) before releasing the window.
    drop(player);
    if window != 0 {
        unsafe { ndk_sys::ANativeWindow_release(window as *mut ndk_sys::ANativeWindow) };
    }
}

#[no_mangle]
pub extern "system" fn Java_app_motionz_engine_PreviewBridge_nativeAttach(
    env: JNIEnv,
    _class: JClass,
    surface: JObject,
    width: jint,
    height: jint,
) -> jboolean {
    let window = unsafe {
        ndk_sys::ANativeWindow_fromSurface(env.get_raw() as *mut _, surface.as_raw() as *mut _)
    };
    if window.is_null() {
        preview_state::with(|s| {
            s.last_error = Some("ANativeWindow_fromSurface returned null".into())
        });
        return JNI_FALSE;
    }
    stop(preview_state::with(take));
    let attached = preview_state::with(|s| {
        let size = (width.max(1) as u32, height.max(1) as u32);
        match Player::spawn(Output::Window(window.cast()), size) {
            Ok(p) => {
                s.player = Some(p);
                s.window = window as usize;
                s.size = size;
                s.last_error = None;
                preview_state::sync_player(s);
                JNI_TRUE
            }
            Err(e) => {
                unsafe { ndk_sys::ANativeWindow_release(window) };
                s.last_error = Some(e.to_string());
                JNI_FALSE
            }
        }
    });
    // Outside the preview lock: the policy reads the new player's GPU facts.
    if attached == JNI_TRUE {
        perf_state::push_to_player();
    }
    attached
}

#[no_mangle]
pub extern "system" fn Java_app_motionz_engine_PreviewBridge_nativeDetach(
    _env: JNIEnv,
    _class: JClass,
) {
    stop(preview_state::with(take));
}

#[no_mangle]
pub extern "system" fn Java_app_motionz_engine_PerfBridge_nativeSetDeviceProfile(
    mut env: JNIEnv,
    _class: JClass,
    json: JString,
) {
    let Ok(s) = env.get_string(&json) else { return };
    let s: String = s.into();
    if let Err(e) = perf_state::set_profile_json(&s) {
        preview_state::with(|p| p.last_error = Some(format!("device profile: {e}")));
    }
}

#[no_mangle]
pub extern "system" fn Java_app_motionz_engine_PerfBridge_nativeSetThermal(
    _env: JNIEnv,
    _class: JClass,
    level: jint,
) {
    perf_state::set_thermal(level);
}

#[no_mangle]
pub extern "system" fn Java_app_motionz_engine_PerfBridge_nativeSetMemoryPressure(
    _env: JNIEnv,
    _class: JClass,
    level: jint,
) {
    perf_state::set_memory_pressure(level);
}

#[no_mangle]
pub extern "system" fn Java_app_motionz_engine_ExportBridge_nativeExportRunning(
    _env: JNIEnv,
    _class: JClass,
) -> jboolean {
    if crate::api::export::export_status().state == "running" {
        JNI_TRUE
    } else {
        JNI_FALSE
    }
}

#[no_mangle]
pub extern "system" fn Java_app_motionz_engine_ExportBridge_nativeCancel(
    _env: JNIEnv,
    _class: JClass,
) {
    crate::api::export::export_cancel();
}
