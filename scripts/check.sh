#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
swift test
swiftc -frontend -parse App/*.swift Sources/TeklifCore/*.swift

if [ "$(uname -s)" = Darwin ]; then
  xcodebuild -project TeklifimAI.xcodeproj -scheme TeklifimAI \
    -destination 'generic/platform=iOS Simulator' -configuration Debug \
    CODE_SIGNING_ALLOWED=NO build
else
  echo 'iOS derlemesi için Xcode yüklü bir Mac gerekiyor. Swift testleri ve sözdizimi kontrolü tamamlandı.'
fi
