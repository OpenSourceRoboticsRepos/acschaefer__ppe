#!/bin/bash
# Build Cpufit/Gpufit (double precision, as the upstream CMake default) and their
# MEX bindings for GNU Octave. The upstream CMake needs MATLAB (find_package(Matlab))
# and an undefined add_boost_test() helper, so the sources are compiled directly.
set -euo pipefail
SRC=${1:-/ppe/gpufit}
OUT=${2:-/opt/ppe_mex}
ARCH=${CUDA_ARCH:-86}
mkdir -p "$OUT"
cd "$OUT"
DEF="-DGPUFIT_DOUBLE"
# Gpufit 1.1 sources rely on transitive <cmath>/<cstring> includes that newer GCC no longer provides.
INC="-include cmath -include cstring -include limits"
# Both libraries define C++ classes with the same names (FitInterface, Info, LMFit...).
# Upstream CMake builds them with hidden visibility; without it the symbols interpose
# when both MEX files are loaded in one process and Gpufit runs Cpufit code.
VIS="-fvisibility=hidden -fvisibility-inlines-hidden"

echo "[build] libCpufit.so"
g++ -O2 -std=c++14 -fPIC -shared $DEF $INC $VIS -o libCpufit.so \
  $SRC/Cpufit/cpufit.cpp $SRC/Cpufit/info.cpp $SRC/Cpufit/lm_fit.cpp \
  $SRC/Cpufit/lm_fit_cpp.cpp $SRC/Cpufit/interface.cpp

echo "[build] libGpufit.so (sm_$ARCH)"
mkdir -p gpu_obj
for f in lm_fit_cuda.cu cuda_kernels.cu info.cu gpu_data.cu cuda_gaussjordan.cu; do
  nvcc -O2 -std=c++14 $DEF -Xcompiler -fPIC,-fvisibility=hidden \
    -gencode arch=compute_$ARCH,code=sm_$ARCH -gencode arch=compute_$ARCH,code=compute_$ARCH \
    -c $SRC/Gpufit/$f -o gpu_obj/${f%.cu}_cu.o
done
for f in gpufit.cpp info.cpp lm_fit.cpp lm_fit_cuda.cpp interface.cpp; do
  g++ -O2 -std=c++14 $DEF $INC $VIS -fPIC -I/usr/local/cuda/include -c $SRC/Gpufit/$f -o gpu_obj/${f%.cpp}_cpp.o
done
g++ -shared -o libGpufit.so gpu_obj/*.o -L/usr/local/cuda/lib64 -lcudart

echo "[build] MEX files"
# Octave's mxGetPr() returns a non-NULL pointer for an empty array, MATLAB returns NULL.
# Gpufit/Cpufit test the weights/user_info pointers for NULL, so with Octave an empty
# `weights` ([]) would be read as garbage weights. Patch copies of the MEX sources.
mkdir -p mexsrc
for m in Cpufit/matlab/mex/CpufitMex.cpp Gpufit/matlab/mex/GpufitMex.cpp; do
  sed -e 's|(REAL\*)mxGetPr(prhs\[1\])|(mxIsEmpty(prhs[1]) ? NULL : (REAL*)mxGetPr(prhs[1]))|' \
      -e 's|(int\*)mxGetPr(prhs\[11\])|(mxIsEmpty(prhs[11]) ? NULL : (int*)mxGetPr(prhs[11]))|' \
      $SRC/$m > mexsrc/$(basename $m)
  grep -q 'mxIsEmpty(prhs\[1\])' mexsrc/$(basename $m) || { echo "patch failed for $m"; exit 1; }
done
export LDFLAGS="-Wl,-rpath,$OUT"
mkoctfile --mex $DEF -I$SRC -o CpufitMex.mex mexsrc/CpufitMex.cpp -L. -lCpufit
mkoctfile --mex $DEF -I$SRC -o GpufitMex.mex mexsrc/GpufitMex.cpp -L. -lGpufit
mkoctfile --mex $DEF -I$SRC -o GpufitCudaAvailableMex.mex \
  $SRC/Gpufit/matlab/mex/GpufitCudaAvailableMex.cpp -L. -lGpufit
rm -rf gpu_obj mexsrc
ls -la "$OUT"
