#!/bin/bash
set -eu
cd "$(dirname "$0")"
source ./env.sh
compile -D TESTING Sources/Localization.swift Sources/RecorderBadge/{Config,Storage,Fixtures,Recordings,BadgeWave,UploadClipboard,Desk}.swift Tests/*.swift -o Build/tests
Build/tests "$@"
