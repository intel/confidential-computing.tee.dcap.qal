# external

Third-party dependencies.

- `jwt-cpp`, `wasm-micro-runtime`, `gtest` — submodules
- `rapidjson` — vendored in-tree, verified against `rapidjson.sha256` by
  `check_rapidjson.sh`
- `prepare_sgxssl.sh` and the jwt-cpp patch — applied by `make prepare`, which
  `make trusted` already depends on (no need to run it separately)
