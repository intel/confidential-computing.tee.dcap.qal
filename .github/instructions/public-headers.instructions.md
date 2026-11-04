---
description: "Rules for the public C interface of the Intel DCAP QAL: C-ABI stability, error reporting, ownership, and where the shared types come from."
applyTo: "include/*.h"
---
# Public header guidance

Everything in `include/` is an external interface consumed from C, C++ and Rust
(via FFI) by callers this repository does not control. Treat it as a published
contract.

## Contract

- Declarations live inside `extern "C"` and use C-compatible types only.
- Functions report failure through `qal_error_t` (`qal_error.h`); the return
  value is the error channel, not an out-parameter convention. Its values equal
  the `quote3_error_t` codes of the same meaning, because DCAP passes them on to
  its callers by a cast. A new code needs a value that does not already mean
  something else in `quote3_error_t`.
- Ownership is explicit: anything the library allocates for the caller has a
  matching release function. A new allocating entry point needs its counterpart
  in the same header.
- Do not expose C++ types, templates, exceptions, or anything whose layout
  depends on the compiler or standard library in use.

## Backward compatibility

Existing symbols and structure layouts should stay stable. Prefer adding a new
`_ex`-style entry point over changing an existing signature. An intentional break
must be called out explicitly in the pull request so reviewers can weigh the
downstream impact.

DCAP consumes this interface, so a change here is a change to someone else's
build and should arrive with a linked pull request in the DCAP repository. Flag
its absence.

## Shared types

The appraisal types (`tee_policy_bundle_t` and friends) come from
`<sgx_dcap_qal_types.h>` in the SGX SDK (2.29 or newer). Include it directly;
the appraisal API built on them (`sgx_dcap_qal.h`) belongs to DCAP, not here.

## Headers must compile cleanly for consumers

A downstream caller may compile these headers at a newer language standard than
this repository targets, and with its own warning set. Keep them self-contained,
free of non-standard extensions, and tolerant of being included first in a
translation unit.
