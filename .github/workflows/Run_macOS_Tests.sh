# Copyright © Unbroken AB
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception

set -e

# The runner image comes with third party taps Homebrew no longer trusts by default, and every
# brew call below warns about them; nothing here installs from them
brew untap aws/tap 2>/dev/null || true

if ! which gtar; then
  brew install gnu-tar --quiet
fi
if ! which zstd; then
  brew install zstd --quiet
fi
if ! which node; then
  brew install node --quiet
fi
if ! which npm; then
  brew install npm --quiet
fi

# Homebrew builds current PostgreSQL formulae from source on Intel, which takes about an hour
if [[ "$(uname -m)" == "x86_64" ]]; then
  PostgresArchive="$RUNNER_TEMP/postgresql-binaries.zip"
  PostgresRoot="$RUNNER_TEMP/postgresql-binaries"
  curl --fail --location --retry 3 --silent --show-error --output "$PostgresArchive" \
    "https://get.enterprisedb.com/postgresql/postgresql-18.4-1-osx-binaries.zip"
  unzip -q -o "$PostgresArchive" 'pgsql/bin/*' 'pgsql/lib/*' 'pgsql/share/*' -d "$PostgresRoot"
  PostgresBin="$PostgresRoot/pgsql/bin"
else
  PostgresBin=""
  for Formula in postgresql@18 postgresql@17 postgresql@16 postgresql@15 postgresql; do
    Candidate="$(brew --prefix "$Formula" 2>/dev/null || true)/bin"
    if [[ -x "$Candidate/initdb" && -x "$Candidate/pg_ctl" ]]; then
      PostgresBin="$Candidate"
      break
    fi
  done
  if [[ -z "$PostgresBin" ]]; then
    brew install postgresql@17 --quiet
    PostgresBin="$(brew --prefix postgresql@17)/bin"
  fi
fi
export PATH="$PostgresBin:$PATH"
initdb --version
pg_ctl --version

source "$(dirname "${BASH_SOURCE[0]}")/Install_P4d.sh"
InstallP4d /usr/local/bin sudo

pwd
echo Num CPU threads: `getconf _NPROCESSORS_ONLN`
ArtifactsPath="$PWD/Artifacts/Deploy.tar.zst"
sudo rm -rf /opt/Deploy
sudo mkdir -p /opt/Deploy
sudo chown $USER /opt/Deploy
cd /opt/Deploy
export MalterlibCrashDumpDir="$PWD/CrashDumps"
gtar -xf "$ArtifactsPath"
TestsDirName=`find Tests* -maxdepth 0`
if [[ "$TestsDirName" != "Tests" ]]; then
  mv "$TestsDirName" Tests
fi
cd Tests

# Test_macOS.yml must allow both runs to finish and report timeouts.
TestTimeout="${TestTimeout:-5400}"
SuperUserTestTimeout="${SuperUserTestTimeout:-1800}"

./RunAllTests --quiet --launch-per-suite --suite-order slow_first --timeout "$TestTimeout" -- --logs --log-concurrency-shutdown
sudo -E ./RunAllTests -g SuperUser --quiet --launch-per-suite --suite-order slow_first --timeout "$SuperUserTestTimeout" --no-parallel -- --logs --log-concurrency-shutdown
