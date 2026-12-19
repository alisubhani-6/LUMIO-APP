#!/bin/bash
set -e

git clone https://github.com/flutter/flutter.git -b stable --depth 1

cd flutter
git fetch --depth 1 origin 02085feb3f
git checkout 02085feb3f
cd ..

./flutter/bin/flutter config --enable-web

./flutter/bin/flutter --version

./flutter/bin/flutter pub get

./flutter/bin/flutter build web --release