---
description: "Security-minded guidance for the appraisal engine: WebAssembly/OPA evaluation, Rego policy, and appraisal result token handling."
applyTo: "qal_core/**/*.{c,cpp,h,hpp,rego},qal_token/**/*.{c,cpp,h,hpp},common/**/*.{c,cpp,h,hpp}"
---
# Appraisal engine guidance

This is the code that decides whether an attestation result is acceptable. A
defect here does not crash a program — it returns the wrong verdict. Review with
that consequence in mind.

## Everything arriving here is untrusted

Quotes, verification results, policies, JWTs and collateral all originate outside
the trust boundary, and in the enclave build they cross it. Parsing must be
defensive: validate lengths before use, bound every loop over external data,
reject rather than repair malformed input, and never let a parse failure fall
through to a permissive default.

Prefer failing closed. If a code path cannot establish that a policy was
satisfied, the result must not be "satisfied".

## The enclave build is the stricter one

Most code in these directories is compiled twice. Under `-DBUILD_QAE` it runs
inside the enclave, where the standard library is SGX's `tlibc`/`libcxx`, the
language level is **C++11**, and tracing is compiled away.

- That C++11 ceiling binds whatever the enclave build reaches: `common/ec_key.cpp`,
  all of `qal_core/` and all of `qal_token/`. A newer construct there builds fine
  in the default target and only breaks `make trusted`, which is the slower half
  of the feedback loop.
- Anything behind `#ifndef BUILD_QAE` is host-only. Adding host-only behavior to
  a shared function changes what the enclave does — check both sides.
- `common/qal_trace.*` is host-only by design and therefore not bound by that
  ceiling. Don't introduce logging that survives into the enclave, and never
  trace secret or attacker-influenced data.

## WebAssembly and policy evaluation

`qal_core/opa_engine/qal_script.rego` is the Open Policy Agent policy, compiled
to WebAssembly and executed through WAMR by `OPAEvaluateEngine`
(`opa_wasm.{h,cpp}`), with host functions supplied by `opa_builtins.cpp`.

- The WASM module is a sandbox boundary in its own right, and the built-ins are
  the only surface the policy can reach back through. Today that surface is
  deliberately narrow — time (`get_now_ns`, `get_ns_since_epoch`) and randomness
  (`get_rand_n`). Adding a built-in widens it: justify the need, and treat the
  arguments arriving from the policy as untrusted.
- `get_rand_n` has **two implementations** split on `BUILD_QAE` — the host one
  goes through `rdrand_cpuid`, the enclave one does not. A change to either must
  be evaluated against both.
- Appraisal time is caller-supplied (`start_eval(..., time_t
  appraisal_check_date, ...)`) and reaches the built-ins through the
  `__thread` global `g_current_time`. That is mutable global state feeding a
  security decision — changes to how it is set or read deserve close attention,
  and nothing here should silently fall back to the wall clock.
- `prepare_wasm()` sizes the WASM stack and heap (`DEFAULT_STACK_SIZE`,
  `DEFAULT_HEAP_SIZE`). Those bounds are what keeps a hostile policy from
  exhausting enclave memory; don't raise them casually.
- Keep the Rego policy readable and explicit. Appraisal logic belongs in the
  policy; the C++ side should evaluate it, not second-guess it.
- Changing policy semantics changes attestation outcomes for existing deployments.
  Call such a change out explicitly rather than folding it into a refactor.

## Token handling

`qal_token/` builds and authenticates the appraisal result token (JSON via
RapidJSON, JWT via `jwt-cpp`).

- Verify the signature on an **inbound** token — the verification result and the
  signed policies — before trusting any field of it. The token this library
  emits is the opposite case: its signature is not a trust anchor, so do not
  reason about it as if it were.
- Keep the signed payload and its envelope clearly separated; it should be
  obvious in review which bytes were covered by the signature.
- `default_policies.h` encodes defaults that become security policy. A change
  there is a behavior change, not a constant tweak.
- The `jwt-cpp` dependency is patched for the enclave (`SGX_JWT`, no
  `std::chrono`). Time-dependent token logic must work under that patch.

## Keep the warning set honest

Both flavors compile with `-Wconversion`, `-Wshadow`, `-Wcast-qual`,
`-Wcast-align` and friends. Silencing a diagnostic with a cast hides exactly the
class of bug — truncation, signedness, aliasing — that matters most in parsing
code. Prefer fixing the cause.
