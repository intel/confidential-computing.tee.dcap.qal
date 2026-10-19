# Reviewing a policy change

Apply this checklist when a change touches either half of the policy pair in
`qal_core/opa_engine/`:

- `qal_script.rego` — the Open Policy Agent policy source; or
- `wasm_buf.h` — the WebAssembly module the engine actually executes.

The engine loads the compiled module. The `.rego` is not read at runtime, so
the two can disagree without anything failing to build.

## The two must move together

A change to `qal_script.rego` alone has **no effect at runtime**. A change to
`wasm_buf.h` alone changes behaviour with no reviewable source.

Neither half is reviewable on its own:

- `wasm_buf.h` is a byte array. Reviewing its diff is not possible, so the
  `.rego` diff is the only description of what changed.
- The `.rego` diff is only trustworthy if the artifact beside it was rebuilt
  from exactly that source.

Treat a pull request that moves one without the other as incomplete unless it
explains why.

## Regeneration is not in this repository

There is no make target, script or documented procedure here that rebuilds
`wasm_buf.h` from `qal_script.rego`. The toolchain lives outside the
repository.

Because the step cannot be reproduced from a clean checkout, require the pull
request to state how the artifact was produced — which toolchain and version —
rather than assuming the author ran the right thing.

## What to check

1. Both files changed, or the description says why only one did.
2. The `.rego` diff describes a policy decision, and the description says what
   outcome changes: which inputs are newly accepted, newly rejected, or
   evaluated differently.
3. The regenerated `wasm_buf.h` still begins with the WebAssembly magic
   (`0x00 0x61 0x73 0x6d`) and a version word — a truncated or mis-generated
   artifact can still compile as C.
4. Tests cover the changed decision, not only that evaluation still runs.
5. The WAMR submodule revision is unchanged, or the bump is in scope and
   explained — the interpreter and the module are reviewed together.

## Consequences beyond this repository

The policy is compiled into both the library and the Quote Appraisal Enclave,
so a policy change is also a change to trusted code: it re-baselines
`MRENCLAVE`. Say so in the description.

Downstream consumers pin appraisal outcomes. A change that makes a previously
accepted quote fail, or the reverse, is a behavioural break for them even when
no interface changed — call it out explicitly rather than leaving it to be
discovered.
