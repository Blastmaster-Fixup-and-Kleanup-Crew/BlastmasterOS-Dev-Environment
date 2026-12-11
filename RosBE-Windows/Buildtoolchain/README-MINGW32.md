# Native MINGW32 RosBE environment

This activation script is for the **MSYS2 MinGW 32-bit (MINGW32) shell** and
the native Windows i386 RosBE toolchain built by
`buildtoolchain-mingw32.sh`. It is separate from the MSYS2 MSYS host setup
documented in `RosBE-Windows/MSYS2/README.md`.

## Expected toolchain layout

The build script takes a source directory and a work directory. Its output
prefix is `<work-directory>/RosBE`. The activation script expects that
installed tree to contain:

- `RosBE/bin/`: native host tools such as Bison, Flex, CMake, and Ninja;
- `RosBE/i386/bin/`: the target GCC and G++;
- `RosBE/i386/i686-w64-mingw32/bin/`: target Binutils and runtime tools.

The script does not build or download the toolchain. Build it first, then
activate it.

## Activate

Open **MSYS2 MinGW 32-bit** (the prompt must report `MSYSTEM=MINGW32`). From
the repository root, set the work directory used by the toolchain build. For
example, if the toolchain was built in `$HOME/BosDE-RosBE-Windows`:

```bash
export BOSDE_WORK_ROOT="$HOME/BosDE-RosBE-Windows"
export BOSDE_ROSBE_ROOT="$BOSDE_WORK_ROOT/RosBE"
source RosBE-Windows/Buildtoolchain/rosbe-env-mingw32.sh
```

If the build script used the repository's `RosBE-Windows/Buildtoolchain`
directory as its work directory, the defaults may be used instead:

```bash
source RosBE-Windows/Buildtoolchain/rosbe-env-mingw32.sh
```

The script sets `CC`, `CXX`, Binutils variables, Bison/Flex/CMake/Ninja
paths, and the Bison data and M4 paths. It also creates RosBE-local unprefixed
aliases for the i386 compiler tools expected by the current BlastmasterOS
`toolchain-gcc.cmake`. The aliases point only to tools found inside this
RosBE installation; the script does not silently substitute MSYS2 host tools.
RosBE directories are placed ahead of MSYS2 in `PATH`.

## Verify

Run:

```bash
rosbe_verify
```

A successful run confirms the expected tool files, reports versions and the
compiler target, then compiles and runs small C and C++ Windows executables.
The expected final line is:

```
BosDE RosBE verification: PASSED
```

You can check the active compiler directly with:

```bash
"$CC" -dumpmachine
"$CC" --version
"$CXX" --version
```

The target should be `i686-w64-mingw32`.

## Build through the BosDE helper

For the repository's normal build flow, activate this toolchain from the
MSYS2 MINGW32 shell, then run the existing helper from the Dev Environment
repository root. Set the source path if the two repositories are not siblings:

```bash
export BOSDE_WORK_ROOT="$HOME/BosDE-RosBE-Windows"
export BOSDE_ROSBE_ROOT="$BOSDE_WORK_ROOT/RosBE"
source RosBE-Windows/Buildtoolchain/rosbe-env-mingw32.sh

export ROS_ARCH=i386
export BLASTMASTEROS_SOURCE_DIR="$HOME/BlastmasterOS"
sh ./build-blastmasteros.sh
```

Replace the two example directory paths with your actual local paths. The
helper configures in the Dev Environment repository's separate
`build/BlastmasterOS` directory and builds with CMake. It does not alter the
BlastmasterOS source tree.

## Configure and build BlastmasterOS

The BlastmasterOS source repository's `configure.sh` selects its own
`toolchain-gcc.cmake`. That file expects unprefixed i386 tool names on
Windows, which the activation script exposes from the RosBE installation.

From the BlastmasterOS source root:

```bash
export ROS_ARCH=i386
sh ./configure.sh
cmake --build output-MinGW-i386 --parallel
```

If you configured from a separate build directory or selected a different
generator, use the output directory printed by the configure script.

For a separate CMake project, the script also exports `ROSBE_TOOLCHAIN_FILE`
with native Windows paths to the RosBE C and C++ compilers:

```bash
"$CMAKE" -S path/to/source -B path/to/build \
  -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE="$ROSBE_TOOLCHAIN_FILE"
```

Keep generated build directories and installed compiler binaries out of Git;
commit the build scripts and documentation, not the locally built toolchain.

## Notes

- This is a **32-bit Windows target** toolchain; it is not the MSYS2 MSYS
  host compiler and should not be activated from an MSYS, UCRT64, or MINGW64
  shell.
- Bison is a native Windows executable. The activation script supplies
  Windows-format paths for its M4 executable and data directory so its
  subprocess lookup works correctly in the MSYS2 environment.
- The CMake toolchain file is generated in the selected work directory and
  should be treated as a local generated file.
- A passing compiler smoke test proves compilation and execution of the
  test programs only. It does not prove that a full BlastmasterOS build,
  installer, or boot image succeeds.
