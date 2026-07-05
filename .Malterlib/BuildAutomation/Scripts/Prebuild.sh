#!/bin/bash
# Copyright © Unbroken AB
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception

set -e

# The environment of a service on macOS lacks the directories of Homebrew, which has the Git LFS that mib needs.
if [[ "$(uname -s)" == Darwin ]]; then
	export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:/usr/local/bin:/usr/local/sbin:$PATH"

	# The packages of the build runner, which are in this workspace, contain the tools of their architecture. That can be another one than that of this machine.
	if [[ " $* " == *" Apps_Malterlib_All "* && "${Build_macOS:-1}" != 0 && "${Malterlib_App_Enable_BuildRunner:-true}" != false ]]; then
		export MalterlibAllBinaryRepositories_macOS=true
	fi
fi

# The update in Core's Prebuild.sh happens after the runner has already started that script.
# Update Core here to run the revision pinned by Malterlib.MRepo. If Core is missing, mib needs
# a named branch in the root repository to bootstrap it.
if [ -x mib ]; then
	./mib update-repos
fi

./Malterlib/Core/BuildScripts/Prebuild.sh "$@"
