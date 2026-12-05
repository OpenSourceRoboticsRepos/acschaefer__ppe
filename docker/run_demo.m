% Headless PPE demo for GNU Octave: extract planes from the bundled organized
% test scan, evaluate against the ground-truth labels stored in the PCD
% intensity channel (values >= 10 are plane ids) with the paper's SegComp
% metric (segcompeval, tcomp = 0.8), and print a PASS/FAIL line.
%
% Environment: PPE_PCD (default /ppe/data/test_100.pcd), PPE_DEVICE (gpu|cpu,
% default gpu), PPE_E (stopping error increment, default 0.1 as in README).
1;
pcfile = getenv('PPE_PCD');   if isempty(pcfile), pcfile = '/ppe/data/test_100.pcd'; end
device = getenv('PPE_DEVICE'); if isempty(device), device = 'gpu'; end
e = str2double(getenv('PPE_E')); if isnan(e), e = 0.1; end

addpath('/opt/ppe_compat');
addpath('/opt/ppe_mex');
addpath('/ppe/gpufit/Gpufit/matlab');
addpath('/ppe/gpufit/Cpufit/matlab');
addpath('/ppe/matlab');
addpath('/ppe/matlab/experiments');

pc = pcread(pcfile);
printf('[demo] point cloud %s: %dx%d organized, %d points\n', pcfile, ...
       size(pc.Location,1), size(pc.Location,2), pc.Count);
if strcmpi(device, 'gpu')
  printf('[demo] CUDA available: %d\n', gpufit_cuda_available());
end

t0 = tic;  % (cpufit.m calls tic/toc itself, so use an explicit timer id)
res = pcextrpln(pc, 'e', e, 'device', device);
t = toc(t0);
printf('[demo] pcextrpln(device=%s, e=%g) finished in %.1f s, %d result(s), %d steps\n', ...
       device, e, t, numel(res), res(end).steps);

r = rmatompln(res(end));
pln = r.plane;
npts = arrayfun(@(p) numel(p.index), pln);
printf('[demo] extracted planes (>1 point): %d; covering %d / %d points\n', ...
       numel(pln), sum(npts), pc.Count);
printf('[demo] planes with >= 100 points: %d\n', sum(npts >= 100));

gti = unique(pc.Intensity); gti = gti(gti >= 10);
ngt = numel(gti);
[nms, ncorr, nover, nundr, nmiss, nnois] = segcompeval(pc, pln, [], 0.8);
printf('[demo] SegComp eval (tcomp=0.8): GT planes %d, extracted %d, correct %d, over %d, under %d, missed %d, noise %d\n', ...
       ngt, nms, ncorr, nover, nundr, nmiss, nnois);

save('-text', sprintf('/tmp/ppe_result_%s.txt', device), 'npts', 'ncorr', 'ngt', 't');

ok = ngt > 0 && ncorr >= 0.5 * ngt;
if ok
  printf('[demo] RESULT: PASS (%d/%d ground-truth planes correctly segmented)\n', ncorr, ngt);
else
  printf('[demo] RESULT: FAIL (%d/%d ground-truth planes correctly segmented)\n', ncorr, ngt);
  exit(1);
end
