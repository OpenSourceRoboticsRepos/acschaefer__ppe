# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

PPE (Probabilistic Plane Extraction) -- implementation of Schaefer, Vertens, Buescher, Burgard,
"A Maximum Likelihood Approach to Extract Finite Planes from 3-D Laser Scans", ICRA 2019.
Input: an organized 3-D point cloud (sensor frame). Output: a set of finite planes. The
algorithm is a greedy maximum-likelihood search: every 4-point neighbourhood pattern is first
fitted as a candidate plane, then planes are created, extended by one point, or merged --
always choosing the action with the smallest increase in error (radial Gaussian noise,
exact ray directions) -- until a stopping criterion (`'e'` error increment and/or `'n'`
number of planes) is met. Upstream target: MATLAB R2018a with Computer Vision and
Optimization toolboxes; optional CUDA acceleration through a customized Gpufit.

## Layout

- `matlab/pcextrpln.m` -- the method. `pcextrpln(pc, 'e', 0.1, 'device', 'mat'|'cpu'|'gpu')`.
  `'mat'` uses `lsqcurvefit` with `rxp` (**`rxp.m` is not in the repo**, so only `'cpu'`
  (Cpufit MEX) and `'gpu'` (Gpufit MEX for the initial candidate fits, Cpufit afterwards) work).
  Returns a struct array `res(k).plane(i).{index,error,param}`; `param` is 3 points (3x3)
  defining the plane, `index` linear indices into the organized grid.
- `matlab/rmatompln.m` -- drop single-point planes; `plotseg.m`/`plotplane.m` -- plotting.
- `matlab/experiments/` -- paper experiments: `gendata.m` (downloads SegComp/SynPEB),
  `runexp.m`, `evalexp.m`, `segcompeval.m` (SegComp metric: correct/over/under/missed/noise),
  `ploteval.m`; `extrplnmsac.m` is the MSAC baseline.
- `gpufit/` -- fork of Gpufit 1.1 with an added model `PLANETORAYS = 8`
  (`Gpufit/models/planetorays.cuh`, CPU side `Gpufit/models/rayxpln.h`); `Cpufit/` is the
  CPU counterpart. MATLAB bindings in `Gpufit/matlab`, `Cpufit/matlab`.
- `data/test_100.pcd` (ASCII, 100x100) and `data/test_500.pcd` (binary_compressed,
  500x500): SynPEB-like scans; the `intensity` field holds ground-truth plane labels (>= 10).

## Build (upstream)

MATLAB: build `gpufit` with CMake (needs MATLAB for the MEX targets) and add the produced
MEX files plus `matlab/` to the path. Note: the upstream CMake calls an undefined
`add_boost_test()` from `Gpufit/CMakeLists.txt`.

## Docker (Octave replication)

`Dockerfile` (CUDA 12.6 devel, Ubuntu 24.04, Octave 8.4):
- `docker/build_fit.sh` compiles libCpufit/libGpufit (double precision, sm_86) directly with
  g++/nvcc and the three MEX files with `mkoctfile --mex` into `/opt/ppe_mex`.
- `docker/octave_compat/` -- shims for MATLAB toolbox functions: `pointCloud` (classdef with
  Location/Intensity/Count), `pcread` (ASCII PCD only), `optimoptions` (stub).
- `docker/run_demo.m` / `run_demo.sh [gpu|cpu|both]` -- runs `pcextrpln` on
  `data/test_100.pcd` with `e = 0.1`, removes atomic planes, scores with `segcompeval`
  (tcomp 0.8) against the intensity labels, prints `[demo] RESULT: PASS|FAIL`
  (PASS = at least half of the GT planes correctly segmented).

```bash
docker build --progress=plain -t osrr/acschaefer__ppe:demo .
docker run --rm --gpus all --name osrr_ppe osrr/acschaefer__ppe:demo            # GPU
docker run --rm --name osrr_ppe osrr/acschaefer__ppe:demo /opt/ppe_docker/run_demo.sh cpu
```

Gotchas handled in `build_fit.sh`: Gpufit 1.1 needs `-include cmath` with modern GCC; both
libraries must be built with `-fvisibility=hidden` (same C++ class names in Cpufit and Gpufit
interpose otherwise); the MEX sources are copied and patched so an empty `weights`/`user_info`
becomes NULL (Octave's `mxGetPr([])` is non-NULL). `cpufit.m` calls `tic` internally, so time
callers with `t0 = tic; toc(t0)`.
Result on test_100.pcd (e = 0.1): 30 planes, 10/12 GT planes correct, identical on GPU (~60 s) and CPU (~130 s).

<!-- osrr-prebuilt-image -->
- Prebuilt image (instead of building): the fork's GitHub Actions workflow (`.github/workflows/osrr-docker.yml`)
  builds this Dockerfile on every push to `osrr-replication` and publishes it as a public package (linux/amd64):
  `docker pull ghcr.io/opensourceroboticsrepos/acschaefer__ppe:demo`
  `docker tag ghcr.io/opensourceroboticsrepos/acschaefer__ppe:demo osrr/acschaefer__ppe:demo`
  then use the same `docker run` command as above. The demo itself still runs locally (data/GPU as noted above).
