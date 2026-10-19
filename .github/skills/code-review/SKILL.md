---
name: code-review
description: Review guidance for the Intel(R) DCAP Quote Appraisal Library — where the trusted/untrusted split is, which artifacts are generated rather than written, what moves the enclave measurement, and what is noise. Use when reviewing a pull request in this repository.
---

# Reviewing the Intel(R) DCAP Quote Appraisal Library

This repository holds the appraisal engine: it evaluates a quote verification
result against a policy and produces a signed appraisal result token.
Reviews here are weighted toward **correctness of the policy decision** and
**not breaking the enclave build**, in that order.

Start from [CONTRIBUTING.md](../../../CONTRIBUTING.md) and
[SECURITY.md](../../../SECURITY.md), plus the repo-wide guidance in
`.github/copilot-instructions.md` and `.github/instructions/*.instructions.md`.
[README.md](../../../README.md) describes the layout and links the Appraisal
Engine Developer Guide.

## What is here, and what deliberately is not

Intel(R) SGX DCAP consumes this repository as the `QuoteVerification/QAL`
submodule. The split is not arbitrary:

- **Here**: the engine itself — the WebAssembly/OPA evaluation
  (`qal_core/`), the token handling (`qal_token/`), shared support code
  (`common/`), and the public C interface (`include/`).
- **In DCAP**: everything that binds the engine to its host — `appraisal.cpp`,
  the QAE wrappers and OCALLs, the linker script, and the packaging.

A change that needs a new OCALL or a new DCAP-side symbol is not complete in
this repository alone. Say so, and link the DCAP-side change.

## Two trust domains — establish which one you are in first

| Domain | Built as | Review posture |
| --- | --- | --- |
| **Trusted** (inside the enclave) | `libqal_trusted.a`, `-DBUILD_QAE`, **C++11**, `-nostdinc++ -ffreestanding`, against the SGX SDK `tlibc`/`libcxx` and Intel(R) SGX SSL | Every input crossing the boundary is attacker-controlled. Demand bounds checks, no reliance on libc the trusted subset lacks. |
| **Untrusted** (host side) | `libqal_untrusted.a`, the default target, against the host toolchain | More room for manoeuvre, still security-relevant: it decides whether an attestation result is acceptable. |

Almost everything compiles into both domains: `common/ec_key.cpp`, all of
`qal_core/` and all of `qal_token/`. That code must compile as C++11 — the
standard the enclave build pins. A newer construct builds fine in the default
target and only breaks the enclave build, which is the slower half of the
feedback loop.

`common/qal_trace.cpp` is the exception: it is untrusted‑only, so a host‑only
change there is not bound by that ceiling.

The untrusted standard is not fixed by this repository: the Makefile only sets
a default, which DCAP overrides when building QAL as a submodule.

Check which domain a file is reachable from before judging it. `BUILD_QAE`
gates functionality in `qal_core/opa_wasm.cpp`, `qal_core/opa_builtins.cpp`
and `common/qal_common.h`.

## The policy is a generated artifact

`qal_core/opa_engine/` holds both `qal_script.rego` — the policy source — and
`wasm_buf.h`, the WebAssembly module it compiles to. The engine executes the
**compiled** form; the `.rego` is not read at runtime.

Editing the `.rego` alone therefore changes nothing, and the two can drift
apart silently. There is no regeneration step in this repository, so a policy
change has to arrive with evidence that the artifact was rebuilt from the
source in the same pull request.

See [references/policy-change.md](references/policy-change.md) when a change
touches either file.

## Changes to trusted code move the measurement

The enclave build carries no `-DNDEBUG`, so `assert()` is live in the enclave,
and `assert` embeds `__FILE__` in `.rodata`. RapidJSON's internal assertions
do the same. Two consequences:

- A trusted-code change re-baselines `MRENCLAVE`. That is legitimate, but it
  invalidates every pinned measurement downstream, so it belongs in the pull
  request description rather than being discovered later.
- The measurement is sensitive to **source paths and layout**, not only to
  code. A change that only moves lines can shift it.

Do not treat a changed measurement as evidence of a defect, and do not treat
an unchanged one as evidence that trusted behaviour is unchanged.

## Vendored dependencies are pinned deliberately

- **RapidJSON is vendored in-tree, not a submodule**, because the same tree is
  shared with the DCAP QVL. `external/check_rapidjson.sh` compares it against
  `external/rapidjson.sha256` and fails loudly on drift. A change that works
  around that check instead of re-syncing both trees is wrong.
- **jwt-cpp is patched** by the `prepare` target with
  `external/0001-Add-a-macro-to-disable-time-support-in-jwt-for-SGX.patch`,
  because the enclave libc has no `std::chrono`. A jwt-cpp bump has to be
  checked against that patch still applying.
- **WAMR** is a submodule; a bump changes the interpreter that executes the
  policy, so treat it as a change to the evaluation path.

## Compatibility limits

- The public C ABI is `include/sgx_dcap_qal.h`: `extern "C"`, returning
  `quote3_error_t`. Adding a field to a public struct or changing a signature
  is a break. An intentional break must be called out explicitly; where the
  author has already documented it, say so and move on.
- `wrapped_sgx_dcap_qal.h` exists because `sgx_dcap_qal_types.h` only ships
  with SGX SDK >= 2.29, and it resolves the variant with `__has_include`. It is
  a deliberate, temporary proxy — do not suggest collapsing it without
  addressing SDK <= 2.28 consumers.
- The language ceiling for anything reachable from the trusted build is
  **C++11**.

## Tests

`common/test/` carries a gtest-based unit layer, run with
`make -C common/test run`.

- Recommend tests for a code change, and be specific about what the test
  should cover rather than asking for one in the abstract.
- A change to policy semantics or to token handling without a test invites the
  same defect back; say what the test should assert.
- Build-system changes are the exception — the bar there is that both flavors
  still build.

## Do not spend review budget on

- Style nits in a file that is already internally consistent.
- Restating what the makefiles already comment: they document their own
  non-obvious choices, and repeating that in review adds nothing.
- Re-reporting a finding the author has already answered with measurements,
  unless you can point at a specific error in those measurements.

## Severity

Reserve **High** for a defect that changes an appraisal outcome, a memory-safety
or validation defect reachable from the enclave build, or a break of the public
C ABI. Build hygiene, naming and comment wording are **Low**.

If you suspect a genuine vulnerability, do not describe it in detail in a public
review comment — follow [SECURITY.md](../../../SECURITY.md).
