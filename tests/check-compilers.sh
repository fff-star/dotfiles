#!/usr/bin/env bash
# Verify both compiler families, standard headers, linking and execution.
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
cat > test.c <<'EOF'
#include <stdio.h>
int main(void) { puts("C works"); return 0; }
EOF
cat > test.cpp <<'EOF'
#include <iostream>
#include <vector>
int main() { std::cout << std::vector<int>{42}.at(0); }
EOF
for compiler in gcc clang; do
    "$compiler" -std=c17 test.c -o test-c
    [[ $(./test-c) == 'C works' ]]
    echo "PASS  $compiler compiled and ran C17"
done
for compiler in g++ clang++; do
    "$compiler" -std=c++20 test.cpp -o test-cpp
    [[ $(./test-cpp) == 42 ]]
    echo "PASS  $compiler compiled and ran C++20"
done
