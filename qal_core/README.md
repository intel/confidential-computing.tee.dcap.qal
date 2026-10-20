# qal_core

Policy evaluation: the Open Policy Agent engine, compiled to WebAssembly and run
through WAMR, that turns an appraisal input into a verdict.

- `opa_wasm.*` — the engine itself
- `opa_helper.*` — WAMR glue for the OPA ABI
- `opa_builtins.*` — host functions callable from the policy
- `opa_engine/` — the Rego policy and the WebAssembly module built from it; see
  its own README for how `wasm_buf.h` is generated
