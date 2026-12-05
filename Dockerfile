# PPE: Probabilistic Plane Extraction (Schaefer et al., ICRA 2019) -- replication image.
#
# The upstream code is MATLAB (R2018a + Computer Vision / Optimization toolboxes) with a
# customized Gpufit/Cpufit (CUDA/C++) Levenberg-Marquardt library for the ray-plane model.
# This image runs it under GNU Octave instead: Cpufit/Gpufit and their MEX bindings are
# compiled for Octave (docker/build_fit.sh), and tiny shims replace the toolbox functions
# pcextrpln needs (pointCloud, pcread for ASCII PCD, optimoptions) -- docker/octave_compat/.
# Upstream files are used unmodified.
#
# Build:
#   docker build --progress=plain -t osrr/acschaefer__ppe:demo .
# Run the demo (GPU; extracts planes from data/test_100.pcd and scores them against the
# ground-truth labels with the paper's SegComp metric, prints "[demo] RESULT: PASS|FAIL"):
#   docker run --rm --gpus all --name osrr_ppe osrr/acschaefer__ppe:demo
# CPU only (Cpufit), or both back-ends:
#   docker run --rm --name osrr_ppe osrr/acschaefer__ppe:demo /opt/ppe_docker/run_demo.sh cpu
#   docker run --rm --gpus all --name osrr_ppe osrr/acschaefer__ppe:demo /opt/ppe_docker/run_demo.sh both
# Env: PPE_PCD (organized ASCII PCD), PPE_E (stopping error increment, default 0.1).
FROM nvidia/cuda:12.6.3-devel-ubuntu24.04

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
        octave octave-dev g++ make ca-certificates \
    && rm -rf /var/lib/apt/lists/*

COPY gpufit /ppe/gpufit
COPY docker/build_fit.sh /opt/ppe_docker/build_fit.sh
ARG CUDA_ARCH=86
RUN CUDA_ARCH=${CUDA_ARCH} /opt/ppe_docker/build_fit.sh /ppe/gpufit /opt/ppe_mex

COPY matlab /ppe/matlab
COPY data /ppe/data
COPY docker/octave_compat /opt/ppe_compat
COPY docker/run_demo.m docker/run_demo.sh /opt/ppe_docker/

ENV NVIDIA_DRIVER_CAPABILITIES=compute,utility
WORKDIR /ppe/matlab
CMD ["/opt/ppe_docker/run_demo.sh"]
