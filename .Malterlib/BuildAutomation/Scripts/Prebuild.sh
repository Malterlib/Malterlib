#!/bin/bash
# Copyright © Unbroken AB
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception

# The shared pre-build script must come from the Malterlib/Core revision pinned by the root checkout.
# Git source synchronization updates only the root repository, so a reused runner can still have
# Malterlib/Core at a different revision.

set -e

if [ -x mib ]; then
	./mib update-repos
fi

./Malterlib/Core/BuildScripts/Prebuild.sh "$@"
