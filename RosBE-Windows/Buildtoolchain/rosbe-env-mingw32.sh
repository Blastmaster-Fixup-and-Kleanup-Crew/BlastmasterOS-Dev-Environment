#!/usr/bin/env bash
#
# BosDE RosBE environment for the MSYS2 MINGW32 shell.
# Activates an already-built native Windows i386 RosBE toolchain.
# Copyright 2026 BlastmasterOS contributors
# SPDX-License-Identifier: GPL-2.0-or-later
#

# This script must be sourced so its environment changes persist.
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    echo "Usage: source rosbe-env-mingw32.sh" >&2
    exit 1
fi

# The script can live in the repository while the built RosBE tree lives
# elsewhere. Set BOSDE_ROSBE_ROOT and BOSDE_WORK_ROOT to override defaults.
BOSDE_SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
export BOSDE_ROOT="${BOSDE_WORK_ROOT:-$BOSDE_SCRIPT_DIR}"
export ROSBE_ROOT="${BOSDE_ROSBE_ROOT:-$BOSDE_ROOT/RosBE}"
export ROSBE_PREFIX="$ROSBE_ROOT"
export ROSBE_ARCH_PREFIX="$ROSBE_PREFIX/i386"
export ROSBE_TARGET="i686-w64-mingw32"
export ROSBE_TARGET_PREFIX="$ROSBE_ARCH_PREFIX/$ROSBE_TARGET"

# BlastmasterOS's current Windows i386 toolchain file uses unprefixed command
# names. Create aliases inside this RosBE installation for its compiler tools.
export MINGW_TOOLCHAIN_PREFIX=""

# Target compiler and binutils.
export CC="$ROSBE_ARCH_PREFIX/bin/$ROSBE_TARGET-gcc.exe"
export CXX="$ROSBE_ARCH_PREFIX/bin/$ROSBE_TARGET-g++.exe"
export AR="$ROSBE_TARGET_PREFIX/bin/ar.exe"
export AS="$ROSBE_TARGET_PREFIX/bin/as.exe"
export LD="$ROSBE_TARGET_PREFIX/bin/ld.exe"
export RANLIB="$ROSBE_TARGET_PREFIX/bin/ranlib.exe"
export STRIP="$ROSBE_TARGET_PREFIX/bin/strip.exe"

# Native Windows host tools.
export BISON="$ROSBE_PREFIX/bin/bison.exe"
export FLEX="$ROSBE_PREFIX/bin/flex.exe"
export CMAKE="$ROSBE_PREFIX/bin/cmake.exe"
export NINJA="$ROSBE_PREFIX/bin/ninja.exe"

# Bison launches M4 as a subprocess. Both values must use Windows paths
# because the installed Bison executable is a native Win32 program.
export M4="$(cygpath -m /usr/bin/m4.exe)"
export BISON_PKGDATADIR="$(cygpath -m "$ROSBE_PREFIX/share/bison")"

export ROSBE_TOOLCHAIN_FILE="${BOSDE_TOOLCHAIN_FILE:-$BOSDE_ROOT/rosbe-i386-toolchain.cmake}"

# Put RosBE ahead of MSYS2 so target tools are selected consistently.
export PATH="$ROSBE_PREFIX/bin:$ROSBE_ARCH_PREFIX/bin:$ROSBE_TARGET_PREFIX/bin:/mingw32/bin:/usr/bin:$PATH"

rosbe_link_tool()
{
    local name="$1"
    local destination="$ROSBE_ARCH_PREFIX/bin/$name.exe"
    local candidate

    for candidate in \
        "$destination" \
        "$ROSBE_TARGET_PREFIX/bin/$name.exe" \
        "$ROSBE_ARCH_PREFIX/bin/$ROSBE_TARGET-$name.exe" \
        "$ROSBE_TARGET_PREFIX/bin/$ROSBE_TARGET-$name.exe"; do
        if [[ -f "$candidate" ]]; then
            if [[ "$candidate" != "$destination" ]]; then
                ln -sf "$candidate" "$destination"
            fi
            return 0
        fi
    done
    return 1
}

# The current BlastmasterOS i386 toolchain file looks for unprefixed commands.
# Alias only binaries found inside this RosBE installation.
for tool in gcc g++ windmc windres dlltool objcopy; do
    rosbe_link_tool "$tool" || true
done

# Generate a CMake toolchain file with Windows-format paths.
{
    printf 'set(CMAKE_SYSTEM_NAME Windows)\n'
    printf 'set(CMAKE_SYSTEM_PROCESSOR i686)\n'
    printf 'set(CMAKE_C_COMPILER "%s")\n' "$(cygpath -m "$CC")"
    printf 'set(CMAKE_CXX_COMPILER "%s")\n' "$(cygpath -m "$CXX")"
    printf 'set(CMAKE_FIND_ROOT_PATH "%s")\n' "$(cygpath -m "$ROSBE_TARGET_PREFIX")"
    printf 'set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)\n'
    printf 'set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)\n'
    printf 'set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)\n'
    printf 'set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)\n'
} > "$ROSBE_TOOLCHAIN_FILE"

rosbe_verify()
{
    local failed=0
    local tool

    echo
    echo "===== BosDE RosBE Verification ====="

    for tool in "$CC" "$CXX" "$AR" "$AS" "$LD" "$RANLIB" "$BISON" "$FLEX" "$CMAKE" "$NINJA" /usr/bin/m4.exe; do
        if [[ -f "$tool" ]]; then
            echo "[OK] $tool"
        else
            echo "[FAIL] $tool"
            failed=1
        fi
    done

    echo
    echo "===== BlastmasterOS i386 tools ====="
    for tool in gcc g++ windmc windres dlltool objcopy; do
        resolved="$(command -v "$tool" 2>/dev/null || true)"
        if [[ -n "$resolved" && "$resolved" == "$ROSBE_ARCH_PREFIX/"* ]]; then
            echo "[OK] $tool: $resolved"
        else
            echo "[FAIL] $tool is not resolving to a RosBE tool (found: ${resolved:-not found})"
            failed=1
        fi
    done

    echo
    echo "===== Versions ====="
    "$CC" --version | head -n 1
    "$CXX" --version | head -n 1
    "$BISON" --version | head -n 1
    "$FLEX" --version | head -n 1
    "$CMAKE" --version | head -n 1
    "$NINJA" --version
    /usr/bin/m4.exe --version | head -n 1

    echo
    echo "===== Target ====="
    "$CC" -dumpmachine

    echo
    echo "===== Compilation tests ====="

    local testdir
    testdir="$(mktemp -d)" || return 1

    printf '%s\n' \
        '#include <stdio.h>' \
        'int main(void) { puts("BosDE C test: OK"); return 0; }' \
        > "$testdir/test.c"

    printf '%s\n' \
        '#include <iostream>' \
        '#include <vector>' \
        '#include <algorithm>' \
        'int main() {' \
        'std::vector<int> v = {3,1,2};' \
        'std::sort(v.begin(),v.end());' \
        'std::cout << "BosDE C++ test: OK" << std::endl;' \
        'return v.front() == 1 ? 0 : 1;' \
        '}' \
        > "$testdir/test.cpp"

    if "$CC" -Wall -Wextra -O2 -mconsole "$testdir/test.c" -o "$testdir/test-c.exe" &&
       "$CXX" -std=c++14 -Wall -Wextra -O2 -mconsole "$testdir/test.cpp" -o "$testdir/test-cpp.exe"; then
        echo "[OK] C compilation"
        echo "[OK] C++ compilation"
        file "$testdir/test-c.exe"
        file "$testdir/test-cpp.exe"

        if "$testdir/test-c.exe" && "$testdir/test-cpp.exe"; then
            echo "[OK] Runtime tests"
        else
            failed=1
        fi
    else
        echo "[FAIL] Compilation"
        failed=1
    fi

    rm -rf "$testdir"

    if [[ "$failed" -eq 0 ]]; then
        echo
        echo "BosDE RosBE verification: PASSED"
    else
        echo
        echo "BosDE RosBE verification: FAILED"
    fi

    return "$failed"
}

echo
echo "BosDE RosBE environment loaded."
echo "RosBE:  $ROSBE_ROOT"
echo "Target: $ROSBE_TARGET"
echo "GCC:    $CC"
echo "G++:    $CXX"
echo "CMake:  $CMAKE"
echo "Ninja:  $NINJA"
echo "CMake toolchain: $ROSBE_TOOLCHAIN_FILE"
echo
echo "Run 'rosbe_verify' to test the environment."
