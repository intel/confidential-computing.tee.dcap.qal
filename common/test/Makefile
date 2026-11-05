#
# Copyright(c) 2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#
# Unit tests for common/ec_key.cpp and common/qal_trace.cpp. Self-contained:
# paths are resolved relative to this makefile so the tests run wherever the
# repository is checked out.

TEST_DIR  := $(patsubst %/,%,$(dir $(abspath $(lastword $(MAKEFILE_LIST)))))
QAL_ROOT  := $(abspath $(TEST_DIR)/../..)
EXTERNAL_DIR ?= $(QAL_ROOT)/external
OUTDIR    ?= $(TEST_DIR)/build
SGX_SDK   ?= /opt/intel/sgxsdk

CXX       ?= g++
# Consumed as a submodule, this repo's own external/ is not populated; the host
# tree pins the same revisions.
HOST_EXTERNAL := $(abspath $(QAL_ROOT)/../../external)
GTEST_SRC   ?= $(if $(wildcard $(EXTERNAL_DIR)/gtest/CMakeLists.txt),$(EXTERNAL_DIR)/gtest,$(HOST_EXTERNAL)/gtest/src)
JWT_ROOT    ?= $(if $(wildcard $(EXTERNAL_DIR)/jwt-cpp/include),$(EXTERNAL_DIR)/jwt-cpp,$(HOST_EXTERNAL)/jwt-cpp)
GTEST_BUILD := $(OUTDIR)/gtest
GTEST_LIB   := $(GTEST_BUILD)/lib/libgtest.a

INCLUDE := -I$(QAL_ROOT)/common \
           -I$(QAL_ROOT)/include \
           -I$(JWT_ROOT)/include \
           -I$(EXTERNAL_DIR)/rapidjson/include \
           $(if $(OPENSSL_INCLUDE_DIR),-isystem$(OPENSSL_INCLUDE_DIR)) \
           -isystem$(SGX_SDK)/include \
           -isystem$(GTEST_SRC)/googletest/include

TEST_CXXFLAGS ?= -O2 -std=c++14 -DSGX_JWT -Wall -Wextra $(INCLUDE)
# Empty OPENSSL_INCLUDE_DIR / OPENSSL_LIB_DIR: the system's OpenSSL.
TEST_LDFLAGS  ?= $(if $(OPENSSL_LIB_DIR),-L$(OPENSSL_LIB_DIR)) -lcrypto -lpthread -ldl

SRC_UNDER_TEST := $(QAL_ROOT)/common/ec_key.cpp $(QAL_ROOT)/common/qal_trace.cpp
TESTS          := ec_keyUT qal_traceUT

.PHONY: all run test clean
all: $(addprefix $(OUTDIR)/,$(TESTS))

$(GTEST_LIB):
	cmake -S $(GTEST_SRC) -B $(GTEST_BUILD)/cmake -DBUILD_GMOCK=OFF > /dev/null
	cmake --build $(GTEST_BUILD)/cmake --target gtest gtest_main > /dev/null
	mkdir -p $(GTEST_BUILD)/lib && cp $(GTEST_BUILD)/cmake/lib/*.a $(GTEST_BUILD)/lib/

$(OUTDIR)/%UT: $(TEST_DIR)/%UT.cpp $(SRC_UNDER_TEST) $(GTEST_LIB)
	mkdir -p $(OUTDIR)
	$(CXX) $(TEST_CXXFLAGS) $< $(SRC_UNDER_TEST) \
	       $(GTEST_BUILD)/lib/libgtest.a $(GTEST_BUILD)/lib/libgtest_main.a $(TEST_LDFLAGS) -o $@

run: all
	@failed=; for t in $(TESTS); do $(OUTDIR)/$$t || failed="$$failed $$t"; done; \
	 if [ -n "$$failed" ]; then echo "unit tests failed in:$$failed"; exit 1; fi

# DCAP's appraisal/qal Makefile delegates to this target name.
test: run

clean:
	rm -rf $(OUTDIR)
