# external

Third-party dependencies.

- `jwt-cpp`, `wasm-micro-runtime`, `gtest` — submodules
- `rapidjson` — vendored in-tree, verified against `rapidjson.sha256` by
  `check_rapidjson.sh`
- `prepare_sgxssl.sh` and the jwt-cpp patch — applied by `make prepare`, which
  `make trusted` already depends on (no need to run it separately). The patch is
  applied to a copy under `$(OUTDIR)/jwt-cpp-sgx`; the submodule stays pristine.
  `prepare_sgxssl.sh` pins the Intel(R) SGX SSL / OpenSSL release DCAP uses and
  builds it here, unless the caller passes its own package as `SGX_SSL_DIR`.
