Intel(R) SGX Quote Appraisal Library (QAL)
================================================

Introduction
-------
The Quote Appraisal Library (QAL) evaluates an Intel(R) Software Guard Extensions
(Intel(R) SGX) / Intel(R) Trust Domain Extensions (Intel(R) TDX) *quote verification
result* against appraisal policies and produces a signed appraisal result token.

QAL is the policy-evaluation engine only. It does not fetch collateral, does not
talk to a Provisioning Certificate Caching Service (PCCS), and does not depend on
a particular host runtime: everything it needs is passed in by its caller. The
same sources build both an untrusted host library and an Intel(R) SGX enclave
component (the Quote Appraisal Enclave, QAE).

Layout
-------
| Directory | Contents |
| --- | --- |
| `qal_core/` | OPA/WebAssembly evaluation layer (policy execution) |
| `qal_token/` | JWT layer: appraisal input assembly, result token authentication |
| `common/` | Shared helpers: EC key handling, diagnostics |
| `include/` | Public headers |
| `opa_bin/` | `qal_script.rego` - the OPA policy program |

Dependencies
-------
* [RapidJSON](https://github.com/Tencent/rapidjson) - JSON parsing and emission
* [jwt-cpp](https://github.com/Thalhammer/jwt-cpp) - JWT handling
* [WebAssembly Micro Runtime](https://github.com/bytecodealliance/wasm-micro-runtime) - OPA policy execution
* OpenSSL, or [Intel(R) SGX SSL](https://github.com/intel/intel-sgx-ssl) for the enclave build
* Intel(R) SGX SDK (enclave build)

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
