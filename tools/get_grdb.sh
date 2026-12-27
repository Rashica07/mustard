#!/bin/zsh
# Fetches GRDB and patches it to use SQLCipher. Run once before building the Mac app. Kept out of git.
set -e
cd "${0:A:h}/../apple"
[ -f vendor/GRDB/.patched ] && exit 0
rm -rf vendor/GRDB
git clone -q --depth 1 --branch v7.12.1 https://github.com/groue/GRDB.swift.git vendor/GRDB
git -C vendor/GRDB apply ../../patches/grdb-7.12.1-sqlcipher.patch
touch vendor/GRDB/.patched
