# include

The public C interface. Intel(R) SGX DCAP exports these names from
`libsgx_dcap_qal.so`; callers outside this repository consume them directly.

- `sgx_dcap_qal.h` — the interface; needs Intel(R) SGX SDK 2.29 or newer, which
  is where `<sgx_dcap_qal_types.h>` comes from
- `wrapped_sgx_dcap_qal.h` — picks the header above when available, otherwise
  falls back to the self-contained variant shipped with SGX SDK 2.28 and older
