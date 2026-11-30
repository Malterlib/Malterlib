# Copyright © Unbroken AB
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception

set -ex

source "$(dirname "${BASH_SOURCE[0]}")/Prepare_Repositories.sh"

if [[ "${MalterlibCacheRepositoriesOnly:-false}" == "true" ]]; then
	exit 0
fi

# Fail build is licensing is wrong
./mib check-license --terminal-width=200

df -h

MalterlibDeployRoot="`MalterlibConvertPath \"$Deploy\"`"
echo MalterlibDeployRoot: $MalterlibDeployRoot
echo "DefaultRoot \"${MalterlibDeployRoot}\"" > BuildSystem/Default/PostCopy.MConfig

# MalterlibDebugHostTools logs the builds of host tools to the artifacts, and fails one that leaves out what it deploys
if [[ "${MalterlibDebugHostTools:-false}" == "true" ]]; then
	export MalterlibHostToolsDebugDirectory="$Artifacts/HostTools"
fi

# What the builds of host tools ran with, for a build that failed
CollectHostTools()
{
	local Destination="$Artifacts/HostToolsBuildSystem"
	local HostTools="BuildSystem/HostTools"
	[[ -d "$HostTools" ]] || return 0

	mkdir -p "$Destination"
	ls -laR "$HostTools/Binaries" > "$Destination/Binaries.txt" 2>&1 || true

	local File
	while IFS= read -r File; do
		mkdir -p "$Destination/$(dirname "${File#$HostTools/}")"
		cp "$File" "$Destination/${File#$HostTools/}" || true
	done < <(find "$HostTools" -path "$HostTools/Binaries" -prune -o -type f \( -name "*.ninja" -o -name "*.MConfig" -o -name "*.sh" \) -print)

	local BuildDir
	while IFS= read -r BuildDir; do
		mkdir -p "$Destination/NinjaLogs"
		cp "$BuildDir/.ninja_log" "$Destination/NinjaLogs/$(echo "$BuildDir" | tr '/:' '__').ninja_log" || true
	done < <(find "$HostTools" -name "build.ninja" -exec sed -n 's/^builddir = //p' {} + | sed 's/\$:/:/g' | sort -u)

	local Script
	while IFS= read -r Script; do
		mkdir -p "$Destination/Scripts"
		cp "$Script" "$Destination/Scripts/$(echo "$Script" | tr '/:' '__')" || true
	done < <(find "$HostTools" -name "build.ninja" -exec grep -o -h -E '[^ |"]*/Generated/[^ ]*\.sh' {} + | sed 's/\$:/:/g' | sort -u)
}

echo ${SECONDS}s
./mib prebuild Malterlib Tests

df -h

BuildAttempt=1
while true; do
	echo ${SECONDS}s
	if ! ./mib build Tests "$BuildPlatform" "$BuildArchitecture" "$BuildConfiguration" ; then
		echo Build failed
		CollectHostTools
		df -h
		exit 1
	fi
	echo ${SECONDS}s

	df -h

	pwd

	pushd "$Deploy"
	shopt -s nullglob
	DeployDirectories=(*)
	shopt -u nullglob

	if [[ ${#DeployDirectories[@]} -ne 0 ]]; then
		break
	fi

	echo "No files were deployed to $Deploy after the build succeeded"
	ls -la
	popd

	if [[ "$BuildPlatform" == "Windows" ]] && [[ "$BuildAttempt" -eq 1 ]]; then
		echo "Retrying Windows build once after empty deploy output"
		BuildAttempt=2
		continue
	fi

	exit 1
done

if [[ ${#DeployDirectories[@]} -ne 1 ]]; then
	echo "Expected exactly one deploy directory in $Deploy, found ${#DeployDirectories[@]} entries"
	ls -la
	exit 1
fi

DeployDirectory="${DeployDirectories[0]}"
if [[ ! -d "$DeployDirectory" ]]; then
	echo "Expected deploy entry in $Deploy to be a directory: $DeployDirectory"
	ls -la
	exit 1
fi

echo "DeployDirectory: $DeployDirectory"

BsdTar="$MToolDirectory/bsdtar"
if [[ ! -f "$BsdTar" && -f "$BsdTar.exe" ]]; then
	BsdTar="$BsdTar.exe"
fi
if [[ ! -f "$BsdTar" ]]; then
	echo "Unable to find bundled bsdtar at $MToolDirectory"
	exit 1
fi

DeployEntries=("$DeployDirectory")
if [[ "$BuildPlatform" == "Linux" ]]; then
	# The test jobs have no LLVM checkout, and RunAllTests prints the stacks of hung suites with our LLDB
	"$RootDir/.github/workflows/Stage_Linux_Debugger.sh" "$RootDir/Binaries/MalterlibLLVM/Linux/$BuildArchitecture" LLDB
	DeployEntries+=(LLDB)
fi

echo "$BsdTar" -caf "$Artifacts/Deploy.tar.zst" "${DeployEntries[@]}"
"$BsdTar" -caf "$Artifacts/Deploy.tar.zst" "${DeployEntries[@]}"

if [[ "$BuildPlatform" == "Windows" ]]; then
	cp "$BsdTar" "$Artifacts/bsdtar.exe"
fi

df -h
