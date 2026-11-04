/*
 * Copyright(c) 2026 Intel Corporation
 *
 * SPDX-License-Identifier: BSD-3-Clause
 */

/**
 * @file qal_error.h
 * @brief Status codes returned by the QAL API.
 *
 * Each value equals the quote3_error_t code of the same meaning in
 * <sgx_ql_lib_common.h>, so a caller that reports QAL results as quote3_error_t
 * can convert them with a cast. The values are part of the interface and do not
 * change.
 */

#ifndef _QAL_ERROR_H_
#define _QAL_ERROR_H_

typedef enum _qal_error_t
{
    QAL_SUCCESS                   = 0x0000, /* SGX_QL_SUCCESS */
    QAL_ERROR_UNEXPECTED          = 0xE001, /* SGX_QL_ERROR_UNEXPECTED */
    QAL_ERROR_INVALID_PARAMETER   = 0xE002, /* SGX_QL_ERROR_INVALID_PARAMETER */
    QAL_ERROR_OUT_OF_MEMORY       = 0xE003, /* SGX_QL_ERROR_OUT_OF_MEMORY */
    QAL_ERROR_QUOTE_HASH_MISMATCH = 0xE072  /* SGX_QL_QUOTE_HASH_MISMATCH: the appraisal result
                                               was not produced for the input quote */
} qal_error_t;

#endif /* _QAL_ERROR_H_ */
