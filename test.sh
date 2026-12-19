#!/bin/bash
set -eu
cd "$(dirname "$0")"
source ./env.sh
compile -D TESTING Sources/Localization.swift Sources/RecorderBadge/Config.swift Sources/RecorderBadge/Storage.swift Sources/RecorderBadge/Fixtures.swift Tests/*.swift -o Build/tests
Build/tests "$@"
