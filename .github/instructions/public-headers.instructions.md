---
description: "Rules for the public C interface of the Intel DCAP QAL: C-ABI stability, error reporting, ownership, and the SGX SDK version split."
applyTo: "include/*.h"
---
# Public header guidance

Everything in `include/` is an external interface consumed from C, C++ and Rust
(via FFI) by callers this repository does not control. Treat it as a published
contract.

## Contract

- Declarations live inside `extern "C"` and use C-compatible types only.
- Functions report failure through `quote3_error_t`; the return value is the
  error channel, not an out-parameter convention.
- Ownership is explicit: anything the library allocates for the caller has a
  matching release function (`tee_appraise_verification_token` /
  `tee_free_appraisal_token`). A new allocating entry point needs its counterpart
  in the same header.
- Do not expose C++ types, templates, exceptions, or anything whose layout
  depends on the compiler or standard library in use.

## Backward compatibility

Existing symbols and structure layouts should stay stable. Prefer adding a new
`_ex`-style entry point — the pattern `tee_authenticate_appraisal_result` /
`tee_authenticate_appraisal_result_ex` already establishes this — over changing
an existing signature. An intentional break must be called out explicitly in the
pull request so reviewers can weigh the downstream impact.

DCAP consumes this interface: `sgx_dcap_qal.lds` exports exactly these names from
`libsgx_dcap_qal.so`. A change here is therefore a change to someone else's build,
and should arrive with a linked pull request in the DCAP repository. Flag its
absence.

## The SGX SDK version split

`wrapped_sgx_dcap_qal.h` exists because `sgx_dcap_qal_types.h` ships only with
SGX SDK ≥ 2.29, while SDK ≤ 2.28 carried a self-contained `sgx_dcap_qal.h`. The
wrapper uses `__has_include` to pick the right variant so the build does not
depend on which SDK happens to be installed.

It is a deliberate, documented, temporary proxy. Don't propose collapsing or
removing it without addressing SDK ≤ 2.28 consumers — and if the proposal is to
drop that support, say so plainly rather than presenting it as a cleanup.

## Headers must compile cleanly for consumers

A downstream caller may compile these headers at a newer language standard than
this repository targets, and with its own warning set. Keep them self-contained,
free of non-standard extensions, and tolerant of being included first in a
translation unit.
