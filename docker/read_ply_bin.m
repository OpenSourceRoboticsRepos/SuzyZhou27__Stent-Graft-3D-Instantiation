function [V, F] = read_ply_bin(fname)
% Minimal reader for the bundled binary little-endian PLY
% (vertex: float x y z nx ny nz; face: uchar count + int indices, triangles).
fid = fopen(fname, 'r', 'ieee-le');
nv = 0; nf = 0;
while true
  l = strtrim(fgetl(fid));
  t = strsplit(l, ' ');
  if strcmp(t{1}, 'element') && strcmp(t{2}, 'vertex'), nv = str2double(t{3}); end
  if strcmp(t{1}, 'element') && strcmp(t{2}, 'face'),   nf = str2double(t{3}); end
  if strcmp(l, 'end_header'), break; end
end
V = fread(fid, [6 nv], 'float32')'; V = double(V(:,1:3));
B = fread(fid, [13 nf], 'uint8=>uint8');          % 1 count byte + 3 int32
assert(all(B(1,:) == 3), 'only triangle faces supported');
F = double(reshape(typecast(reshape(B(2:13,:), [], 1), 'int32'), 3, nf)') + 1;
fclose(fid);
end
