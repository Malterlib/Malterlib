#!/bin/bash
# Copyright © Unbroken AB
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception

set -e

# Without hosts the upload does nothing and still reports success.
if [[ ! "${MalterlibCloud_VersionUploadHosts-$MalterlibCloud_VersionUploadHostsDefault}" =~ [A-Za-z0-9] ]]; then
	echo "error: Deploy needs the hosts to upload to in MalterlibCloud_VersionUploadHostsDefault" >&2
	exit 1
fi

# The package is uploaded for all platforms.
for Option in Build_macOS Build_Linux Build_Windows Build_x64 Build_x86 Build_arm64; do
	if [[ "${!Option}" != 1 ]]; then
		echo "error: Deploy needs all platforms and architectures, but $Option is off" >&2
		exit 1
	fi
done

./Malterlib/Core/BuildScripts/DeployFilesToVersionManager.sh 'BuildResults/*' MTool
