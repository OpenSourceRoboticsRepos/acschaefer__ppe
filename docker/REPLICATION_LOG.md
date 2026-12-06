---
venue: ICRA
year: 2019
repo: acschaefer__ppe
url: https://github.com/acschaefer/ppe
commit: 8804bba
paper: A Maximum Likelihood Approach to Extract Finite Planes from 3-D Laser Scans
languages: MATLAB, C++, CUDA
ros: none
upstream_docker: none
replication_files: CLAUDE.md, Dockerfile, docker/build_fit.sh, docker/octave_compat/{pointCloud,pcread,optimoptions}.m, docker/run_demo.m, docker/run_demo.sh
base_image: nvidia/cuda:12.6.3-devel-ubuntu24.04
gpu_required: optional
data: bundled (data/test_100.pcd, 100x100 organized scan with ground-truth plane labels)
demo: pcextrpln (e=0.1) on the bundled 100x100 scan under GNU Octave 8.4 with Gpufit (GPU) and Cpufit (CPU) MEX, scored against GT labels with the paper's segcompeval (tcomp 0.8)
run_command: docker build --progress=plain -t osrr/acschaefer__ppe:demo . && docker run --rm --gpus all --name osrr_ppe osrr/acschaefer__ppe:demo /opt/ppe_docker/run_demo.sh both
result: success
result_detail: "test_100 scan: 30 planes extracted, 10/12 GT planes correctly segmented, 1 under-seg, 0 missed, 19 small noise planes; GPU (59.5 s) and CPU (130 s) results identical"
fixes: run MATLAB code in Octave with shims for pointCloud/pcread/optimoptions; build Cpufit/Gpufit + MEX by hand (upstream CMake needs MATLAB and calls undefined add_boost_test); -include cmath/cstring/limits for newer GCC; -fvisibility=hidden so Cpufit/Gpufit C++ symbols do not interpose; patch MEX copies so empty weights map to NULL (Octave mxGetPr on [] is non-NULL); explicit tic id in demo since cpufit.m resets tic
image_size: 8.44 GB
build_minutes: 13
work_minutes: 50
date: "2026-12-04"
---

## Summary

PPE (probabilistic plane extraction) is MATLAB code (R2018a + Computer Vision and
Optimization toolboxes) plus a customized Gpufit/Cpufit library with a ray-plane model
(`PLANETORAYS = 8`). It was replicated under GNU Octave 8.4 in a CUDA 12.6 image: the two fit
libraries and their MEX bindings are compiled for Octave, and three small shims stand in for the
toolbox functions. The demo extracts planes from the bundled organized test scan and evaluates
them with the repo's own SegComp evaluation (`segcompeval`) against the ground-truth labels in
the PCD intensity channel. Both GPU and CPU back-ends give the same result: 10 of 12
ground-truth planes are correctly segmented.

## Repository

- `matlab/pcextrpln.m`: the method (greedy create/extend/merge, maximum likelihood with radial
  noise). Devices: `'mat'` (lsqcurvefit + `rxp`), `'cpu'` (Cpufit MEX), `'gpu'` (Gpufit MEX for
  the ~170k initial candidate fits, Cpufit for the incremental refits).
- `rxp.m` is not in the repository, so the `'mat'` device (and the plotting with
  `display`) cannot run. `'cpu'`/`'gpu'` do not need it.
- `matlab/experiments/`: paper experiments (`gendata`, `runexp`, `evalexp`, `segcompeval`,
  `ploteval`, MSAC baseline).
- `gpufit/`: Gpufit 1.1 fork with the ray-plane model. `data/`: test_100.pcd (ASCII), test_500.pcd
  (binary_compressed).

## Steps

1. Triage: MATLAB with toolbox-only functions (`pointCloud`, `pcread`, `optimoptions`,
   `lsqcurvefit`). The core algorithm uses plain MATLAB plus the fit MEX files, so it looked
   Octave-compatible. Wrote shims in `docker/octave_compat/`: a `pointCloud` classdef
   (Location/Intensity/Count), an ASCII PCD `pcread` returning an organized HxWx3 cloud, and a
   stub `optimoptions` (used only by `'mat'`).
2. Upstream CMake needs `find_package(Matlab)` for the MEX targets and calls an undefined
   `add_boost_test()`. `docker/build_fit.sh` compiles everything directly: libCpufit (g++),
   libGpufit (nvcc sm_86 + PTX, `-DGPUFIT_DOUBLE` as the CMake default), and the MEX files
   with `mkoctfile --mex`.
3. First build: `lm_fit_cpp.cpp: error: 'sqrt' is not a member of 'std'` (and exp/sin/cos/fabs):
   the code relies on transitive includes. Fix: `-include cmath -include cstring -include limits`.
4. First run: `res(0): subscripts must be ...` (no result). A single Cpufit call returned
   `state 2 (singular Hessian), chi 0, 0 iterations`. Cause: with Octave, `mxGetPr([])` returns a
   non-NULL pointer (MATLAB returns NULL), so `weights = []` was read as garbage weights. Fix:
   build patched copies of `CpufitMex.cpp`/`GpufitMex.cpp` that map empty `weights`/`user_info` to
   NULL (sed in build_fit.sh; upstream files untouched).
5. Gpufit then failed with `maximum absolute number of data points exceeded` followed by
   `double free or corruption`. Cause: both libraries define C++ classes with the same names
   (FitInterface, Info, LMFit). Without the hidden visibility that the upstream CMake sets, the
   symbols interposed once both MEX files were loaded. Fix: `-fvisibility=hidden`.
6. Full run passes on the GPU and the CPU. The reported time was wrong (0.1 s) because `cpufit.m`
   calls `tic` itself, so the demo now uses `t0 = tic; toc(t0)`.

## Result

```
=== PPE plane extraction, device=gpu ===
[demo] point cloud /ppe/data/test_100.pcd: 100x100 organized, 10000 points
[demo] CUDA available: 1
[demo] pcextrpln(device=gpu, e=0.1) finished in 59.5 s, 1 result(s), 6575 steps
[demo] extracted planes (>1 point): 30; covering 9999 / 10000 points
[demo] planes with >= 100 points: 10
[demo] SegComp eval (tcomp=0.8): GT planes 12, extracted 30, correct 10, over 0, under 1, missed 0, noise 19
[demo] RESULT: PASS (10/12 ground-truth planes correctly segmented)
=== PPE plane extraction, device=cpu ===
[demo] point cloud /ppe/data/test_100.pcd: 100x100 organized, 10000 points
[demo] pcextrpln(device=cpu, e=0.1) finished in 130.0 s, 1 result(s), 6575 steps
[demo] extracted planes (>1 point): 30; covering 9999 / 10000 points
[demo] planes with >= 100 points: 10
[demo] SegComp eval (tcomp=0.8): GT planes 12, extracted 30, correct 10, over 0, under 1, missed 0, noise 19
[demo] RESULT: PASS (10/12 ground-truth planes correctly segmented)
```

## How to reproduce

```bash
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/acschaefer__ppe.git
cd acschaefer__ppe
docker build --progress=plain -t osrr/acschaefer__ppe:demo .
docker run --rm --gpus all --name osrr_ppe osrr/acschaefer__ppe:demo                              # GPU
docker run --rm --name osrr_ppe osrr/acschaefer__ppe:demo /opt/ppe_docker/run_demo.sh cpu          # CPU only
docker run --rm --gpus all --name osrr_ppe osrr/acschaefer__ppe:demo /opt/ppe_docker/run_demo.sh both
```
Options: `-e PPE_E=<error increment>` and `-e PPE_PCD=<organized ASCII PCD>`.

## Limitations / notes

- Runs on Octave, not MATLAB. A CPU-only path exists (`run_demo.sh cpu`, about 2x slower).
- The `'mat'` device and the `display` plotting need `rxp.m`, which the repository does not
  include. Only the Cpufit/Gpufit paths are replicated.
- The pcread shim only reads ASCII PCD, so `data/test_500.pcd` (binary_compressed) is not used.
- The paper's full experiments (`gendata`/`runexp`/`evalexp` on SegComp and SynPEB) were not run.
  They download the external datasets and rely on `lsqcurvefit`+`rxp` for the GT fits.
- The PASS threshold (at least 50% of GT planes correctly segmented at tcomp 0.8) is the demo's
  own choice. The 10/12 figure is for this one scan, not a reproduction of the paper's tables.
- `cpufit.m` sets a user-supplied `user_info_size` back to 0 (upstream quirk). It is harmless
  because Cpufit reads `user_info` through the pointer.
- The image is large (8.4 GB) because it uses the CUDA devel base with Octave.
