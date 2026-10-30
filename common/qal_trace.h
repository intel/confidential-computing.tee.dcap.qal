/*
 * Copyright(c) 2026 Intel Corporation
 * SPDX-License-Identifier: BSD-3-Clause
 */

#pragma once

// The caller-facing half (levels, callback type, qal_set_logging_callback) is published.
#include "qal_logging.h"

#ifdef BUILD_QAE

#define QAL_TRACE(level, fmt, ...)
#define qal_trace(level, fmt, ...)

#else

#ifdef __cplusplus
extern "C" {
#endif

// Advisory fast path; qal_trace_internal makes the binding decision.
int qal_trace_enabled(int level);

void qal_trace_internal(int level, const char *fmt, ...);

#ifdef __cplusplus
}
#endif

#define QAL_TRACE(level, fmt, ...)                                                          \
    do {                                                                                    \
        int qal_lvl_ = (level);                                                             \
        if (qal_trace_enabled(qal_lvl_))                                                    \
            qal_trace_internal(qal_lvl_, "[%s %s:%d] " fmt,                                 \
                               __FUNCTION__, __FILE__, __LINE__, ##__VA_ARGS__);            \
    } while (0)

#define qal_trace(level, fmt, ...)                                                          \
    do {                                                                                    \
        int qal_lvl_ = (level);                                                             \
        if (qal_trace_enabled(qal_lvl_))                                                    \
            qal_trace_internal(qal_lvl_, fmt, ##__VA_ARGS__);                               \
    } while (0)

#endif /* BUILD_QAE */
