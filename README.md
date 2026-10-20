Intel&reg; Data Center Attestation Primitives: Quote Appraisal Library
======================================================================

Introduction
-------
The Quote Appraisal Library (Intel&reg; DCAP QAL) evaluates an Intel&reg; Software Guard Extensions
(Intel&reg; SGX) / Intel&reg; Trust Domain Extensions (Intel&reg; TDX) *quote verification
result* against appraisal policies and produces a signed appraisal result token.

QAL is the policy-evaluation engine only. It does not fetch collateral, does not
talk to a [Provisioning Certificate Caching Service (PCCS)](https://github.com/intel/confidential-computing.tee.dcap.pccs/), and does not depend on
a particular host runtime: everything it needs is passed in by its caller. The
same sources build both an untrusted host library and an Intel&reg; SGX enclave
component (the Quote Appraisal Enclave, QAE).

> [!NOTE]
> ### :jigsaw: This repository is the extracted Intel<sup>&reg;</sup> DCAP Quote Appraisal Library
> 
> Starting with [release 1.28](https://github.com/intel/confidential-computing.tee.dcap/releases/tag/DCAP_1.28), the _Quote Appraisal Library_ sources were split out of the consolidated [:octocat: confidential-computing.tee.dcap](https://github.com/intel/confidential-computing.tee.dcap) project (previously under `QuoteVerification/QAL/`) and are vendored back there as the `QuoteVerification/QAL` submodule.[^qal-split]
>  - The `qal-extraction-1.28` *tag* captures the same source state ([:label: DCAP](https://github.com/intel/confidential-computing.tee.dcap/tree/qal-extraction-1.28) ↔ [:label: DCAP QAL](https://github.com/intel/confidential-computing.tee.dcap.qal/tree/qal-extraction-1.28)) at split.

[^qal-split]: This is a source-layout change only: the consolidated build is unchanged and the released packages, installers and download locations are not affected.

**Related Projects**

The [Intel&reg; SGX Data Center Attestation Primitives (DCAP)](https://github.com/intel/confidential-computing.tee.dcap)
project builds this engine twice from these same sources: as the trusted component of the
Quote Appraisal Enclave (`libsgx_qae.signed.so`), and as the untrusted appraisal library
(`libsgx_dcap_qal.so`) that the DCAP Quote Verification Library
(`libsgx_dcap_quoteverify.so`) links against. DCAP also supplies everything this engine
deliberately does not do itself — collateral retrieval, PCCS access and the default
platform policy.

Layout
-------
| Directory | Contents |
| --- | --- |
| [`qal_core/`](qal_core/README.md) | OPA/WebAssembly evaluation layer (policy execution) |
| `qal_core/opa_engine/` | `qal_script.rego` and `wasm_buf.h`, the WebAssembly module it compiles to |
| [`qal_token/`](qal_token/README.md) | JWT layer: appraisal input assembly, result token authentication |
| [`common/`](common/README.md) | Shared helpers: EC key handling, diagnostics |
| [`include/`](include/README.md) | Public headers |
| [`external/`](external/README.md) | Third-party dependencies: submodules plus vendored RapidJSON |

Dependencies
-------
* [RapidJSON](https://github.com/Tencent/rapidjson) - JSON parsing and emission
* [jwt-cpp](https://github.com/Thalhammer/jwt-cpp) - JWT handling
* [WebAssembly Micro Runtime](https://github.com/bytecodealliance/wasm-micro-runtime) - OPA policy execution
* OpenSSL, or [Intel&reg; SGX SSL](https://github.com/intel/intel-sgx-ssl) for the enclave build
* [Intel&reg; SGX SDK](https://github.com/intel/confidential-computing.sgx.sdk) (enclave build)

Integration
-------
Two integration points let the embedder keep control of policy and diagnostics:

* **Default platform policy is an input.** `construct_complete_json_parse()`
  reports the `fmspc` and whether a default platform policy is needed; the caller
  fetches it and hands it to `construct_complete_json_finalize()`. Passing `NULL`
  selects the built-in strict policy.
* **Diagnostics are routed through `qal_set_logging_callback()`.** Without a
  callback QAL writes to stdout/stderr, and logs nothing at `QAL_LOG_NONE`.

License
-------
See [License.txt](License.txt) for details.

Contributing
-------
See [CONTRIBUTING.md](CONTRIBUTING.md) for details.

Documentation
-------------
- [Intel&reg; DCAP Appraisal Engine Developer Guide](https://download.01.org/intel-sgx/latest/dcap-latest/linux/docs/Intel_DCAP_Appraisal_Engine_Developer_Guide_for_Linux.pdf)
  — appraisal policy authoring, the appraisal flow, and the appraisal result token
- [Intel&reg; SGX DCAP release documents](https://download.01.org/intel-sgx/latest/dcap-latest/linux/docs/)
  — the full DCAP documentation set, including the quote verification guides
