#!/bin/sh
# wm/build.sh <root> : compiles the title-bar plugin against this Debian's Wayfire and puts it under <root>.
set -e
cd "$(dirname "$0")"; lib=$1$(pkg-config --variable=libdir wayfire)/wayfire; mkdir -p "$lib" "$1/usr/share/wayfire/metadata"
# shellcheck disable=SC2046
g++ -std=c++17 -O2 -fPIC -shared -DWLR_USE_UNSTABLE -Wall -Wno-unused-parameter orion-deco.cpp -o "$lib/liborion-deco.so" $(pkg-config --cflags wayfire cairo pango pangocairo pixman-1) $(pkg-config --libs cairo pango pangocairo) -Wl,--strip-all
cp orion-deco.xml "$1/usr/share/wayfire/metadata/"; ls -la "$lib/liborion-deco.so"
