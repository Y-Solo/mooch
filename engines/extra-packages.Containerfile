# MOOCH's second build step: for an engine whose image is missing something the
# engine's OWN setup needs when it starts.
#
# PolyStrata is the case. Upstream's tools/docker/Dockerfile.src builds the
# Qwen3.8 engine and ships no python3: the Terminal carries a private Python
# with no working pip (its ensurepip is broken, so `python3 -m venv` fails), and
# the fork's own models are installed by setup.py - the only thing that reads
# their table of sizes - which wants to pip-install its pinned packages. Upstream
# answers "run ./setup.sh on the host"; this step is what lets it run in the
# container instead, with no root and nothing installed outside.
#
# The packages come from the descriptor's BUILD_PACKAGES (space separated), so an
# engine with the same need is one line, not another Dockerfile.
ARG ENGINE_IMAGE
FROM ${ENGINE_IMAGE}
USER root
ARG BUILD_PACKAGES
RUN apt-get update \
 && apt-get install -y --no-install-recommends ${BUILD_PACKAGES} \
 && rm -rf /var/lib/apt/lists/*
