classdef pointCloud
  % Minimal stand-in for MATLAB's Computer Vision Toolbox pointCloud
  % (only what pcextrpln/segcompeval use): Location, Intensity, Count.
  properties
    Location = zeros(0,3);
    Intensity = [];
  end
  properties (Dependent)
    Count
  end
  methods
    function obj = pointCloud(loc, varargin)
      obj.Location = loc;
      for k = 1:2:numel(varargin)
        if strcmpi(varargin{k}, 'Intensity')
          obj.Intensity = varargin{k+1};
        end
      end
    end
    function n = get.Count(obj)
      n = numel(obj.Location) / 3;
    end
  end
end
