/*
 * Copyright(c) 2026 Intel Corporation
 *
 * SPDX-License-Identifier: BSD-3-Clause
 */

// Published interface (include/qal_engine.h): argument checks at the
// interface, then the qal_token / qal_core internals. No exception crosses it.

#include "qal_engine.h"

#include <stdlib.h>
#include <string.h>
#include <string>

#include "opa_wasm.h"
#include "qal_auth.h"
#include "qal_json.h"

quote3_error_t qal_appraisal_parse(const uint8_t *p_verification_result_token,
                                   uint8_t **p_qaps,
                                   uint8_t qaps_count,
                                   qal_appraisal_ctx_t **pp_ctx,
                                   uint8_t fmspc[QAL_FMSPC_SIZE],
                                   bool *p_need_default_platform_policy)
{
    if (pp_ctx == NULL)
    {
        return SGX_QL_ERROR_INVALID_PARAMETER;
    }
    *pp_ctx = NULL;
    if (p_verification_result_token == NULL || p_qaps == NULL || qaps_count == 0 ||
        p_need_default_platform_policy == NULL)
    {
        return SGX_QL_ERROR_INVALID_PARAMETER;
    }
    for (uint8_t i = 0; i < qaps_count; i++)
    {
        if (p_qaps[i] == NULL)
        {
            return SGX_QL_ERROR_INVALID_PARAMETER;
        }
    }
    try
    {
        return construct_complete_json_parse(p_verification_result_token, p_qaps, qaps_count,
                                             pp_ctx, fmspc, p_need_default_platform_policy);
    }
    catch (...)
    {
        return SGX_QL_ERROR_UNEXPECTED;
    }
}

quote3_error_t qal_appraisal_evaluate(qal_appraisal_ctx_t *p_ctx,
                                      const uint8_t *p_default_platform_policy,
                                      uint32_t default_platform_policy_size,
                                      time_t appraisal_check_date,
                                      uint32_t *p_appraisal_result_token_size,
                                      uint8_t **pp_appraisal_result_token)
{
    if (p_appraisal_result_token_size != NULL)
    {
        *p_appraisal_result_token_size = 0;
    }
    if (pp_appraisal_result_token != NULL)
    {
        *pp_appraisal_result_token = NULL;
    }
    if (p_ctx == NULL || p_appraisal_result_token_size == NULL || pp_appraisal_result_token == NULL)
    {
        return SGX_QL_ERROR_INVALID_PARAMETER;
    }
    try
    {
        std::string json_str = "";
        quote3_error_t ret = construct_complete_json_finalize(p_ctx, p_default_platform_policy,
                                                              default_platform_policy_size, json_str);
        if (ret != SGX_QL_SUCCESS)
        {
            return ret;
        }
        OPAEvaluateEngine instance;
        ret = instance.prepare_wasm();
        if (ret != SGX_QL_SUCCESS)
        {
            return ret;
        }
        return instance.start_eval(reinterpret_cast<const uint8_t *>(json_str.c_str()), (uint32_t)(json_str.length() + 1),
                                   appraisal_check_date, p_appraisal_result_token_size, pp_appraisal_result_token);
    }
    catch (...)
    {
        return SGX_QL_ERROR_UNEXPECTED;
    }
}

void qal_appraisal_ctx_free(qal_appraisal_ctx_t *p_ctx)
{
    construct_complete_json_ctx_free(p_ctx);
}

void qal_free_appraisal_result_token(uint8_t *p_appraisal_result_token)
{
    free(p_appraisal_result_token);
}

quote3_error_t qal_authenticate_appraisal_result(const uint8_t *p_quote,
                                                 uint32_t quote_size,
                                                 const char *p_appraisal_result_token,
                                                 const tee_policy_bundle_t *p_policies,
                                                 tee_policy_auth_result_t *p_result)
{
    if (p_appraisal_result_token == NULL || p_policies == NULL || p_result == NULL ||
        (p_quote == NULL) != (quote_size == 0))
    {
        return SGX_QL_ERROR_INVALID_PARAMETER;
    }
    if ((p_policies->platform_policy.pt == CUSTOMIZED && p_policies->platform_policy.p_policy == NULL) ||
        (p_policies->platform_policy.pt == DEFAULT_STRICT && p_policies->platform_policy.p_policy != NULL) ||
        (p_policies->tdqe_policy.pt == CUSTOMIZED && p_policies->tdqe_policy.p_policy == NULL) ||
        (p_policies->tdqe_policy.pt == DEFAULT_STRICT && p_policies->tdqe_policy.p_policy != NULL))
    {
        return SGX_QL_ERROR_INVALID_PARAMETER;
    }
    for (size_t i = 0; i < sizeof(p_policies->reserved) / sizeof(p_policies->reserved[0]); i++)
    {
        if (p_policies->reserved[i].pt != 0 || p_policies->reserved[i].p_policy != NULL)
        {
            return SGX_QL_ERROR_INVALID_PARAMETER;
        }
    }
    try
    {
        return authenticate_appraisal_result_internal(p_quote, quote_size, p_appraisal_result_token, p_policies, p_result);
    }
    catch (...)
    {
        return SGX_QL_ERROR_UNEXPECTED;
    }
}

quote3_error_t qal_authenticate_policy_owner(const uint8_t *p_quote,
                                             uint32_t quote_size,
                                             const char *p_appraisal_result_token,
                                             const char **policy_key_list,
                                             uint32_t list_size,
                                             tee_policy_auth_result_t *p_result)
{
    if (p_appraisal_result_token == NULL || p_result == NULL || (p_quote == NULL) != (quote_size == 0) ||
        policy_key_list == NULL || list_size == 0 || list_size > QAL_MAX_POLICY_KEY_LIST_SIZE)
    {
        return SGX_QL_ERROR_INVALID_PARAMETER;
    }
    for (uint32_t i = 0; i < list_size; i++)
    {
        if (policy_key_list[i] == NULL || strnlen(policy_key_list[i], QAL_MAX_KEY_SIZE) >= QAL_MAX_KEY_SIZE)
        {
            return SGX_QL_ERROR_INVALID_PARAMETER;
        }
    }
    try
    {
        return authenticate_policy_owner_internal(p_quote, quote_size, p_appraisal_result_token,
                                                  policy_key_list, list_size, p_result);
    }
    catch (...)
    {
        return SGX_QL_ERROR_UNEXPECTED;
    }
}

quote3_error_t qal_check_jwt_signed(const char *p_jwt)
{
    if (p_jwt == NULL)
    {
        return SGX_QL_ERROR_INVALID_PARAMETER;
    }
    try
    {
        std::string sig = "", jwk_str = "";
        auto payload = get_info_from_jwt(p_jwt, NULL, PAYLOAD, sig, jwk_str);
        if (payload.empty() || sig.empty() || jwk_str.empty())
        {
            return SGX_QL_ERROR_INVALID_PARAMETER;
        }
        return SGX_QL_SUCCESS;
    }
    catch (...)
    {
        return SGX_QL_ERROR_UNEXPECTED;
    }
}
