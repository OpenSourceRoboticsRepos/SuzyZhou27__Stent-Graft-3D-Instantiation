---
venue: RAL
year: 2018
repo: SuzyZhou27__Stent-Graft-3D-Instantiation
url: https://github.com/SuzyZhou27/Stent-Graft-3D-Instantiation
commit: 44a5019
paper: Real-Time 3-D Shape Instantiation From Single Fluoroscopy Projection for Fenestrated Stent Graft Deployment
languages: MATLAB (run with GNU Octave 8.4)
ros: none
upstream_docker: none
replication_files: CLAUDE.md, Dockerfile, docker/run_demo.sh, docker/demo_eval.m, docker/read_ply_bin.m
base_image: ubuntu:24.04
gpu_required: "no"
data: "bundled (Data/: 25 2D/3D markers, segment models, fluoroscopy image, ground-truth mesh Stent Graft.ply)"
demo: Runs upstream Demo.m pipeline (per-loop RPnP + segment alignment + shape interpolation) in Octave, evaluates the instantiated mesh against the bundled ground truth, writes PLY + PNG
run_command: docker build --progress=plain -t osrr/suzyzhou27__stent-graft-3d-instantiation:demo . && docker run --rm --name osrr_stentgraft -v $PWD/out:/out osrr/suzyzhou27__stent-graft-3d-instantiation:demo
result: partial
result_detail: 32400-vertex mesh instantiated in 0.2 s; marker shape error 0.82 mm mean (1.61 max); mesh-to-GT 1.20 mm mean after translation-only alignment (20.5 mm unaligned, 27 mm depth offset); paper reports 1-3 mm
fixes: MATLAB->Octave with octave-statistics (knnsearch) and octave-image (imshow); fonts-freefont-otf needed for headless figures; ghostscript for PNG output; slow 64k-face patch rendering replaced by subsampled plot in the demo wrapper; own binary PLY reader and chunked NN instead of slow Octave knnsearch for evaluation
image_size: 1.01 GB
build_minutes: 1
work_minutes: 25
date: "2026-12-06"
---

## Summary

The upstream MATLAB pipeline runs unmodified under GNU Octave 8.4 (Ubuntu 24.04 apt packages) in a CPU-only container.

**Pipeline.** The demo works from the 2D marker positions in one fluoroscopy frame. It:
1. solves a PnP for each of the 5 stent loops;
2. chains the segments together using the known gaps;
3. interpolates the graft fabric, giving a 32,400-vertex / 64,080-face mesh in about 0.2 s.

**Evaluation.** The repository bundles a ground-truth mesh (`Data/Stent Graft.ply`) in the same world frame. The headless demo compares against it:
- **Mesh distance:** mean symmetric distance 1.20 mm after a translation-only alignment, inside the paper's 1–3 mm. Without any alignment it is 20.5 mm, because there is a global offset of about 27 mm along the X-ray depth axis.
- **Marker shape error:** 0.82 mm mean, measured as the rigid Procrustes residual to `Marker_Position_3D`.

## Repository

- `Demo.m` is the only entry point. `Function/` holds the modified RPnP, the per-loop pose selection, the segment alignment and the mesh interpolation helpers. `Data/` holds the .mat inputs, a DICOM fluoroscopy frame and the ground-truth PLY.
- There is no README beyond the citation, no tests and no Docker files.
- MATLAB toolbox dependencies:
  - `knnsearch` (Statistics Toolbox), provided by the Octave `statistics` package.
  - `imshow` (Image Processing Toolbox), provided by the Octave `image` package.
- No neural networks are involved, and no GPU is needed.

## Steps

1. **Initial image and font fix.** I wrote a `Dockerfile` on `ubuntu:24.04` with `octave`, `octave-statistics`, `octave-image` and `gnuplot-nox`, and ran `Demo.m` headless. The computation succeeded, but the figure failed with `ft_manager: unable to load font: /usr/share/fonts/opentype/freefont/FreeSans.otf ... __go_axes__: invalid bounding box`. Adding `fonts-freefont-otf` fixed it.
2. **Slow figure rendering.** With fonts installed, the original figure (`patch` of 64k faces through gnuplot) was still rendering after more than 3 minutes at 100% CPU, so I stopped it. The demo wrapper `docker/demo_eval.m` instead `eval`s the upstream `Demo.m` text up to `%% Result Plot` (only `close all; clear; clc;` is stripped) and draws a subsampled point plot.
3. **Understanding the frames.**
   - `Marker_Position_3D` is in the CT/model frame. Its projection does not match `Marker_Position_2D`, so the outputs must be compared after alignment: the rigid Procrustes residual is 0.82 mm.
   - `Stent Graft.ply` is in the same world frame as the instantiated mesh, so it serves as the ground truth.
4. **Evaluation tooling.** Octave's `statistics` 1.6.3 `knnsearch` hung on 21,645 x 25 points. Reading the PLY face by face with `fread` was also slow. I wrote `docker/read_ply_bin.m`, which does one block read plus `typecast`, and used chunked brute-force nearest neighbours.
5. **Mesh comparison.** Unaligned mesh-to-GT distance is 20.5 mm. A translation-only ICP finds T = [3.9, -27.0, 1.6] mm, which is mostly along y, the X-ray depth axis (the camera z is y+720). After it, the distance is 1.20 mm mean and 2.78 mm at the 95th percentile.
6. **PNG output.** `print -dpng` required ghostscript, so I added it to the image. The final build took 57 s.
7. **Cleanup.** I removed the intermediate images by ID.

## Result

Host load during the run (uptime): 8.55, 7.94, 8.08. The whole container run took 1.5 min, mostly the nearest-neighbour evaluation.

```
[demo] markers: 5 loops x 5 markers, 2D from fluoroscopy frame (Image.mat 512x512)
[demo] per-loop RPnP reprojection error (normalised units): 1.65e-03 3.30e-03 3.43e-03 2.93e-03 2.33e-03
[demo] full pipeline (RPnP + alignment + interpolation) time: 0.197 s; RPnP for 5 loops: 51.9 ms
[demo] instantiated mesh: 32400 vertices, 64080 faces
[demo] marker shape error (rigid-aligned to Marker_Position_3D): mean 0.82 mm, max 1.61 mm
[demo] mesh vs GT (Stent Graft.ply, 21645 verts), no alignment: mean symmetric distance 20.52 mm
[demo] mesh vs GT after translation-only alignment T=[3.9 -27.0 1.6] mm: mean 1.20 mm (inst->GT 1.10, GT->inst 1.29), 95th pct 2.78 mm
[demo] paper (RAL 2018) reports average distance error 1-3 mm, angle error ~4 deg
[demo] wrote /out/instantiated_stent_graft.ply and result.png
[demo] RESULT: PASS
```

The output `result.png` shows the fluoroscopy image with the markers, and an overlay of the instantiated mesh (blue) on the ground truth (red). They match in shape and bend.

## How to reproduce

```bash
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/SuzyZhou27__Stent-Graft-3D-Instantiation.git
cd SuzyZhou27__Stent-Graft-3D-Instantiation
docker build --progress=plain -t osrr/suzyzhou27__stent-graft-3d-instantiation:demo .
docker run --rm --name osrr_stentgraft -v $PWD/out:/out osrr/suzyzhou27__stent-graft-3d-instantiation:demo
# interactive: docker run --rm -it --name osrr_stentgraft osrr/suzyzhou27__stent-graft-3d-instantiation:demo octave-cli
```

## Limitations / notes

- This is Octave, not MATLAB. The numerical pipeline ran without any code changes. Only the final plot is replaced, because the 64k-face `patch` is too slow to render with gnuplot.
- The repository ships a single example (one phantom, one frame). The paper's multi-phantom evaluation and its ~4° angle error cannot be reproduced from the bundled data.
- PASS uses a translation-only alignment to the ground truth. The paper's exact registration protocol was not checked. Without alignment there is a global offset of about 27 mm, mostly in depth, which single-view instantiation cannot observe well.
- The marker error compares the output against the same 3D marker model the method takes as input. It therefore measures internal consistency (RPnP plus gap chaining), not independent accuracy.
- Upstream quirk: `Shape_Instantiation` loops `for j=size(XXf,2)`, which tries only j=5. `Align_Pieces` and `Stent_Shape_Interpolation` normalise `Nor_max` and `Nor_new_2` from the wrong vector. All three were left as is.
- Runs on CPU only. The GPU was not used and is not needed.
- Reviewer note (result changed from success to partial): the pipeline runs unmodified and the instantiated shape matches the ground truth well (1.20 mm), but only after a translation-only alignment chosen for this replication. That alignment removes a 27 mm offset along the X-ray depth axis, and without it the error is 20.5 mm. Whether the paper's 1–3 mm figure includes such an alignment was not established, and only the single bundled phantom/frame could be run, so the paper's accuracy claim was not fully checked.
