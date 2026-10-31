//! Scripting (PLAN.md P14): expressions on any animatable property, evaluated by QuickJS with a
//! memory limit and a time budget per call.
//!
//! An expression is JavaScript: a single expression (`value * 2`, `wiggle(2, 30)`) or a body
//! with an explicit `return`. It sees `time` (seconds since the layer starts), `value` (the
//! property's own animated value: a number or an array), `index`, `fps`, `duration` and `seed`,
//! and the built-ins of [`PRELUDE`]. [`resolve::resolve_document`] runs every expression of a
//! frame and hands the renderer a document with plain values in their place.

pub mod am_effects;
pub mod bench;
pub mod resolve;

use std::cell::Cell;
use std::collections::HashMap;
use std::rc::Rc;
use std::time::{Duration, Instant};

use rquickjs::{Context, Ctx, Function, Persistent, Runtime, Value};

#[derive(Clone, Debug, PartialEq)]
pub struct ScriptError(pub String);

impl std::fmt::Display for ScriptError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str(&self.0)
    }
}

impl std::error::Error for ScriptError {}

/// Budgets for scripts: memory for the whole runtime, time for each call.
#[derive(Clone, Copy, Debug)]
pub struct Limits {
    pub memory_bytes: usize,
    pub stack_bytes: usize,
    pub per_call: Duration,
}

impl Default for Limits {
    fn default() -> Self {
        Limits {
            memory_bytes: 32 << 20,
            stack_bytes: 512 << 10,
            per_call: Duration::from_millis(20),
        }
    }
}

/// What one evaluation of an expression sees.
pub struct Input<'a> {
    /// Seconds since the layer started.
    pub time: f64,
    /// The property's own animated value at `time` (keys and modifiers).
    pub value: &'a [f64],
    pub index: usize,
    pub fps: f64,
    /// The layer's length in seconds.
    pub duration: f64,
    pub seed: u32,
    /// Keyframe times in seconds.
    pub keys: &'a [f64],
    /// The property's own value at another time (seconds).
    pub value_at: &'a dyn Fn(f64) -> Vec<f64>,
}

/// Built-ins every expression can use (an original API, ADR-0019).
pub const PRELUDE: &str = r#"
"use strict";
function __each(a, f) { return Array.isArray(a) ? a.map(f) : f(a, 0); }
function clamp(x, lo, hi) { return __each(x, function (v) { return Math.min(Math.max(v, lo), hi); }); }
function lerp(a, b, t) {
  if (Array.isArray(a)) return a.map(function (v, i) { return v + ((Array.isArray(b) ? b[i] : b) - v) * t; });
  return a + (b - a) * t;
}
function add(a, b) { return lerp(a, b, 0) === a && !Array.isArray(a) ? a + b : a.map(function (v, i) { return v + (Array.isArray(b) ? b[i] : b); }); }
function mul(a, k) { return __each(a, function (v) { return v * k; }); }
function length(v) { return Array.isArray(v) ? Math.sqrt(v.reduce(function (s, x) { return s + x * x; }, 0)) : Math.abs(v); }
function ease(t) { t = Math.min(Math.max(t, 0), 1); return t * t * (3 - 2 * t); }
function easeIn(t) { t = Math.min(Math.max(t, 0), 1); return t * t * t; }
function easeOut(t) { t = Math.min(Math.max(t, 0), 1); return 1 - Math.pow(1 - t, 3); }
function linear(t, t0, t1, a, b) {
  var u = t1 === t0 ? 1 : Math.min(Math.max((t - t0) / (t1 - t0), 0), 1);
  return lerp(a, b, u);
}
function noise(x, y) { return __noise(x, y === undefined ? 0 : y); }
function __rand(seed, i) {
  var x = Math.sin(seed * 12.9898 + i * 78.233) * 43758.5453;
  return x - Math.floor(x);
}
function __wiggle(time, seed, value, freq, amp, octaves) {
  var oct = Math.max(1, Math.min(6, octaves | 0));
  return __each(value, function (v, c) {
    var s = 0, a = 1, n = 0;
    for (var o = 0; o < oct; o++) {
      s += a * __noise(freq * (1 << o) * time, seed * 13.37 + c * 71.9 + o * 5.3);
      n += a; a *= 0.5;
    }
    return v + (Array.isArray(amp) ? (amp[c] || 0) : amp) * s / n;
  });
}
function __shake(time, seed, value, amp, freq, decay) {
  var k = decay > 0 ? Math.exp(-time / decay) : 1;
  return __each(value, function (v, c) {
    return v + (Array.isArray(amp) ? (amp[c] || 0) : amp) * k * __noise(freq * time, seed * 3.1 + c * 17.7 + 0.5);
  });
}
function __loop(time, keys, valueAt, type, fps) {
  if (keys.length < 2) return valueAt(time);
  var first = keys[0], last = keys[keys.length - 1], span = last - first;
  if (time <= last || span <= 0) return valueAt(time);
  var r = (time - first) % span, k = Math.floor((time - first) / span);
  if (type === "pingpong") return valueAt(k % 2 ? last - r : first + r);
  if (type === "continue") {
    var dt = 1 / fps, end = valueAt(last), prev = valueAt(last - dt);
    return __each(end, function (v, i) { var p = Array.isArray(prev) ? prev[i] : prev; return v + (v - p) / dt * (time - last); });
  }
  return valueAt(first + r);
}
"#;

thread_local! {
    /// The running call's `value_at`, for the native `__valueAt` (set only during a call).
    static VALUE_AT: Cell<Option<*const (dyn Fn(f64) -> Vec<f64> + 'static)>> = const { Cell::new(None) };
}

struct ValueAtGuard;

impl ValueAtGuard {
    fn set(f: &dyn Fn(f64) -> Vec<f64>) -> Self {
        let p: *const (dyn Fn(f64) -> Vec<f64> + '_) = f;
        // SAFETY: the pointer is only read while the guard lives, which is shorter than `f`.
        let p: *const (dyn Fn(f64) -> Vec<f64> + 'static) = unsafe { std::mem::transmute(p) };
        VALUE_AT.with(|c| c.set(Some(p)));
        ValueAtGuard
    }
}

impl Drop for ValueAtGuard {
    fn drop(&mut self) {
        VALUE_AT.with(|c| c.set(None));
    }
}

fn value_at(t: f64) -> Vec<f64> {
    VALUE_AT.with(|c| match c.get() {
        // SAFETY: set by a live `ValueAtGuard` for the duration of the call.
        Some(p) => unsafe { (*p)(t) },
        None => Vec::new(),
    })
}

type Program = Result<Persistent<Function<'static>>, String>;

/// A QuickJS runtime with compiled expressions, reused across frames.
pub struct ScriptHost {
    // Fields drop in order: compiled programs and the context must go before the runtime.
    programs: HashMap<String, Program>,
    ctx: Context,
    rt: Runtime,
    deadline: Rc<Cell<Option<Instant>>>,
    limits: Limits,
}

fn js_err<E: std::fmt::Display>(e: E) -> ScriptError {
    ScriptError(e.to_string())
}

/// The message of a thrown exception (QuickJS reports it separately from the error value).
fn exception(ctx: &Ctx<'_>, e: rquickjs::Error) -> String {
    if let rquickjs::Error::Exception = e {
        let v = ctx.catch();
        if let Some(ex) = v.as_exception() {
            return ex.message().unwrap_or_else(|| "exception".into());
        }
        if let Ok(s) = v.get::<String>() {
            return s;
        }
    }
    e.to_string()
}

impl ScriptHost {
    pub fn new(limits: Limits) -> Result<Self, ScriptError> {
        let rt = Runtime::new().map_err(js_err)?;
        rt.set_memory_limit(limits.memory_bytes);
        rt.set_max_stack_size(limits.stack_bytes);
        let deadline: Rc<Cell<Option<Instant>>> = Rc::new(Cell::new(None));
        let d = deadline.clone();
        rt.set_interrupt_handler(Some(Box::new(move || {
            d.get().is_some_and(|d| Instant::now() > d)
        })));
        let ctx = Context::full(&rt).map_err(js_err)?;
        ctx.with(|ctx| -> Result<(), ScriptError> {
            let g = ctx.globals();
            g.set(
                "__noise",
                Function::new(ctx.clone(), |x: f64, y: f64| {
                    mz_model::noise::simplex2(x, y)
                })
                .map_err(js_err)?,
            )
            .map_err(js_err)?;
            g.set(
                "__noise3",
                Function::new(ctx.clone(), |x: f64, y: f64, z: f64| {
                    mz_model::noise::simplex3(x, y, z)
                })
                .map_err(js_err)?,
            )
            .map_err(js_err)?;
            g.set(
                "__valueAt",
                Function::new(ctx.clone(), value_at).map_err(js_err)?,
            )
            .map_err(js_err)?;
            ctx.eval::<(), _>(PRELUDE)
                .map_err(|e| ScriptError(exception(&ctx, e)))?;
            ctx.eval::<(), _>(AM_PRELUDE)
                .map_err(|e| ScriptError(exception(&ctx, e)))?;
            Ok(())
        })?;
        Ok(ScriptHost {
            limits,
            rt,
            ctx,
            deadline,
            programs: HashMap::new(),
        })
    }

    pub fn limits(&self) -> Limits {
        self.limits
    }

    /// Bytes the runtime holds.
    pub fn memory_used(&self) -> usize {
        self.rt.memory_usage().memory_used_size as usize
    }

    /// The function an expression is compiled into (shared with the engine benchmark).
    pub fn wrap(source: &str) -> String {
        Self::wrap_as(source, !has_return_statement(source))
    }

    /// `expression` wraps the source as one expression (`return (…)`); otherwise it is a
    /// function body with its own `return`.
    fn wrap_as(source: &str, expression: bool) -> String {
        let body = if expression {
            format!("return ({source}\n);")
        } else {
            source.to_owned()
        };
        format!(
            r#"(function (time, value, index, fps, duration, seed, keys) {{
  "use strict";
  var thisValue = value;
  var wiggle = function (freq, amp, octaves) {{ return __wiggle(time, seed, value, freq, amp, octaves === undefined ? 1 : octaves); }};
  var shake = function (amp, freq, decay) {{ return __shake(time, seed, value, amp, freq === undefined ? 12 : freq, decay === undefined ? 0 : decay); }};
  var valueAt = function (t) {{ var v = __valueAt(t); return v.length === 1 ? v[0] : v; }};
  var loop = function (type) {{ return __loop(time, keys, valueAt, type || "cycle", fps); }};
  var random = function (i) {{ return __rand(seed, i === undefined ? 0 : i); }};
{body}
}})"#
        )
    }

    /// Compile errors are reported with the line numbers of the user's source.
    fn compile(&mut self, source: &str) -> Program {
        if let Some(p) = self.programs.get(source) {
            return p.clone();
        }
        // Every version typed into the expression editor is checked: keep the cache bounded.
        if self.programs.len() >= MAX_PROGRAMS {
            self.programs.clear();
        }
        // A source is tried as an expression first: "return" may only appear in a name or a
        // nested function. The guess from the source decides whose error is shown.
        let guess = !has_return_statement(source);
        let try_form = |expression: bool| {
            let wrapped = Self::wrap_as(source, expression);
            self.ctx
                .with(|ctx| match ctx.eval::<Function, _>(wrapped.as_str()) {
                    Ok(f) => Ok(Persistent::save(&ctx, f)),
                    Err(e) => Err(exception(&ctx, e)),
                })
        };
        let p = match try_form(true) {
            Ok(f) => Ok(f),
            Err(expression_err) => match try_form(false) {
                Ok(f) => Ok(f),
                Err(body_err) => Err(if guess { expression_err } else { body_err }),
            },
        };
        self.programs.insert(source.to_owned(), p.clone());
        p
    }

    /// Runs `source` for one property at one moment; the result as numbers.
    pub fn eval(&mut self, source: &str, input: &Input<'_>) -> Result<Vec<f64>, ScriptError> {
        // Compiling counts toward the call's time: a huge source must not stall a frame.
        self.deadline
            .set(Some(Instant::now() + self.limits.per_call));
        let program = self.compile(source).map_err(ScriptError)?;
        let _guard = ValueAtGuard::set(input.value_at);
        let out = self.ctx.with(|ctx| -> Result<Vec<f64>, ScriptError> {
            let f = program.restore(&ctx).map_err(js_err)?;
            let value: Value = if input.value.len() == 1 {
                Value::new_number(ctx.clone(), input.value[0])
            } else {
                rquickjs::IntoJs::into_js(input.value.to_vec(), &ctx).map_err(js_err)?
            };
            let keys: Value =
                rquickjs::IntoJs::into_js(input.keys.to_vec(), &ctx).map_err(js_err)?;
            let r: Value = f
                .call((
                    input.time,
                    value,
                    input.index as f64,
                    input.fps,
                    input.duration,
                    input.seed as f64,
                    keys,
                ))
                .map_err(|e| {
                    let m = exception(&ctx, e);
                    ScriptError(if m.contains("interrupted") {
                        format!("took longer than {} ms", self.limits.per_call.as_millis())
                    } else {
                        m
                    })
                })?;
            to_numbers(&r)
        });
        self.deadline.set(None);
        if out.as_ref().is_err_and(|e| e.0.contains("out of memory")) {
            // The runtime may be unusable after running out of memory: start a fresh one.
            if let Ok(fresh) = ScriptHost::new(self.limits) {
                *self = fresh;
            }
        }
        out
    }
}

/// The `AM` helpers Gold effect scripts call (ADR-0024): original implementations.
const AM_PRELUDE: &str = r#"
var AM = {
  simplexNoise: function (x, y, z) { return __noise3(x, y, z || 0); },
  triangle: function (u) { var f = u + 0.25 - Math.floor(u + 0.25); return 1 - 4 * Math.abs(f - 0.5); }
};
"#;

impl ScriptHost {
    /// Runs a Gold effect script's `animate(env, el, p)` (ADR-0024). The three arguments and the
    /// result are JSON; the result is the `el` it returned (or changed).
    pub fn animate(
        &mut self,
        source: &str,
        env: &str,
        el: &str,
        p: &str,
    ) -> Result<String, ScriptError> {
        self.deadline
            .set(Some(Instant::now() + self.limits.per_call));
        let key = format!("\u{0}am\u{0}{source}");
        let program = match self.programs.get(&key) {
            Some(p) => p.clone(),
            None => {
                if self.programs.len() >= MAX_PROGRAMS {
                    self.programs.clear();
                }
                let wrapped = format!(
                    "(function () {{\n{source}\n;return function (e, l, p) {{ var el = JSON.parse(l); var r = animate(JSON.parse(e), el, JSON.parse(p)); return JSON.stringify(r === undefined ? el : r); }}; }})()"
                );
                let p = self
                    .ctx
                    .with(|ctx| match ctx.eval::<Function, _>(wrapped.as_str()) {
                        Ok(f) => Ok(Persistent::save(&ctx, f)),
                        Err(e) => Err(exception(&ctx, e)),
                    });
                self.programs.insert(key, p.clone());
                p
            }
        };
        let out = program.map_err(ScriptError).and_then(|program| {
            self.ctx.with(|ctx| {
                let f = program.restore(&ctx).map_err(js_err)?;
                f.call::<_, String>((env, el, p)).map_err(|e| {
                    let m = exception(&ctx, e);
                    ScriptError(if m.contains("interrupted") {
                        format!("took longer than {} ms", self.limits.per_call.as_millis())
                    } else {
                        m
                    })
                })
            })
        });
        self.deadline.set(None);
        out
    }
}

fn to_numbers(v: &Value<'_>) -> Result<Vec<f64>, ScriptError> {
    let finite = |x: f64| {
        if x.is_finite() {
            Ok(x)
        } else {
            Err(ScriptError("the result is not a finite number".into()))
        }
    };
    if let Some(n) = v.as_number() {
        return Ok(vec![finite(n)?]);
    }
    if let Some(b) = v.as_bool() {
        return Ok(vec![if b { 1.0 } else { 0.0 }]);
    }
    if let Some(a) = v.as_array() {
        let mut out = Vec::with_capacity(a.len());
        for x in a.iter::<Value>() {
            let x = x.map_err(js_err)?;
            out.push(finite(x.as_number().ok_or_else(|| {
                ScriptError("arrays must hold numbers".into())
            })?)?);
        }
        return Ok(out);
    }
    Err(ScriptError(
        "expressions must give a number or an array of numbers".into(),
    ))
}

/// Compiled programs kept per host (each distinct source text is one).
const MAX_PROGRAMS: usize = 512;

/// Whether `source` uses `return` as a word (not inside a longer name such as `returned`).
fn has_return_statement(source: &str) -> bool {
    let ident = |c: char| c.is_alphanumeric() || c == '_' || c == '$';
    source.match_indices("return").any(|(i, _)| {
        let before = source[..i].chars().next_back();
        let after = source[i + 6..].chars().next();
        !before.is_some_and(ident) && !after.is_some_and(ident)
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_program_cache_stays_bounded() {
        let mut h = ScriptHost::new(Limits::default()).unwrap();
        let input = Input {
            time: 0.0,
            value: &[1.0],
            index: 0,
            fps: 30.0,
            duration: 1.0,
            seed: 0,
            keys: &[],
            value_at: &|_| vec![0.0],
        };
        for i in 0..(MAX_PROGRAMS + 10) {
            h.eval(&format!("value + {i}"), &input).unwrap();
        }
        assert!(h.programs.len() <= MAX_PROGRAMS);
    }

    #[test]
    fn return_inside_a_name_is_still_an_expression() {
        assert!(!has_return_statement("Math.max(value, returned)"));
        assert!(!has_return_statement("myreturn + 1"));
        assert!(has_return_statement("var x = 2; return x;"));
        let mut h = ScriptHost::new(Limits::default()).unwrap();
        let input = |v: &'static [f64]| Input {
            time: 0.0,
            value: v,
            index: 0,
            fps: 30.0,
            duration: 1.0,
            seed: 0,
            keys: &[],
            value_at: &|_| vec![0.0],
        };
        let out = h
            .eval(
                "(function (returned) { return returned * 2; })(value)",
                &input(&[3.0]),
            )
            .unwrap();
        assert_eq!(out, vec![6.0]);
        assert_eq!(
            h.eval("var a = 4; return a;", &input(&[0.0])).unwrap(),
            vec![4.0]
        );
    }

    fn input<'a>(
        time: f64,
        value: &'a [f64],
        keys: &'a [f64],
        at: &'a dyn Fn(f64) -> Vec<f64>,
    ) -> Input<'a> {
        Input {
            time,
            value,
            index: 0,
            fps: 30.0,
            duration: 4.0,
            seed: 7,
            keys,
            value_at: at,
        }
    }

    #[test]
    fn expressions_bodies_and_built_ins() {
        let mut h = ScriptHost::new(Limits::default()).unwrap();
        let none = |_: f64| vec![];
        assert_eq!(
            h.eval("value * 2", &input(1.0, &[3.0], &[], &none))
                .unwrap(),
            [6.0]
        );
        assert_eq!(
            h.eval(
                "[time * 100, value[1]]",
                &input(0.5, &[1.0, 9.0], &[], &none)
            )
            .unwrap(),
            [50.0, 9.0]
        );
        assert_eq!(
            h.eval(
                "var x = value + 1;\nreturn x * x;",
                &input(0.0, &[2.0], &[], &none)
            )
            .unwrap(),
            [9.0]
        );
        assert_eq!(
            h.eval("clamp(value, 0, 10)", &input(0.0, &[42.0], &[], &none))
                .unwrap(),
            [10.0]
        );
        // wiggle stays near the value, varies with time, and is deterministic.
        let w1 = h
            .eval("wiggle(2, 10)", &input(0.3, &[100.0, 50.0], &[], &none))
            .unwrap();
        let w2 = h
            .eval("wiggle(2, 10)", &input(0.3, &[100.0, 50.0], &[], &none))
            .unwrap();
        let w3 = h
            .eval("wiggle(2, 10)", &input(0.9, &[100.0, 50.0], &[], &none))
            .unwrap();
        assert_eq!(w1, w2);
        assert_ne!(w1, w3);
        assert!(
            (w1[0] - 100.0).abs() <= 10.0 && (w1[1] - 50.0).abs() <= 10.0,
            "{w1:?}"
        );
        // A decaying shake settles.
        let late = h
            .eval("shake(40, 15, 0.2)", &input(3.0, &[0.0], &[], &none))
            .unwrap();
        assert!(late[0].abs() < 0.01, "{late:?}");
    }

    #[test]
    fn loops_read_the_animation_through_value_at() {
        let mut h = ScriptHost::new(Limits::default()).unwrap();
        // Keys at 0 s (0) and 1 s (10): linear.
        let at = |t: f64| vec![t.clamp(0.0, 1.0) * 10.0];
        let keys = [0.0, 1.0];
        let cycle = h.eval("loop()", &input(2.25, &[10.0], &keys, &at)).unwrap();
        assert!((cycle[0] - 2.5).abs() < 1e-9, "{cycle:?}");
        let pp = h
            .eval("loop('pingpong')", &input(1.25, &[10.0], &keys, &at))
            .unwrap();
        assert!((pp[0] - 7.5).abs() < 1e-9, "{pp:?}");
        let cont = h
            .eval("loop('continue')", &input(2.0, &[10.0], &keys, &at))
            .unwrap();
        assert!((cont[0] - 20.0).abs() < 0.5, "{cont:?}");
    }

    #[test]
    fn errors_and_budgets() {
        let mut h = ScriptHost::new(Limits {
            per_call: Duration::from_millis(30),
            ..Limits::default()
        })
        .unwrap();
        let none = |_: f64| vec![];
        let syntax = h
            .eval("value +", &input(0.0, &[1.0], &[], &none))
            .unwrap_err();
        assert!(!syntax.0.is_empty());
        let thrown = h
            .eval(
                "(function(){ throw new Error('nope') })()",
                &input(0.0, &[1.0], &[], &none),
            )
            .unwrap_err();
        assert!(thrown.0.contains("nope"), "{thrown}");
        let wrong = h
            .eval("'text'", &input(0.0, &[1.0], &[], &none))
            .unwrap_err();
        assert!(wrong.0.contains("number"));
        let started = Instant::now();
        let slow = h
            .eval(
                "var i = 0; while (true) { i++; } return i;",
                &input(0.0, &[1.0], &[], &none),
            )
            .unwrap_err();
        assert!(slow.0.contains("longer than"), "{slow}");
        assert!(started.elapsed() < Duration::from_secs(2));
        let hog = h
            .eval(
                "var a = []; while (true) a.push(new Array(100000).fill(1)); return 0;",
                &input(0.0, &[1.0], &[], &none),
            )
            .unwrap_err();
        assert!(!hog.0.is_empty());
        // The host still works afterwards.
        assert_eq!(
            h.eval("value + 1", &input(0.0, &[1.0], &[], &none))
                .unwrap(),
            [2.0]
        );
    }
}
