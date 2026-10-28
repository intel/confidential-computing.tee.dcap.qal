# include

QAL's public headers.

The appraisal API applications call (`sgx_dcap_qal.h`, exported from
`libsgx_dcap_qal.so`) is Intel(R) SGX DCAP's: DCAP declares and implements it on
top of this engine. The engine sources take the shared types from
`<sgx_dcap_qal_types.h>`, which ships with Intel(R) SGX SDK 2.29 or newer.
