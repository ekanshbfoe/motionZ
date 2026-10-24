//! The ADR-0019 benchmark workload on V8 (benchmark only, never shipped): same prelude, same
//! wrapped expressions and the same native `__noise` / `__valueAt` as the QuickJS host.

use std::cell::Cell;
use std::collections::HashMap;
use std::sync::Once;
use std::time::Instant;

use mz_script::bench::{run, BenchResult, Engine};
use mz_script::{Input, ScriptHost, PRELUDE};

thread_local! {
    static VALUE_AT: Cell<Option<*const (dyn Fn(f64) -> Vec<f64> + 'static)>> = const { Cell::new(None) };
}

static INIT: Once = Once::new();

fn init() {
    INIT.call_once(|| {
        let platform = v8::new_default_platform(0, false).make_shared();
        v8::V8::initialize_platform(platform);
        v8::V8::initialize();
    });
}

pub struct V8 {
    isolate: v8::OwnedIsolate,
    context: v8::Global<v8::Context>,
    programs: HashMap<String, v8::Global<v8::Function>>,
}

fn noise(
    scope: &mut v8::HandleScope,
    args: v8::FunctionCallbackArguments,
    mut rv: v8::ReturnValue,
) {
    let x = args.get(0).number_value(scope).unwrap_or(0.0);
    let y = args.get(1).number_value(scope).unwrap_or(0.0);
    rv.set(v8::Number::new(scope, mz_model::noise::simplex2(x, y)).into());
}

fn value_at(
    scope: &mut v8::HandleScope,
    args: v8::FunctionCallbackArguments,
    mut rv: v8::ReturnValue,
) {
    let t = args.get(0).number_value(scope).unwrap_or(0.0);
    let v = VALUE_AT.with(|c| match c.get() {
        // SAFETY: set only for the duration of an `eval` call below.
        Some(p) => unsafe { (*p)(t) },
        None => Vec::new(),
    });
    let items: Vec<v8::Local<v8::Value>> = v
        .iter()
        .map(|x| v8::Number::new(scope, *x).into())
        .collect();
    rv.set(v8::Array::new_with_elements(scope, &items).into());
}

impl V8 {
    pub fn new() -> Self {
        init();
        let mut isolate = v8::Isolate::new(v8::CreateParams::default().heap_limits(0, 64 << 20));
        let context = {
            let scope = &mut v8::HandleScope::new(&mut isolate);
            let context = v8::Context::new(scope);
            let scope = &mut v8::ContextScope::new(scope, context);
            let global = context.global(scope);
            let key = v8::String::new(scope, "__noise").unwrap();
            let f = v8::Function::new(scope, noise).unwrap();
            global.set(scope, key.into(), f.into());
            let key = v8::String::new(scope, "__valueAt").unwrap();
            let f = v8::Function::new(scope, value_at).unwrap();
            global.set(scope, key.into(), f.into());
            let src = v8::String::new(scope, PRELUDE).unwrap();
            v8::Script::compile(scope, src, None)
                .unwrap()
                .run(scope)
                .unwrap();
            v8::Global::new(scope, context)
        };
        V8 {
            isolate,
            context,
            programs: HashMap::new(),
        }
    }
}

impl Default for V8 {
    fn default() -> Self {
        Self::new()
    }
}

impl Engine for V8 {
    fn name(&self) -> &str {
        "v8"
    }

    fn eval(&mut self, source: &str, input: &Input<'_>) -> Vec<f64> {
        let p: *const (dyn Fn(f64) -> Vec<f64> + '_) = input.value_at;
        // SAFETY: cleared before this function returns.
        let p: *const (dyn Fn(f64) -> Vec<f64> + 'static) = unsafe { std::mem::transmute(p) };
        VALUE_AT.with(|c| c.set(Some(p)));
        let scope = &mut v8::HandleScope::new(&mut self.isolate);
        let context = v8::Local::new(scope, &self.context);
        let scope = &mut v8::ContextScope::new(scope, context);
        let f = match self.programs.get(source) {
            Some(f) => v8::Local::new(scope, f),
            None => {
                let src = v8::String::new(scope, &ScriptHost::wrap(source)).unwrap();
                let f: v8::Local<v8::Function> = v8::Script::compile(scope, src, None)
                    .unwrap()
                    .run(scope)
                    .unwrap()
                    .try_into()
                    .unwrap();
                self.programs
                    .insert(source.to_owned(), v8::Global::new(scope, f));
                f
            }
        };
        let value: v8::Local<v8::Value> = if input.value.len() == 1 {
            v8::Number::new(scope, input.value[0]).into()
        } else {
            let items: Vec<v8::Local<v8::Value>> = input
                .value
                .iter()
                .map(|x| v8::Number::new(scope, *x).into())
                .collect();
            v8::Array::new_with_elements(scope, &items).into()
        };
        let keys: Vec<v8::Local<v8::Value>> = input
            .keys
            .iter()
            .map(|x| v8::Number::new(scope, *x).into())
            .collect();
        let args = [
            v8::Number::new(scope, input.time).into(),
            value,
            v8::Number::new(scope, input.index as f64).into(),
            v8::Number::new(scope, input.fps).into(),
            v8::Number::new(scope, input.duration).into(),
            v8::Number::new(scope, input.seed as f64).into(),
            v8::Array::new_with_elements(scope, &keys).into(),
        ];
        let undefined = v8::undefined(scope).into();
        let r = f.call(scope, undefined, &args);
        VALUE_AT.with(|c| c.set(None));
        let Some(r) = r else { return Vec::new() };
        if let Ok(a) = v8::Local::<v8::Array>::try_from(r) {
            (0..a.length())
                .filter_map(|i| a.get_index(scope, i).and_then(|x| x.number_value(scope)))
                .collect()
        } else {
            r.number_value(scope).into_iter().collect()
        }
    }

    fn memory_bytes(&self) -> u64 {
        let mut s = v8::HeapStatistics::default();
        // SAFETY: reads the isolate's statistics; no other borrow is live.
        let iso = &self.isolate as *const v8::OwnedIsolate as *mut v8::OwnedIsolate;
        unsafe { (*iso).get_heap_statistics(&mut s) };
        s.used_heap_size() as u64
    }
}

/// Starts V8 and runs the workload.
pub fn v8_bench() -> BenchResult {
    let started = Instant::now();
    let mut e = V8::new();
    let startup = started.elapsed();
    let mut r = run(&mut e);
    r.startup_ms = startup.as_secs_f64() * 1000.0;
    r
}

#[cfg(test)]
mod tests {
    #[test]
    fn v8_matches_quickjs() {
        let q = mz_script::bench::quickjs();
        let v = super::v8_bench();
        println!("{}", serde_json::to_string(&[&q, &v]).unwrap_or_default());
        assert_eq!(
            q.checksum, v.checksum,
            "both engines compute the same results"
        );
    }
}
