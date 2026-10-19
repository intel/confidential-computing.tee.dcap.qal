# Intel® DCAP Quote Appraisal Library (QAL) — Copilot instructions

These notes orient automated assistance and code review for this repository. They
are **guidance, not gates** — favor them, but use judgment, and never block a
contribution solely because a suggestion here isn't met.

## What this repository is

The Intel® DCAP Quote Appraisal Library (QAL) — the appraisal engine that evaluates
an Intel® SGX or Intel® TDX quote verification result against a policy and produces
a signed appraisal result token. It provides the library behind `libsgx_dcap_qal.so`
and the Quote Appraisal Enclave (QAE). See [README.md](../README.md) for the
overview and [CONTRIBUTING.md](../CONTRIBUTING.md) for contribution rules.

The same code is **used** in two trust domains rather than split between them; keep
the distinction in mind when reviewing, and apply the stricter bar to anything that
reaches the enclave:

- **Trusted** — runs inside the enclave (`libqal_trusted.a`, selected by
  `-DBUILD_QAE`). Built as **C++11** against the SGX SDK's `tlibc`/`libcxx` and
  [Intel® SGX SSL](https://github.com/intel/intel-sgx-ssl), which supplies OpenSSL
  inside the enclave. Treats all input crossing the boundary as untrusted, and must
  be tight.
- **Untrusted** — host‑side code (`libqal_untrusted.a`, the default target), built
  against the host toolchain. More room for manoeuvre than trusted code, but still
  security‑relevant.

`common/ec_key.cpp`, `qal_core/` and `qal_token/` compile into both domains, so
**that code must compile as C++11**, the standard the enclave build pins; a newer
construct builds fine in the default target and only breaks the enclave build.
`common/qal_trace.cpp` is untrusted‑only and not bound by that ceiling. The
untrusted standard is not fixed by this repository — the Makefile only sets a
default, which DCAP overrides when it builds QAL as a submodule.
`qal_core/opa_wasm.cpp`,
`qal_core/opa_builtins.cpp` and `common/qal_common.h` each gate functionality on
`BUILD_QAE`; anything reachable with it defined runs inside the enclave and must
treat every input crossing the boundary as attacker‑controlled.

This repository was extracted from
[Intel® SGX DCAP](https://github.com/intel/confidential-computing.tee.dcap) and is
consumed back there as the `QuoteVerification/QAL` submodule, built from
[`QuoteVerification/appraisal/qal`](https://github.com/intel/confidential-computing.tee.dcap/tree/main/QuoteVerification/appraisal/qal),
which holds the DCAP-side wrappers. DCAP supplies the Quote Verification Library
(QVL) that produces the input this engine appraises — consult that repository for
the big‑picture, cross‑component context. The enclave itself is assembled by DCAP
([`ae/qae`](https://github.com/intel/confidential-computing.tee.dcap/tree/main/ae/qae)),
so enclave signing and any build‑hardening flags live there, not here.
History from before the extraction is reachable through the `ref_DCAP_*` tags.

## How an appraisal flows through

1. **Input** — a Verification Result Token (JWT) produced by the DCAP Quote
   Verification Library. Checking it for internal consistency is part of the job.
2. **Policy input** — one or more Quote Appraisal Policies, each a signed JWT
   (`p_qaps`), authored outside this repository.
3. **Evaluation** — an Open Policy Agent policy compiled to WebAssembly and
   embedded in the library (`qal_core/opa_engine/wasm_buf.h`), executed by WAMR.
   The Rego source sits beside it but is not read at runtime — see
   [the policy-change reference](skills/code-review/references/policy-change.md).
4. **Output** — an Appraisal Result Token (JWT).

**The signature on the output token is not a trust anchor.** On the host path the
token is emitted with `algorithm::none`; inside the QAE the engine generates a fresh
P‑384 key pair per appraisal and embeds the public half in the token header
(`qal_core/opa_wasm.cpp`, in `OPAEvaluateEngine::start_eval`). The key is ephemeral
and unanchored, so the signature carries integrity and nothing more. `sgx_dcap_qal.h`
directs the caller to verify the QAE report and QAE identity through the Intel TVL
library instead — that report is produced on the DCAP side, not here. Review changes
in this area with that in mind.

`include/sgx_dcap_qal.h` declares the names DCAP exports from `libsgx_dcap_qal.so`
(its `sgx_dcap_qal.lds`), but the entry points are implemented on the DCAP side and
dispatch into this engine. The behaviour behind them is almost entirely here, so
check changes against the
[Appraisal Engine Developer Guide](https://download.01.org/intel-sgx/latest/dcap-latest/linux/docs/Intel_DCAP_Appraisal_Engine_Developer_Guide_for_Linux.pdf).

## Repository layout

- `include/` — the public C interface (`sgx_dcap_qal.h`) plus the
  `wrapped_sgx_dcap_qal.h` compatibility proxy.
- `common/` — shared support code: `ec_key` (key handling), `qal_trace` (host‑only
  tracing), `qal_common.h`; unit tests under `common/test/`.
- `qal_core/` — the policy evaluation engine: WebAssembly runtime glue (`opa_wasm`),
  OPA built‑ins (`opa_builtins`), helpers (`opa_helper`), and the Rego policy under
  `qal_core/opa_engine/`.
- `qal_token/` — appraisal result token handling: JSON (`qal_json`) and JWT
  signing/authentication (`qal_auth`), with `default_policies.h`.
- `external/` — third‑party dependencies: `jwt-cpp`, `wasm-micro-runtime` and
  `gtest` as submodules, RapidJSON vendored in‑tree.

## Building and testing

```bash
make                       # untrusted (default): build/libqal_untrusted.a
make trusted               # enclave flavor: needs SGX_SDK, runs `prepare` first
make -C common/test run    # unit tests
make check-rapidjson       # verify the vendored RapidJSON has not drifted
```

The makefiles comment their own non‑obvious choices; three of those have review
implications worth repeating here:

- A `jwt-cpp` bump has to be checked against
  `external/0001-Add-a-macro-to-disable-time-support-in-jwt-for-SGX.patch`, which
  `prepare` applies before the enclave build.
- RapidJSON is vendored rather than pinned as a submodule, and
  `external/check_rapidjson.sh` guards it — don't work around a drift failure.
- `common/test/Makefile` falls back to the host tree when this repository is built
  as a submodule; keep that fallback working.

## Contribution conventions

Follow [CONTRIBUTING.md](../CONTRIBUTING.md). In short:

- A PR should have a **single clear purpose**; keep commits small and atomic and
  squash fixups so merged history stays clean.
- **Every commit must be signed off** (DCO): `Signed-off-by: Name <email>` —
  `git commit -s`. Use a known identity.
- Match the **existing style** of the file you're editing; keep the license/
  copyright header intact on every source file. When you touch a file whose header
  still carries the full license text, consider migrating it to the short
  `SPDX-License-Identifier: BSD-3-Clause` form (other headers already use it), and
  keep the copyright line accurate for your contribution.
- Explain anything non‑obvious in comments, the commit message, or the PR
  description.
- **Follow responsible disclosure for security issues.** This is a widely‑deployed
  security product, so a vulnerability landing unscrutinised (without review and a
  fix ready) would put downstream users at risk — don't describe a suspected
  vulnerability in a public issue or PR; follow [SECURITY.md](../SECURITY.md).

For deeper or repository‑specific guidance, you may also consult any Git branch
named `README*/*` in this repository (if present) and a component's own
`README.md`.

## Code review

Keep automated review constructive and welcoming to new contributors. Frame
findings as suggestions with a brief rationale, prioritize correctness and
security of the trusted/untrusted boundary, and avoid nitpicking style that
already matches surrounding code. Beyond that:

- **Security first.** This library decides whether an attestation result is
  acceptable, and quotes, tokens, policies and collateral are all untrusted input:
  hold memory safety, defensive coding, and secure‑coding practices to a high bar —
  especially in trusted (in‑enclave) code.
- **Mind backward compatibility.** External interfaces should stay backward
  compatible and C‑ABI stable. API breaks are sometimes necessary but must be
  clearly documented; if a PR already calls a break out, flag it for reviewer
  attention and try to gauge the impact — but if it's already properly explained
  and analyzed, move on. A change to `include/` is a change to this module's public
  interface, so expect a companion pull request in DCAP that carries the usage —
  say so if none is linked.
- **Suggest modern improvements, don't insist.** Some code predates modern C++ and
  is C‑like. It's fine — encouraged — to propose safer, more modern constructs
  (especially during refactors), but don't be blocked by surrounding code being
  dated, and expect that the author may reasonably decline. Respect the **C++11**
  ceiling for anything reachable from the trusted build.
- **Internally modern, externally C.** Prefer modern, memory‑safe C++ in
  implementation; expose a portable C ABI at the boundary. This repository does not
  ship language wrappers of its own.
