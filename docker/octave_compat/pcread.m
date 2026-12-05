function pc = pcread(fname)
  % Minimal PCD reader (DATA ascii) returning an organized pointCloud
  % (HEIGHT x WIDTH x 3), as MATLAB's pcread does for organized clouds.
  fid = fopen(fname, 'r');
  if fid < 0, error('pcread: cannot open %s', fname); end
  fields = {}; w = 0; h = 1; data = '';
  while true
    l = fgetl(fid);
    if ~ischar(l), break; end
    if isempty(l) || l(1) == '#', continue; end
    t = strsplit(strtrim(l));
    switch upper(t{1})
      case 'FIELDS', fields = t(2:end);
      case 'WIDTH',  w = str2double(t{2});
      case 'HEIGHT', h = str2double(t{2});
      case 'DATA',   data = t{2}; break;
    end
  end
  if ~strcmpi(data, 'ascii')
    fclose(fid);
    error('pcread (Octave shim): only DATA ascii is supported, got %s', data);
  end
  M = fscanf(fid, '%f', [numel(fields), Inf])';
  fclose(fid);
  ix = find(strcmp(fields,'x')); iy = find(strcmp(fields,'y')); iz = find(strcmp(fields,'z'));
  % PCD stores row-major (row = one of HEIGHT lines of WIDTH points).
  loc = single(zeros(h, w, 3));
  cols = [ix iy iz];
  for k = 1:3
    loc(:,:,k) = reshape(M(:,cols(k)), w, h)';
  end
  ii = find(strcmp(fields,'intensity'));
  if ~isempty(ii)
    inten = single(reshape(M(:,ii), w, h)');
  else
    inten = [];
  end
  pc = pointCloud(loc, 'Intensity', inten);
end
