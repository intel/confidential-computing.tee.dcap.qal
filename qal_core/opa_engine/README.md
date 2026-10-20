# opa_engine

The Open Policy Agent (OPA) policy and its WebAssembly build artifact.

- `qal_script.rego` — the policy source, in Rego. Not read at runtime; kept here
  for review and provenance.
- `wasm_buf.h` — `qal_script.rego` compiled to WebAssembly via OPA and embedded
  as a byte array, loaded by `opa_wasm.cpp`.

## Regenerating `wasm_buf.h`

Needs OPA <= 0.59.x (the WASM target was removed in v0.60.0) — download
`opa_linux_amd64` from the [OPA releases page](https://github.com/open-policy-agent/opa/releases/tag/v0.59.0)
(the `_static` variant reports `WebAssembly: unavailable`), plus `xxd` and `tar`.
Run from this directory:

```bash
./opa build --target wasm \
  --entrypoint dcap/quote/appraisal/final_appraisal_result \
  qal_script.rego -o bundle.tar.gz
tar -xzf bundle.tar.gz /policy.wasm
{
  printf '/*\n * Copyright(c) 2011-2026 Intel Corporation\n *\n * SPDX-License-Identifier: BSD-3-Clause\n */\n#ifndef _WASM_BUF_H_\n#define _WASM_BUF_H_\n\n'
  xxd -i policy.wasm \
    | sed 's/unsigned char policy_wasm\[\]/unsigned char g_wasm_buf[]/' \
    | sed 's/unsigned int policy_wasm_len/unsigned int g_wasm_size/'
  printf '\n#endif\n'
} > wasm_buf.h
rm bundle.tar.gz policy.wasm
```

The entrypoint is the `final_appraisal_result` rule in `package dcap.quote.appraisal`.
Verified: this reproduces the exact same `opa_builtin0`-`opa_builtin4` and
`opa_abort` import signatures as the committed file, across OPA 0.56.0-0.59.0;
the module's exact bytes can still differ between build hosts/toolchains
(OPA's internal wasm-opt step), but the result is functionally equivalent.
Commit the regenerated `wasm_buf.h` together with any `qal_script.rego` change.
