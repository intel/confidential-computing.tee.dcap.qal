/*
 * Copyright(c) 2026 Intel Corporation
 *
 * SPDX-License-Identifier: BSD-3-Clause
 */

/**
 * @file qal_logging.h
 * @brief Routing QAL's diagnostics into the caller's logger (untrusted build only).
 *
 * Without a callback QAL writes to stdout/stderr, and logs nothing at
 * QAL_LOG_NONE. The enclave build logs nothing and does not provide
 * qal_set_logging_callback().
 */

#ifndef _QAL_LOGGING_H_
#define _QAL_LOGGING_H_

typedef enum
{
    QAL_LOG_NONE = 0,
    QAL_LOG_ERROR,
    QAL_LOG_WARNING,
    QAL_LOG_NOTICE,
    QAL_LOG_DEBUG
} qal_log_level_t;

/**
 * Receives the level the message was traced at (QAL_LOG_ERROR..QAL_LOG_DEBUG, never
 * QAL_LOG_NONE). message already ends in a newline.
 */
typedef void (*qal_logging_callback_t)(qal_log_level_t level, const char *message);

#if defined(__cplusplus)
extern "C" {
#endif

/**
 * Install callback for messages at log_level and below; NULL restores the
 * stdout/stderr default. A trace already in flight may still reach a callback
 * being replaced. Host build only: libqal_trusted.a does not provide it.
 */
void qal_set_logging_callback(qal_logging_callback_t callback, qal_log_level_t log_level);

#if defined(__cplusplus)
}
#endif

#endif /* _QAL_LOGGING_H_ */
