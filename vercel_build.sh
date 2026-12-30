#!/bin/bash
set -e

if [ ! -d "_flutter" ]; then
  git clone https://github.com/flutter/flutter.git --depth 1 -b stable _flutter
fi
export PATH="$PATH:$(pwd)/_flutter/bin"

if [ ! -f ".env" ]; then
  if [ -f ".env.example" ]; then
    cp .env.example .env
  else
    touch .env
  fi
fi

flutter config --no-analytics
flutter config --enable-web
flutter pub get
flutter build web --release