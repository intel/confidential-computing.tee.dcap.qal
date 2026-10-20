---
description: "Conventions for the two-flavor Make build (untrusted host library and trusted enclave library) in the Intel DCAP QAL."
applyTo: "**/Makefile,external/*.sh"
---
# Build system guidance

The build is plain GNU Make, driven by the root `Makefile`, which delegates
per-component compilation to `qal_core/Makefile` and `qal_token/Makefile` by
passing `*_OUTDIR` and `*_CXXFLAGS` down. Keep that shape: the component
makefiles compile objects, the root makefile owns flags, output layout and
archiving.

## Two flavors from one source set

| | untrusted | trusted (enclave) |
|---|---|---|
| target | `make` / `make untrusted` | `make trusted` |
| output | `build/libqal_untrusted.a` | `build/trusted/libqal_trusted.a` |
| standard | C++14 — a default (`?=`), see below | **C++11** |
| headers | host toolchain | SGX `tlibc` / `libcxx`, Intel® SGX SSL |
| marker | — | `-DBUILD_QAE` |

A flag added to only one flavor silently changes what the two libraries are. When
reviewing a change to `QAL_CXXFLAGS` or `TRUSTED_CXXFLAGS`, ask whether it should
apply to both. The shared warning set (`QAL_WARN`) is deliberately used by both —
keep it that way.

Only the enclave standard is a property of this repository. `QAL_CXXFLAGS` is an
overridable default for a standalone build; DCAP supplies its own flags when it
compiles these sources, so don't treat C++14 as a guarantee the untrusted code
gets.

## Things that are intentional, not accidental

- **`check-sgx-sdk` runs before the trusted build.** It produces a readable error
  instead of a wall of missing-header diagnostics. Don't remove it when
  restructuring targets.
- **`prepare` is idempotent by inspection.** The `jwt-cpp` patch is applied only
  when `grep -c SGX_JWT` finds nothing, and Intel® SGX SSL is fetched only when
  its header is absent. Preserve that property; a `prepare` that re-patches on
  every invocation will fail on the second run.
- **RapidJSON is vendored, not a submodule.** `check-rapidjson` invokes
  `external/check_rapidjson.sh` to detect drift from the DCAP QVL tree. Treat a
  failure as a real signal.
- **Paths are resolved from the makefile's own location** (`lastword
  $(MAKEFILE_LIST)`), so the build works wherever the repository is checked out
  and when it is consumed as a submodule. Don't introduce assumptions about the
  current working directory.
- **`common/test/Makefile` has a host-tree fallback.** When this repository is a
  submodule its own `external/` is empty, so `GTEST_SRC` and `JWT_ROOT` fall back
  to the consumer's pinned revisions. Changes to dependency paths need to keep
  both cases working.
- **`test` is an alias for `run`** because DCAP's `appraisal/qal` makefile invokes
  that target name. Renaming it breaks the consumer. The root makefile delegates
  to the same target, so `make test` works from either level.

## Preferences

- Keep variables overridable (`?=`) where a consumer may need to inject a value,
  and immediate (`:=`) where the value is derived internally.
- Declare phony targets in `.PHONY`.
- Prefer order-only prerequisites (`| $(OUTDIR)`) for directory creation over
  `mkdir -p` scattered through recipes.
