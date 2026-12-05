function opt = optimoptions(solver, varargin)
  % Stub for MATLAB's optimoptions (Optimization Toolbox). pcextrpln builds
  % these options unconditionally but only uses them for device='mat'.
  opt = struct('solver', solver);
  for k = 1:2:numel(varargin)
    opt.(varargin{k}) = varargin{k+1};
  end
end
