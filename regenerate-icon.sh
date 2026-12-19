#!/bin/bash
set -eu
cd "$(dirname "$0")"
source ./env.sh
compile BuildIcon.swift -o Build/icon
Build/icon
/usr/bin/iconutil -c icns Build/AppIcon.iconset -o Resources/AppIcon.icns
