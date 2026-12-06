# Replication image for "Real-Time 3-D Shape Instantiation From Single Fluoroscopy
# Projection for Fenestrated Stent Graft Deployment" (Zhou et al., RAL 2018).
#
# The upstream code is MATLAB; this image runs it unmodified under GNU Octave
# (Ubuntu 24.04 apt: Octave 8.4 + octave-statistics for knnsearch, octave-image
# for imshow). No GPU, no licences needed.
#
# Build:
#   docker build --progress=plain -t osrr/suzyzhou27__stent-graft-3d-instantiation:demo .
# Run the headless demo (prints "[demo] RESULT: PASS|FAIL"):
#   docker run --rm --name osrr_stentgraft osrr/suzyzhou27__stent-graft-3d-instantiation:demo
# Save the figure / instantiated mesh to the host:
#   docker run --rm --name osrr_stentgraft -v $PWD/out:/out \
#       osrr/suzyzhou27__stent-graft-3d-instantiation:demo
# Interactive Octave:
#   docker run --rm -it --name osrr_stentgraft osrr/suzyzhou27__stent-graft-3d-instantiation:demo octave-cli
FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
        octave octave-statistics octave-image gnuplot-nox fonts-freefont-otf ghostscript \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /opt/stent
COPY Demo.m readme.txt ./
COPY Function ./Function
COPY Data ./Data
COPY docker ./docker

RUN mkdir -p /out
CMD ["bash", "/opt/stent/docker/run_demo.sh"]
