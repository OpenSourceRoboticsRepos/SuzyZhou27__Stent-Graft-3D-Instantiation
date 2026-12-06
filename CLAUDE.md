# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

MATLAB code for Zhou et al., "Real-Time 3-D Shape Instantiation From Single Fluoroscopy Projection for Fenestrated Stent Graft Deployment" (RAL 2018). It recovers the 3D shape of a fenestrated stent graft from the 2D positions of radiopaque markers in a single fluoroscopy image. Each of the 5 stent loops carries 5 markers. For each loop the method solves a PnP problem (a modified RPnP) to get its pose, then aligns neighbouring segments with the known gaps and interpolates the fabric between loops to build a full mesh.

No build system and no dependencies beyond core MATLAB plus `knnsearch` (Statistics Toolbox) and `imshow` (Image Processing Toolbox).

## Layout

- `Demo.m`: the entry point. It loads `Data/*.mat`, normalises the data (camera frame `[x, z, y+720]/1195`, pixel spacing 0.8 mm, principal point 204.8 mm), runs per-loop `Shape_Instantiation`, `Align_Pieces` and `Stent_Shape_Interpolation`, and plots the fluoroscopy image next to the instantiated mesh.
- `Function/Shape_Instantiation.m`: runs RPnP over point-pair choices and keeps the pose with the lowest reprojection error. The inner loop is `for j=size(XXf,2)`, so in practice only j=5 is used (upstream quirk).
- `Function/RPnP_deform.m`: RPnP (Li et al. 2012) adapted for this use.
- `Function/Align_Pieces.m`: starts from the loop with the lowest reprojection error and chains the translations along the segment axes using `Gap`.
- `Function/Stent_Shape_Interpolation.m`, `CylinderMesh.m`, `ArbitraryAxisCircle.m`, `FaceConnection.m`: build the mesh, with 360 vertices per ring.
- `Data/`: the pre-operative segment models (`Stent_Graft_Model_Piece/Cen`), `Gap`, `Height` and `Radius`, the 3D markers (`Marker_Position_3D`), the 2D markers (`Marker_Position_2D`), the fluoroscopy image (`Image.mat`, and `Image` as DICOM), and `Stent Graft.ply`. That PLY is the ground-truth mesh in the same world frame as the output (21,645 vertices).

## Docker (replication)

The root `Dockerfile` (ubuntu:24.04 with apt Octave 8.4, octave-statistics, octave-image, gnuplot and ghostscript) runs the upstream code unmodified under GNU Octave.

```bash
docker build --progress=plain -t osrr/suzyzhou27__stent-graft-3d-instantiation:demo .
docker run --rm --name osrr_stentgraft -v $PWD/out:/out osrr/suzyzhou27__stent-graft-3d-instantiation:demo
```

- `docker/run_demo.sh` is the default command. It runs `docker/demo_eval.m` and filters out Octave warnings.
- `docker/demo_eval.m` `eval`s the part of `Demo.m` before `%% Result Plot` unchanged. It then reports:
  - the reprojection error for each loop
  - timing
  - the marker shape error after a rigid Procrustes fit to `Marker_Position_3D`
  - the mesh distance to `Stent Graft.ply`, raw and after a translation-only ICP
  It writes `/out/instantiated_stent_graft.ply` and `/out/result.png`, and prints `[demo] RESULT: PASS|FAIL`.
- `docker/read_ply_bin.m` is a minimal binary PLY reader for the ground-truth mesh.
- The original `Demo.m` figure (`patch` with 64k faces) is very slow to render with gnuplot (more than 3 minutes), so the demo draws a subsampled point plot instead.
- In Octave, `knnsearch` on large sets (statistics 1.6.3) is very slow. The evaluation uses chunked brute-force nearest neighbours instead.
