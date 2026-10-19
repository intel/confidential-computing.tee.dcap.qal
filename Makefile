#
# Copyright(c) 2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#

QAL_ROOT      := $(patsubst %/,%,$(dir $(abspath $(lastword $(MAKEFILE_LIST)))))
EXTERNAL_DIR  ?= $(QAL_ROOT)/external
OUTDIR        ?= $(QAL_ROOT)/build
SGX_SDK       ?= /opt/intel/sgxsdk

CXX           ?= g++
AR            ?= ar

# Mirrors ae/qae: DEBUG=1 implies SGX_DEBUG=1, and the mode changes only the
# optimisation/debug-info pair.
ifeq ($(DEBUG),1)
    SGX_DEBUG = 1
endif
ifeq ($(SGX_DEBUG),1)
    QAL_OPT := -O0 -g
else
    QAL_OPT := -O2
endif

QAL_INCLUDES := -I$(QAL_ROOT)/include \
                -I$(QAL_ROOT)/common \
                -I$(QAL_ROOT)/qal_core \
                -I$(QAL_ROOT)/qal_token \
                -isystem$(EXTERNAL_DIR)/rapidjson/include \
                -isystem$(EXTERNAL_DIR)/jwt-cpp/include \
                -isystem$(EXTERNAL_DIR)/wasm-micro-runtime/core/iwasm/include \
                -isystem$(EXTERNAL_DIR)/wasm-micro-runtime/core/shared/utils \
                -isystem$(SGX_SDK)/include

# Kept in step with the consumer's set so a standalone build is no less strict.
QAL_WARN     := -Wall -Wextra -Winit-self -Wpointer-arith -Wreturn-type -Waddress \
                -Wsequence-point -Wformat-security -Wfloat-equal -Wundef -Wshadow \
                -Wcast-align -Wcast-qual -Wconversion -Wmissing-include-dirs \
                -Wredundant-decls -Wnon-virtual-dtor

QAL_CXXFLAGS ?= $(QAL_OPT) -fPIC -std=c++14 -DPICOJSON_USE_LOCALE=0 -DSGX_JWT \
                $(QAL_WARN) $(QAL_INCLUDES)

QAL_COMMON_SRCS := $(QAL_ROOT)/common/ec_key.cpp $(QAL_ROOT)/common/qal_trace.cpp
QAL_COMMON_OBJS := $(addprefix $(OUTDIR)/,$(notdir $(QAL_COMMON_SRCS:.cpp=.o)))

QAL_CORE_OBJS  := $(addprefix $(OUTDIR)/,opa_wasm.o opa_helper.o opa_builtins.o)
QAL_TOKEN_OBJS := $(addprefix $(OUTDIR)/,qal_json.o qal_auth.o)

UNTRUSTED_LIB := $(OUTDIR)/libqal_untrusted.a

# Enclave build: same sources, SGX tlibc/libc++ headers and BUILD_QAE.
TRUSTED_OUTDIR := $(OUTDIR)/trusted
TRUSTED_LIB    := $(TRUSTED_OUTDIR)/libqal_trusted.a
SGX_SSL_DIR   ?= $(EXTERNAL_DIR)/sgxssl/Linux/package

TRUSTED_INCLUDES := -I$(QAL_ROOT)/include -I$(QAL_ROOT)/common \
                    -I$(QAL_ROOT)/qal_core -I$(QAL_ROOT)/qal_token \
                    -isystem$(EXTERNAL_DIR)/rapidjson/include \
                    -isystem$(EXTERNAL_DIR)/jwt-cpp/include \
                    -isystem$(EXTERNAL_DIR)/wasm-micro-runtime/core/iwasm/include \
                    -isystem$(EXTERNAL_DIR)/wasm-micro-runtime/core/shared/utils \
                    -isystem$(EXTERNAL_DIR)/wasm-micro-runtime/core/shared/platform/linux-sgx \
                    -isystem$(SGX_SSL_DIR)/include \
                    -I$(SGX_SDK)/include -I$(SGX_SDK)/include/tlibc -I$(SGX_SDK)/include/libcxx

TRUSTED_CXXFLAGS ?= -nostdinc++ -fstack-protector-strong -ffreestanding -fvisibility=hidden \
                    -fpie -ffunction-sections -fdata-sections $(QAL_OPT) -std=c++11 \
                    -DPICOJSON_USE_LOCALE=0 -DBUILD_QAE -DSGX_JWT \
                    $(QAL_WARN) $(TRUSTED_INCLUDES)

# qal_trace.cpp is untrusted-only: the enclave build compiles the trace macros away.
TRUSTED_COMMON_OBJS := $(addprefix $(TRUSTED_OUTDIR)/,ec_key.o)
TRUSTED_CORE_OBJS   := $(addprefix $(TRUSTED_OUTDIR)/,opa_wasm.o opa_helper.o opa_builtins.o)
TRUSTED_TOKEN_OBJS  := $(addprefix $(TRUSTED_OUTDIR)/,qal_json.o qal_auth.o)

.PHONY: all untrusted trusted test prepare check-sgx-sdk clean
all: untrusted

untrusted: $(UNTRUSTED_LIB)

trusted: check-sgx-sdk prepare $(TRUSTED_LIB)

test:
	$(MAKE) -C $(QAL_ROOT)/common/test run

# jwt-cpp needs the SGX_JWT patch: the enclave libc has no std::chrono.
JWT_CPP_DIR    := $(EXTERNAL_DIR)/jwt-cpp
RAPIDJSON_CHECK_DIR ?= $(EXTERNAL_DIR)/rapidjson
SGXSSL_HEADER  := $(SGX_SSL_DIR)/include/openssl/opensslconf.h

# Only the trusted flavour needs the SDK; say so before the compiler does.
check-sgx-sdk:
	@test -d $(SGX_SDK)/include/tlibc || { \
	  echo "error: Intel(R) SGX SDK not found at SGX_SDK=$(SGX_SDK)"; \
	  echo "       install it, or point SGX_SDK at an existing installation"; \
	  exit 1; }

prepare:
ifeq ($(shell grep -c SGX_JWT $(JWT_CPP_DIR)/include/jwt-cpp/jwt.h 2>/dev/null),0)
	cd $(JWT_CPP_DIR) && patch -p1 < $(EXTERNAL_DIR)/0001-Add-a-macro-to-disable-time-support-in-jwt-for-SGX.patch
endif
	@test -f $(SGXSSL_HEADER) || $(EXTERNAL_DIR)/prepare_sgxssl.sh

# RapidJSON is vendored from the DCAP QVL tree; fail loudly if the trees drift.
.PHONY: check-rapidjson
check-rapidjson:
	@$(EXTERNAL_DIR)/check_rapidjson.sh $(RAPIDJSON_CHECK_DIR)

$(TRUSTED_LIB): $(TRUSTED_COMMON_OBJS) $(TRUSTED_CORE_OBJS) $(TRUSTED_TOKEN_OBJS)
	$(AR) rcs $@ $^

$(TRUSTED_OUTDIR):
	mkdir -p $(TRUSTED_OUTDIR)

$(TRUSTED_COMMON_OBJS): | $(TRUSTED_OUTDIR)
$(TRUSTED_OUTDIR)/%.o: $(QAL_ROOT)/common/%.cpp | $(TRUSTED_OUTDIR)
	$(CXX) $(TRUSTED_CXXFLAGS) -c $< -o $@

$(TRUSTED_CORE_OBJS): | $(TRUSTED_OUTDIR)
	$(MAKE) -f $(QAL_ROOT)/qal_core/Makefile qal_core \
	        QAL_CORE_OUTDIR=$(TRUSTED_OUTDIR) QAL_CORE_CXXFLAGS='$(TRUSTED_CXXFLAGS)' CXX='$(CXX)'

$(TRUSTED_TOKEN_OBJS): | $(TRUSTED_OUTDIR)
	$(MAKE) -f $(QAL_ROOT)/qal_token/Makefile qal_token \
	        QAL_TOKEN_OUTDIR=$(TRUSTED_OUTDIR) QAL_TOKEN_CXXFLAGS='$(TRUSTED_CXXFLAGS)' CXX='$(CXX)'

$(UNTRUSTED_LIB): $(QAL_COMMON_OBJS) $(QAL_CORE_OBJS) $(QAL_TOKEN_OBJS)
	$(AR) rcs $@ $^

$(OUTDIR):
	mkdir -p $(OUTDIR)

$(QAL_COMMON_OBJS): | $(OUTDIR)
$(OUTDIR)/%.o: $(QAL_ROOT)/common/%.cpp | $(OUTDIR)
	$(CXX) $(QAL_CXXFLAGS) -c $< -o $@

$(QAL_CORE_OBJS): | $(OUTDIR)
	$(MAKE) -f $(QAL_ROOT)/qal_core/Makefile qal_core \
	        QAL_CORE_OUTDIR=$(OUTDIR) QAL_CORE_CXXFLAGS='$(QAL_CXXFLAGS)' CXX='$(CXX)'

$(QAL_TOKEN_OBJS): | $(OUTDIR)
	$(MAKE) -f $(QAL_ROOT)/qal_token/Makefile qal_token \
	        QAL_TOKEN_OUTDIR=$(OUTDIR) QAL_TOKEN_CXXFLAGS='$(QAL_CXXFLAGS)' CXX='$(CXX)'

clean:
	rm -rf $(OUTDIR)
	$(MAKE) -C $(QAL_ROOT)/common/test clean
