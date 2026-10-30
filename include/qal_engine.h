/*
 * Copyright(c) 2026 Intel Corporation
 *
 * SPDX-License-Identifier: BSD-3-Clause
 */

/**
 * @file qal_engine.h
 * @brief Interface of the appraisal engine for the component that hosts it.
 *
 * sgx_dcap_qal.h is the interface an application calls. This header is the one
 * below it: what a component that hosts the engine itself needs, whether it runs
 * it in-process (the untrusted appraisal library) or inside an enclave (the Quote
 * Appraisal Enclave). It is linked statically into that host and is not exported
 * from libsgx_dcap_qal.so.
 *
 * Appraisal runs in two phases so the host can fetch the default platform policy
 * for the quote's FMSPC between them, by whatever means it has:
 *
 *     qal_appraisal_parse()     -> FMSPC, whether a default platform policy is needed
 *     (host fetches the policy, or passes NULL for the built-in strict one)
 *     qal_appraisal_evaluate()  -> appraisal result token
 *
 * The result token is a JWT. libqal_trusted.a signs it (ES384, with the ephemeral
 * public key in the header's jwk) so the QAE can bind it to its report;
 * libqal_untrusted.a emits it unsigned (alg=none), and qal_check_jwt_signed()
 * rejects such a token. Neither signature is a trust anchor.
 *
 * No declaration here exposes WebAssembly runtime, JWT or JSON library types.
 */

#ifndef _QAL_ENGINE_H_
#define _QAL_ENGINE_H_

#include <stdbool.h>
#include <stdint.h>
#include <time.h>
#include <sgx_ql_lib_common.h>
#include <sgx_dcap_qal_types.h>  // SGX SDK / libsgx-headers >= 2.29

/** Size of the FMSPC reported by qal_appraisal_parse(). */
#define QAL_FMSPC_SIZE 6
/** Upper bound for list_size in qal_authenticate_policy_owner(). */
#define QAL_MAX_POLICY_KEY_LIST_SIZE 256
/** Buffer size bounding one policy key string, terminator included. */
#define QAL_MAX_KEY_SIZE 4096

#if defined(__cplusplus)
extern "C" {
#endif

/**
 * Parsed appraisal input, carried from qal_appraisal_parse() to qal_appraisal_evaluate().
 *
 * Opaque. Created by qal_appraisal_parse(); always owned by the caller, who
 * releases it with qal_appraisal_ctx_free() whether or not it was evaluated.
 */
typedef struct qal_appraisal_ctx qal_appraisal_ctx_t;

/**
 * Parse a verification result token and the appraisal policies.
 *
 * @param p_verification_result_token NUL-terminated verification result token (JWT). Must not be NULL.
 * @param p_qaps                      qaps_count NUL-terminated appraisal policies (JWTs); no entry may be NULL.
 * @param qaps_count                  Number of entries in p_qaps; at least 1.
 * @param pp_ctx                      Must not be NULL. Set to NULL on entry; on success receives
 *                                    a new context, which the caller releases with
 *                                    qal_appraisal_ctx_free().
 * @param fmspc                       Optional (may be NULL); on success receives the FMSPC from
 *                                    the verification result token.
 * @param p_need_default_platform_policy Must not be NULL. On success set to true when no
 *                                    supplied policy covers the platform, so the default
 *                                    platform policy for fmspc applies.
 *
 * @return SGX_QL_SUCCESS, SGX_QL_ERROR_INVALID_PARAMETER, SGX_QL_ERROR_OUT_OF_MEMORY or
 *         SGX_QL_ERROR_UNEXPECTED. No context is allocated on failure.
 */
quote3_error_t qal_appraisal_parse(const uint8_t *p_verification_result_token,
                                   uint8_t **p_qaps,
                                   uint8_t qaps_count,
                                   qal_appraisal_ctx_t **pp_ctx,
                                   uint8_t fmspc[QAL_FMSPC_SIZE],
                                   bool *p_need_default_platform_policy);

/**
 * Evaluate the parsed input and sign the appraisal result.
 *
 * @param p_ctx                       Context from qal_appraisal_parse(); must not be NULL.
 *                                    Not freed by this call (release it with
 *                                    qal_appraisal_ctx_free()). Evaluation consumes the
 *                                    parsed input, so a context can be evaluated only once;
 *                                    a second call returns SGX_QL_ERROR_INVALID_PARAMETER.
 * @param p_default_platform_policy   Default platform policies for the FMSPC (comma-separated
 *                                    JWTs), or NULL for the built-in strict policy. Not retained.
 * @param default_platform_policy_size Size of p_default_platform_policy in bytes; ignored when
 *                                    it is NULL.
 * @param appraisal_check_date        Time the policies see as the current time, in seconds
 *                                    since the Epoch.
 * @param p_appraisal_result_token_size Must not be NULL. Set to 0 on entry; on success
 *                                    receives the token size, terminator included.
 * @param pp_appraisal_result_token   Must not be NULL. Set to NULL on entry; on success
 *                                    receives a NUL-terminated appraisal result token (JWT;
 *                                    signed by the trusted build only, see above), released
 *                                    with qal_free_appraisal_result_token().
 *
 * @return SGX_QL_SUCCESS, SGX_QL_ERROR_INVALID_PARAMETER, SGX_QL_ERROR_OUT_OF_MEMORY or
 *         SGX_QL_ERROR_UNEXPECTED.
 */
quote3_error_t qal_appraisal_evaluate(qal_appraisal_ctx_t *p_ctx,
                                      const uint8_t *p_default_platform_policy,
                                      uint32_t default_platform_policy_size,
                                      time_t appraisal_check_date,
                                      uint32_t *p_appraisal_result_token_size,
                                      uint8_t **pp_appraisal_result_token);

/** Release a context from qal_appraisal_parse(), evaluated or not. NULL is a no-op. */
void qal_appraisal_ctx_free(qal_appraisal_ctx_t *p_ctx);

/** Release a token from qal_appraisal_evaluate(). NULL is a no-op. */
void qal_free_appraisal_result_token(uint8_t *p_appraisal_result_token);

/**
 * Check which of the supplied policies an appraisal result was produced with.
 * p_quote may be NULL (quote_size 0) to skip the quote-hash check. *p_result is
 * set once the policies are evaluated, also if the quote-hash check then fails.
 */
quote3_error_t qal_authenticate_appraisal_result(const uint8_t *p_quote,
                                                 uint32_t quote_size,
                                                 const char *p_appraisal_result_token,
                                                 const tee_policy_bundle_t *p_policies,
                                                 tee_policy_auth_result_t *p_result);

/**
 * Check that the policies an appraisal result was produced with were signed by
 * keys in policy_key_list (at most QAL_MAX_POLICY_KEY_LIST_SIZE entries).
 * *p_result is set as for qal_authenticate_appraisal_result().
 */
quote3_error_t qal_authenticate_policy_owner(const uint8_t *p_quote,
                                             uint32_t quote_size,
                                             const char *p_appraisal_result_token,
                                             const char **policy_key_list,
                                             uint32_t list_size,
                                             tee_policy_auth_result_t *p_result);

/**
 * SGX_QL_SUCCESS when p_jwt is an ES384 JWT that verifies against the jwk in its
 * own header and carries a payload; SGX_QL_ERROR_INVALID_PARAMETER otherwise,
 * including for unsigned (alg=none) tokens. The jwk is not anchored, so this
 * checks integrity and form, not who signed.
 */
quote3_error_t qal_check_jwt_signed(const char *p_jwt);

#if defined(__cplusplus)
}
#endif

#endif /* _QAL_ENGINE_H_ */
