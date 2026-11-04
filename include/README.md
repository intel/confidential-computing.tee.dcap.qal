# include

QAL's public headers.

The appraisal API applications call (`sgx_dcap_qal.h`, exported from
`libsgx_dcap_qal.so`) is Intel(R) SGX DCAP's: DCAP declares and implements it on
top of this engine. The engine sources take the shared types from
`<sgx_dcap_qal_types.h>`, which ships with Intel(R) SGX SDK 2.29 or newer.

For the component that hosts the engine (the untrusted appraisal library and
the Quote Appraisal Enclave), linked statically and not exported from
`libsgx_dcap_qal.so`:

- `qal_engine.h` — the two appraisal phases (`qal_appraisal_parse` /
  `qal_appraisal_evaluate`), result authentication, and the JWT form check
- `qal_logging.h` — log levels and `qal_set_logging_callback()` (host build only)
- `qal_error.h` — `qal_error_t`, the status the API returns; each value equals
  the `quote3_error_t` code of the same meaning
