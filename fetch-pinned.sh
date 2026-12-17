#!/bin/sh
# fetch-pinned DIRECTORY REPOSITORY REF EXPECTED
# Fetch exactly one commit (a tag or a full commit id) without history. EXPECTED is the commit id the result must have,
# or '-' when REF is a release tag whose commit is not recorded in cmake/Dependencies.cmake either.
set -eu
dir=$1 repo=$2 ref=$3 expected=$4
mkdir -p "$dir"
git -C "$dir" init -q
git -C "$dir" remote add origin "$repo"
git -C "$dir" fetch -q --depth 1 origin "$ref"
git -C "$dir" checkout -q FETCH_HEAD
actual=$(git -C "$dir" rev-parse HEAD)
if [ "$expected" != - ] && [ "$actual" != "$expected" ]; then
  echo "fetch-pinned: $repo $ref is $actual, expected $expected" >&2
  exit 1
fi
echo "fetch-pinned: $repo $ref -> $actual"
