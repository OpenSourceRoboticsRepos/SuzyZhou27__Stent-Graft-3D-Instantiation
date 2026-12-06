% Headless replication demo for Stent-Graft-3D-Instantiation (Octave).
% Runs the computational part of the upstream Demo.m unchanged (everything
% before "%% Result Plot"), then evaluates the instantiated 3D shape against
% the bundled data and writes outputs to /out.
warning('off', 'all');
pkg load statistics            % knnsearch (used by Stent_Shape_Interpolation)
pkg load image                 % imshow (figure only)
addpath('/opt/stent/docker'); cd /opt/stent
outdir = '/out';

src = fileread('Demo.m');
k = strfind(src, '%% Result Plot'); src = src(1:k-1);
src = strrep(src, 'close all; clear; clc;', '');
t0 = tic; eval(src); t_pipe = toc(t0);
% timing of the per-loop RPnP instantiation only (core of the method)
t0 = tic; for r = 1:20, for j = 1:N_LOOP, Shape_Instantiation(XXf(:,5*j-4:5*j), xxp(:,5*j-4:5*j)); end, end
t_rpnp = toc(t0)/20;

printf('[demo] markers: %d loops x %d markers, 2D from fluoroscopy frame (Image.mat 512x512)\n', N_LOOP, N_MARK);
printf('[demo] per-loop RPnP reprojection error (normalised units): %s\n', sprintf('%.2e ', Error_pro));
printf('[demo] full pipeline (RPnP + alignment + interpolation) time: %.3f s; RPnP for 5 loops: %.1f ms\n', t_pipe, 1000*t_rpnp);
S = Stent_Graft_Sha.ver; Fs = Stent_Graft_Sha.face;
printf('[demo] instantiated mesh: %d vertices, %d faces\n', rows(S), rows(Fs));

% 1) markers: rigid Procrustes residual between instantiated markers and Marker_Position_3D
M = Marker_Position_3D;
[~, Z] = procrustes(M, XXc, 'scaling', false);
em = sqrt(sum((Z - M).^2, 2));
printf('[demo] marker shape error (rigid-aligned to Marker_Position_3D): mean %.2f mm, max %.2f mm\n', mean(em), max(em));

% 2) mesh: distance to the bundled ground-truth mesh "Stent Graft.ply"
[V, F] = read_ply_bin('Data/Stent Graft.ply');
function d = nn(A, B, idxout)
  d = zeros(rows(A), 1);
  for i = 1:2000:rows(A)
    j = i:min(i+1999, rows(A));
    D = sum(A(j,:).^2, 2) + sum(B.^2, 2)' - 2*A(j,:)*B';
    d(j) = sqrt(max(min(D, [], 2), 0));
  end
end
function idx = nnidx(A, B)
  idx = zeros(rows(A), 1);
  for i = 1:2000:rows(A)
    j = i:min(i+1999, rows(A));
    D = sum(A(j,:).^2, 2) + sum(B.^2, 2)' - 2*A(j,:)*B';
    [~, idx(j)] = min(D, [], 2);
  end
end
d_raw = 0.5*(mean(nn(S, V)) + mean(nn(V, S)));
% translation-only ICP (removes the global offset, mostly along the X-ray depth axis)
T = [0 0 0]; Ss = S(1:4:end, :);
for it = 1:30
  idx = nnidx(Ss + T, V); T = T + mean(V(idx,:) - (Ss + T));
end
dA = nn(S + T, V); dB = nn(V, S + T);
d_tr = 0.5*(mean(dA) + mean(dB));
printf('[demo] mesh vs GT (Stent Graft.ply, %d verts), no alignment: mean symmetric distance %.2f mm\n', rows(V), d_raw);
printf('[demo] mesh vs GT after translation-only alignment T=[%.1f %.1f %.1f] mm: mean %.2f mm (inst->GT %.2f, GT->inst %.2f), 95th pct %.2f mm\n', ...
       T, d_tr, mean(dA), mean(dB), prctile([dA; dB], 95));
printf('[demo] paper (RAL 2018) reports average distance error 1-3 mm, angle error ~4 deg\n');

% outputs
if exist(outdir, 'dir')
  fid = fopen(fullfile(outdir, 'instantiated_stent_graft.ply'), 'w');
  fprintf(fid, 'ply\nformat ascii 1.0\nelement vertex %d\nproperty float x\nproperty float y\nproperty float z\nelement face %d\nproperty list uchar int vertex_indices\nend_header\n', rows(S), rows(Fs));
  fprintf(fid, '%.4f %.4f %.4f\n', S'); fprintf(fid, '3 %d %d %d\n', (Fs - 1)'); fclose(fid);
  try
    load('Data/Image.mat'); graphics_toolkit gnuplot; h = figure('visible', 'off');
    subplot(1,2,1); imshow(Image); hold on;
    plot(Marker_Position_2D(:,1), Marker_Position_2D(:,2), 'w.', 'MarkerSize', 10); hold off;
    subplot(1,2,2); Vs = V(1:5:end,:); Sv = S(1:5:end,:) + T;
    plot3(Vs(:,1), Vs(:,2), Vs(:,3), 'r.', 'MarkerSize', 1); hold on;
    plot3(Sv(:,1), Sv(:,2), Sv(:,3), 'b.', 'MarkerSize', 1); hold off;
    axis equal; view([0 0]); title('instantiated (blue) vs GT (red)');
    print(h, fullfile(outdir, 'result.png'), '-dpng', '-r80');
    printf('[demo] wrote %s/instantiated_stent_graft.ply and result.png\n', outdir);
  catch err
    printf('[demo] figure skipped: %s\n', err.message);
  end
end

ok = rows(S) == 32400 && all(Error_pro < 0.01) && mean(em) < 3 && d_tr < 3;
if ok, printf('[demo] RESULT: PASS\n'); else, printf('[demo] RESULT: FAIL\n'); end
