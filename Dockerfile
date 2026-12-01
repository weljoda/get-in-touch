# Builder and runner use the same Debian release, so the release finds the
# same glibc and OpenSSL it was built against. Debian instead of Alpine avoids
# DNS resolution issues in production.
#
#   - https://hub.docker.com/r/hexpm/elixir/tags - build image
#   - https://hub.docker.com/_/debian/tags       - release image
#
# Keep ELIXIR_VERSION / OTP_VERSION in step with mise.toml and the CI workflow.
# The release image is a literal FROM line further down, so Dependabot can
# update it (it doesn't resolve ARGs): it is what runs in production and
# carries the OS security fixes. Both stay on the same Debian release (trixie).
ARG ELIXIR_VERSION=1.20.4
ARG OTP_VERSION=29.1
ARG DEBIAN_VERSION=trixie-20260918-slim

ARG BUILDER_IMAGE="docker.io/hexpm/elixir:${ELIXIR_VERSION}-erlang-${OTP_VERSION}-debian-${DEBIAN_VERSION}"

FROM ${BUILDER_IMAGE} AS builder

# git: for git-sourced deps (heroicons). build-essential: for NIFs.
RUN apt-get update \
  && apt-get install -y --no-install-recommends build-essential git \
  && rm -rf /var/lib/apt/lists/*

WORKDIR /app

RUN mix local.hex --force \
  && mix local.rebar --force

ENV MIX_ENV="prod"

COPY mix.exs mix.lock ./
RUN mix deps.get --only $MIX_ENV
RUN mkdir config

# Compile-time config first, so a change to it recompiles the deps.
COPY config/config.exs config/${MIX_ENV}.exs config/
RUN mix deps.compile

RUN mix assets.setup

COPY priv priv
COPY lib lib

RUN mix compile

# Only `en` ships with Localize. Without this step German dates would silently
# fall back to English. Writes to priv/localize/locales, part of the release.
RUN mix localize.download_locales

COPY assets assets
RUN mix assets.deploy

# Changes to config/runtime.exs don't require recompiling the code
COPY config/runtime.exs config/

COPY rel rel
RUN mix release

# The final image holds only the release and its runtime needs.
FROM docker.io/debian:trixie-20261123-slim AS final

# curl: the container healthcheck (GET /health). libsctp1: OTP 29's socket
# module looks for it at boot and logs a warning without it.
RUN apt-get update \
  && apt-get install -y --no-install-recommends libstdc++6 openssl libncurses6 libsctp1 locales ca-certificates curl \
  && rm -rf /var/lib/apt/lists/*

RUN sed -i '/en_US.UTF-8/s/^# //g' /etc/locale.gen \
  && locale-gen

ENV LANG=en_US.UTF-8
ENV LANGUAGE=en_US:en
ENV LC_ALL=en_US.UTF-8

WORKDIR "/app"
RUN chown nobody /app

ENV MIX_ENV="prod"

COPY --from=builder --chown=nobody:root /app/_build/${MIX_ENV}/rel/get_in_touch ./

USER nobody

HEALTHCHECK --interval=15s --timeout=5s --start-period=30s --retries=3 \
  CMD curl --fail --silent --show-error --output /dev/null --max-time 4 http://localhost:${PORT:-4000}/health || exit 1

# No init process in the image: enable "init" for the container in Coolify
# (or `docker run --init`) to forward signals and reap zombies.
CMD ["/app/bin/server"]
