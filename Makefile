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

# OpenSSL headers for the untrusted build; empty means the system's. A caller that
# links its own libcrypto must pass the matching include directory.
OPENSSL_INCLUDE_DIR ?=

QAL_INCLUDES := -I$(QAL_ROOT)/include \
                -I$(QAL_ROOT)/common \
                -I$(QAL_ROOT)/qal_core \
                -I$(QAL_ROOT)/qal_token \
                $(if $(OPENSSL_INCLUDE_DIR),-isystem$(OPENSSL_INCLUDE_DIR)) \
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

# QAL_CXXFLAGS / TRUSTED_CXXFLAGS are the injectable part (optimisation, hardening,
# warnings); QAL always adds what its libraries need to be correct: defines,
# include paths and code-model flags (QAL_BUILD_FLAGS / TRUSTED_BUILD_FLAGS).
QAL_CXXFLAGS ?= $(QAL_OPT) -std=c++14 $(QAL_WARN)
# PICOJSON_USE_LOCALE=0 is set for the enclave only (no locale there). The host
# build stays locale-aware, as in DCAP before QAL was split out (kept for binary
# compatibility). Follow-up: consider making both builds locale-agnostic once
# the impact is analysed.
# -fPIC: the archive is meant to be linked into a shared library.
QAL_BUILD_FLAGS := -fPIC -DSGX_JWT $(QAL_INCLUDES)

QAL_COMMON_SRCS := $(QAL_ROOT)/common/ec_key.cpp $(QAL_ROOT)/common/qal_trace.cpp
QAL_COMMON_OBJS := $(addprefix $(OUTDIR)/,$(notdir $(QAL_COMMON_SRCS:.cpp=.o)))

QAL_CORE_OBJS  := $(addprefix $(OUTDIR)/,opa_wasm.o opa_helper.o opa_builtins.o qal_engine.o)
QAL_TOKEN_OBJS := $(addprefix $(OUTDIR)/,qal_json.o qal_auth.o)

UNTRUSTED_LIB := $(OUTDIR)/libqal_untrusted.a

# Enclave build: same sources, SGX tlibc/libc++ headers and BUILD_QAE.
TRUSTED_OUTDIR := $(OUTDIR)/trusted
TRUSTED_LIB    := $(TRUSTED_OUTDIR)/libqal_trusted.a
# Intel(R) SGX SSL package (include/, lib64/). A caller that builds its own passes
# SGX_SSL_DIR; QAL then only checks it is there and never builds one. Otherwise
# `prepare` builds QAL's pinned version (external/prepare_sgxssl.sh) in place.
ifeq ($(origin SGX_SSL_DIR),undefined)
    SGX_SSL_DIR  := $(EXTERNAL_DIR)/sgxssl/Linux/package
    SGXSSL_BUILD := 1
endif

# jwt-cpp needs the SGX_JWT patch for the enclave (no std::chrono). It is applied
# to a copy under $(OUTDIR), never to the submodule checkout. The untrusted build
# uses the submodule as is (SGX_JWT has no effect on the unpatched header).
JWT_CPP_DIR     := $(EXTERNAL_DIR)/jwt-cpp
JWT_CPP_PATCH   := $(EXTERNAL_DIR)/0001-Add-a-macro-to-disable-time-support-in-jwt-for-SGX.patch
JWT_CPP_SGX_DIR := $(OUTDIR)/jwt-cpp-sgx
JWT_CPP_SGX_HDR := $(JWT_CPP_SGX_DIR)/include/jwt-cpp/jwt.h

TRUSTED_INCLUDES := -I$(QAL_ROOT)/include -I$(QAL_ROOT)/common \
                    -I$(QAL_ROOT)/qal_core -I$(QAL_ROOT)/qal_token \
                    -isystem$(EXTERNAL_DIR)/rapidjson/include \
                    -isystem$(JWT_CPP_SGX_DIR)/include \
                    -isystem$(EXTERNAL_DIR)/wasm-micro-runtime/core/iwasm/include \
                    -isystem$(EXTERNAL_DIR)/wasm-micro-runtime/core/shared/utils \
                    -isystem$(EXTERNAL_DIR)/wasm-micro-runtime/core/shared/platform/linux-sgx \
                    -isystem$(SGX_SSL_DIR)/include \
                    -I$(SGX_SDK)/include -I$(SGX_SDK)/include/tlibc -I$(SGX_SDK)/include/libcxx

TRUSTED_CXXFLAGS ?= -fstack-protector-strong -ffunction-sections -fdata-sections $(QAL_OPT) \
                    $(QAL_WARN)
# Required for enclave code regardless of the caller's flags; the enclave's C++
# standard is fixed here and cannot be overridden.
TRUSTED_BUILD_FLAGS := -nostdinc++ -ffreestanding -fpie -fvisibility=hidden -std=c++11 \
                       -DPICOJSON_USE_LOCALE=0 -DBUILD_QAE -DSGX_JWT $(TRUSTED_INCLUDES)

# qal_trace.cpp is untrusted-only: the enclave build compiles the trace macros away.
TRUSTED_COMMON_OBJS := $(addprefix $(TRUSTED_OUTDIR)/,ec_key.o)
TRUSTED_CORE_OBJS   := $(addprefix $(TRUSTED_OUTDIR)/,opa_wasm.o opa_helper.o opa_builtins.o qal_engine.o)
TRUSTED_TOKEN_OBJS  := $(addprefix $(TRUSTED_OUTDIR)/,qal_json.o qal_auth.o)

# WAMR libraries for the caller to link next to libqal_*.a, built out of tree
# from external/wasm-micro-runtime into $(OUTDIR) (the submodule is not written):
#   wamr-trusted   -> $(TRUSTED_OUTDIR)/libvmlib.a  (platforms/linux-sgx, minimal)
#   wamr-untrusted -> $(OUTDIR)/libiwasm.a          (platforms/linux)
# WASM_CONFIG holds the CMake options shared by both; each flavour can be
# overridden whole, and WAMR_*_C_FLAGS, if set, become CMAKE_C_FLAGS.
# CMake options are cached in the build directory: after dropping one, clean.
WAMR_DIR              := $(EXTERNAL_DIR)/wasm-micro-runtime
WAMR_SGX_PLATFORM     := $(WAMR_DIR)/product-mini/platforms/linux-sgx
WAMR_LINUX_PLATFORM   := $(WAMR_DIR)/product-mini/platforms/linux
ifeq ($(SGX_DEBUG),1)
    WASM_CONFIG       ?= -DCMAKE_BUILD_TYPE=Debug -DWAMR_BUILD_SIMD=0
else
    WASM_CONFIG       ?= -DCMAKE_BUILD_TYPE=Release -DWAMR_BUILD_SIMD=0
endif
WAMR_TRUSTED_CONFIG   ?= $(WASM_CONFIG)
# No HW bound check: lets the host library coexist with other runtimes' signal handlers.
WAMR_UNTRUSTED_CONFIG ?= $(WASM_CONFIG) -DWAMR_DISABLE_HW_BOUND_CHECK=1
WAMR_TRUSTED_C_FLAGS   ?=
WAMR_UNTRUSTED_C_FLAGS ?=
WAMR_SGX_DIR          := $(OUTDIR)/wamr-sgx
WAMR_LINUX_DIR        := $(OUTDIR)/wamr-linux
WAMR_TRUSTED_LIB      := $(TRUSTED_OUTDIR)/libvmlib.a
WAMR_UNTRUSTED_LIB    := $(OUTDIR)/libiwasm.a
# Hand CMake the caller's C compiler only if one was given.
WAMR_CC_ENV           := $(if $(filter-out default,$(origin CC)),CC='$(CC)')

.PHONY: all untrusted trusted qal-untrusted qal-trusted wamr-untrusted wamr-trusted \
        test prepare check-sgx-sdk check-submodules check-openssl clean FORCE
all: untrusted

# Everything a caller links for one flavour: QAL and the WAMR runtime.
untrusted: qal-untrusted wamr-untrusted

trusted: qal-trusted wamr-trusted

qal-untrusted: $(UNTRUSTED_LIB)

# Prepare first, then build: the archive is made by a sub-make so that no object
# starts compiling (under -j) before jwt-cpp and sgxssl are ready.
qal-trusted: check-sgx-sdk prepare
	+$(MAKE) -f $(QAL_ROOT)/Makefile $(TRUSTED_LIB)

wamr-trusted: $(WAMR_TRUSTED_LIB)

wamr-untrusted: $(WAMR_UNTRUSTED_LIB)

test:
	$(MAKE) -C $(QAL_ROOT)/common/test run

RAPIDJSON_CHECK_DIR ?= $(EXTERNAL_DIR)/rapidjson
SGXSSL_HEADER  := $(SGX_SSL_DIR)/include/openssl/opensslconf.h

# Only the trusted flavour needs the SDK; say so before the compiler does.
check-sgx-sdk:
	@test -d $(SGX_SDK)/include/tlibc || { \
	  echo "error: Intel(R) SGX SDK not found at SGX_SDK=$(SGX_SDK)"; \
	  echo "       install it, or point SGX_SDK at an existing installation"; \
	  exit 1; }

# One file from each nested submodule: a rule only runs when the file is missing,
# so a non-recursive checkout gets this message instead of missing-header errors.
SUBMODULE_FILES := $(JWT_CPP_DIR)/include/jwt-cpp/jwt.h \
                   $(WAMR_DIR)/core/iwasm/include/wasm_export.h
check-submodules: $(SUBMODULE_FILES)
$(SUBMODULE_FILES) $(WAMR_SGX_PLATFORM)/CMakeLists_minimal.txt:
	@test -f $@ || { \
	  echo "error: QAL's submodules are missing ($@);"; \
	  echo "       run: git submodule update --init --recursive"; \
	  exit 1; }

# A given OPENSSL_INCLUDE_DIR must hold the headers; never fall back to the system's.
check-openssl:
ifneq ($(OPENSSL_INCLUDE_DIR),)
	@test -f $(OPENSSL_INCLUDE_DIR)/openssl/opensslv.h || { \
	  echo "error: OpenSSL headers not found at OPENSSL_INCLUDE_DIR=$(OPENSSL_INCLUDE_DIR)"; \
	  exit 1; }
endif

prepare: $(JWT_CPP_SGX_HDR) $(SGXSSL_HEADER)

$(SGXSSL_HEADER): | check-sgx-sdk
ifeq ($(SGXSSL_BUILD),1)
	$(EXTERNAL_DIR)/prepare_sgxssl.sh
else
	@echo "error: Intel(R) SGX SSL not found at SGX_SSL_DIR=$(SGX_SSL_DIR)"; exit 1
endif

# Copy jwt-cpp's include/ and patch the copy (POSIX patch: the destination may be
# gitignored, and `git apply` silently skips ignored paths yet exits 0).
$(JWT_CPP_SGX_HDR): $(JWT_CPP_DIR)/include/jwt-cpp/jwt.h $(JWT_CPP_PATCH)
	@if grep -q SGX_JWT $<; then \
	  echo "error: $(JWT_CPP_DIR) is patched in place (by an older QAL);"; \
	  echo "       restore it with: git -C $(JWT_CPP_DIR) checkout -- ."; \
	  exit 1; fi
	rm -rf $(JWT_CPP_SGX_DIR) $(JWT_CPP_SGX_DIR).tmp
	mkdir -p $(JWT_CPP_SGX_DIR).tmp
	cp -R $(JWT_CPP_DIR)/include $(JWT_CPP_SGX_DIR).tmp/
	patch -d $(JWT_CPP_SGX_DIR).tmp -p1 -s --fuzz=0 --no-backup-if-mismatch < $(JWT_CPP_PATCH)
	mv $(JWT_CPP_SGX_DIR).tmp $(JWT_CPP_SGX_DIR)

# RapidJSON is vendored from the DCAP QVL tree; fail loudly if the trees drift.
.PHONY: check-rapidjson
check-rapidjson:
	@$(EXTERNAL_DIR)/check_rapidjson.sh $(RAPIDJSON_CHECK_DIR)

# Each object has its own rule (one compile per object, so -j is safe). The
# recipe and source path are those of the layer Makefiles (qal_core/Makefile,
# qal_token/Makefile), which callers may still call directly.
$(TRUSTED_LIB): $(TRUSTED_COMMON_OBJS) $(TRUSTED_CORE_OBJS) $(TRUSTED_TOKEN_OBJS)
	$(AR) rcs $@ $^

$(TRUSTED_OUTDIR):
	mkdir -p $(TRUSTED_OUTDIR)

# The trusted objects compile against the patched jwt-cpp copy.
$(TRUSTED_COMMON_OBJS) $(TRUSTED_CORE_OBJS) $(TRUSTED_TOKEN_OBJS): $(JWT_CPP_SGX_HDR) $(SUBMODULE_FILES)

$(TRUSTED_COMMON_OBJS): $(TRUSTED_OUTDIR)/%.o: $(QAL_ROOT)/common/%.cpp | $(TRUSTED_OUTDIR)
	$(CXX) $(TRUSTED_CXXFLAGS) $(TRUSTED_BUILD_FLAGS) -c $< -o $@

$(TRUSTED_CORE_OBJS): $(TRUSTED_OUTDIR)/%.o: $(QAL_ROOT)/qal_core/%.cpp | $(TRUSTED_OUTDIR)
	$(CXX) $(TRUSTED_CXXFLAGS) $(TRUSTED_BUILD_FLAGS) -c $< -o $@

$(TRUSTED_TOKEN_OBJS): $(TRUSTED_OUTDIR)/%.o: $(QAL_ROOT)/qal_token/%.cpp | $(TRUSTED_OUTDIR)
	$(CXX) $(TRUSTED_CXXFLAGS) $(TRUSTED_BUILD_FLAGS) -c $< -o $@

$(UNTRUSTED_LIB): $(QAL_COMMON_OBJS) $(QAL_CORE_OBJS) $(QAL_TOKEN_OBJS)
	$(AR) rcs $@ $^

$(OUTDIR):
	mkdir -p $(OUTDIR)

$(QAL_COMMON_OBJS) $(QAL_CORE_OBJS) $(QAL_TOKEN_OBJS): $(SUBMODULE_FILES) | check-openssl

$(QAL_COMMON_OBJS): $(OUTDIR)/%.o: $(QAL_ROOT)/common/%.cpp | $(OUTDIR)
	$(CXX) $(QAL_CXXFLAGS) $(QAL_BUILD_FLAGS) -c $< -o $@

$(QAL_CORE_OBJS): $(OUTDIR)/%.o: $(QAL_ROOT)/qal_core/%.cpp | $(OUTDIR)
	$(CXX) $(QAL_CXXFLAGS) $(QAL_BUILD_FLAGS) -c $< -o $@

$(QAL_TOKEN_OBJS): $(OUTDIR)/%.o: $(QAL_ROOT)/qal_token/%.cpp | $(OUTDIR)
	$(CXX) $(QAL_CXXFLAGS) $(QAL_BUILD_FLAGS) -c $< -o $@

# CMakeLists_minimal.txt finds the WAMR root relative to its own directory: pin
# that to the checkout in a copy, rather than copying it over the tracked
# CMakeLists.txt as WAMR's own instructions do.
$(WAMR_SGX_DIR)/src/CMakeLists.txt: $(WAMR_SGX_PLATFORM)/CMakeLists_minimal.txt
	mkdir -p $(@D)
	sed 's|$${CMAKE_CURRENT_SOURCE_DIR}|$(WAMR_SGX_PLATFORM)|g' $< > $@.tmp
	mv $@.tmp $@

# CMake tracks the sources and flags, so these always delegate to it; the copy
# keeps the output's timestamp when the library did not change.
$(WAMR_TRUSTED_LIB): $(WAMR_SGX_DIR)/src/CMakeLists.txt FORCE | check-submodules check-sgx-sdk $(TRUSTED_OUTDIR)
	SGX_SDK='$(SGX_SDK)' $(WAMR_CC_ENV) cmake -S $(WAMR_SGX_DIR)/src -B $(WAMR_SGX_DIR)/build \
	        $(WAMR_TRUSTED_CONFIG) $(if $(WAMR_TRUSTED_C_FLAGS),-DCMAKE_C_FLAGS='$(WAMR_TRUSTED_C_FLAGS)')
	+$(MAKE) -C $(WAMR_SGX_DIR)/build vmlib
	cmp -s $(WAMR_SGX_DIR)/build/libvmlib.a $@ || cp $(WAMR_SGX_DIR)/build/libvmlib.a $@

$(WAMR_UNTRUSTED_LIB): FORCE | check-submodules $(OUTDIR)
	$(WAMR_CC_ENV) cmake -S $(WAMR_LINUX_PLATFORM) -B $(WAMR_LINUX_DIR)/build \
	        $(WAMR_UNTRUSTED_CONFIG) $(if $(WAMR_UNTRUSTED_C_FLAGS),-DCMAKE_C_FLAGS='$(WAMR_UNTRUSTED_C_FLAGS)')
	+$(MAKE) -C $(WAMR_LINUX_DIR)/build vmlib
	cmp -s $(WAMR_LINUX_DIR)/build/libiwasm.a $@ || cp $(WAMR_LINUX_DIR)/build/libiwasm.a $@

FORCE:

clean:
	rm -rf $(OUTDIR)
	$(MAKE) -C $(QAL_ROOT)/common/test clean
