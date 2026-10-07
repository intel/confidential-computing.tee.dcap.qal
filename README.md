Intel&reg; Data Center Attestation Primitives: Quote Appraisal Library
======================================================================

Introduction
-------
The Quote Appraisal Library (Intel&reg; DCAP QAL) evaluates an Intel&reg; Software Guard Extensions
(Intel&reg; SGX) / Intel&reg; Trust Domain Extensions (Intel&reg; TDX) *quote verification
result* against appraisal policies and produces a signed appraisal result token.

QAL is the policy-evaluation engine only. It does not fetch collateral, does not
talk to a Provisioning Certificate Caching Service (PCCS), and does not depend on
a particular host runtime: everything it needs is passed in by its caller. The
same sources build both an untrusted host library and an Intel&reg; SGX enclave
component (the Quote Appraisal Enclave, QAE).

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
| `qal_core/` | OPA/WebAssembly evaluation layer (policy execution) |
| `qal_core/opa_engine/` | `qal_script.rego` and `wasm_buf.h`, the WebAssembly module it compiles to |
| `qal_token/` | JWT layer: appraisal input assembly, result token authentication |
| `common/` | Shared helpers: EC key handling, diagnostics |
| `include/` | Public headers |

Dependencies
-------
* [RapidJSON](https://github.com/Tencent/rapidjson) - JSON parsing and emission
* [jwt-cpp](https://github.com/Thalhammer/jwt-cpp) - JWT handling
* [WebAssembly Micro Runtime](https://github.com/bytecodealliance/wasm-micro-runtime) - OPA policy execution
* OpenSSL, or [Intel&reg; SGX SSL](https://github.com/intel/intel-sgx-ssl) for the enclave build
* Intel&reg; SGX SDK (enclave build)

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
