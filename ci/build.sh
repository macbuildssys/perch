#!/bin/sh
# Created on Tue Dec  8 10:00:00 2026
#
# @author: macbuildssys

# Builds the package, installs it and runs any tests on a clean Debian or Ubuntu
# system. Run as root from the project folder, for example inside a container
set -e
export DEBIAN_FRONTEND=noninteractive LC_ALL=C.UTF-8

apt-get update
apt-get install -y --no-install-recommends \
    cmake g++ make extra-cmake-modules file dpkg-dev \
    qt6-base-dev qt6-declarative-dev qt6-declarative-dev-tools qml6-module-qttest \
    libkf6windowsystem-dev libkf6kio-dev libkf6service-dev libkf6solid-dev

cmake -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel
(cd build && cpack)

# Fails if something the package depends on is missing from this system
apt-get install -y --no-install-recommends ./build/perch_*.deb

# The tests folder is not in the repository, so they run only where it exists
if [ -d tests ]; then
    QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -import build/qml -input tests
else
    echo "No tests folder: checked the build and the install only"
fi
