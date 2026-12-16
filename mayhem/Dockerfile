# syntax=docker/dockerfile:1.7
# Commit image for rmagick (Ruby binding for ImageMagick). The fuzz targets embed libruby, load the
# ASan+UBSan-instrumented RMagick2.so extension and call its public Ruby API.
FROM ghcr.io/savantenvs/base:20261023

ARG COMMIT
ARG REPO_URL
ARG SOURCE_DATE_EPOCH
ARG SANITIZER_FLAGS
ARG COVERAGE_FLAGS=
ARG MAYHEM_JOBS=

# ImageMagick (MagickCore, uninstrumented: it is a dependency, not the target), pkg-config, OpenMP
# runtime for clang (IM's pkg-config adds -fopenmp), and Ruby's own build deps (zlib + libyaml are
# needed by rubygems to install the two build-time gems below). fonts-urw-base35 backs IM's default
# font (Helvetica -> Nimbus Sans), which upstream's text-drawing specs need.
USER root
RUN [ -n "$SOURCE_DATE_EPOCH" ] && repro-sources-list.sh || true ; \
    apt-get update && apt-get install -yq --no-install-recommends \
        libmagickcore-dev pkg-config libomp-19-dev zlib1g-dev libyaml-dev libffi-dev \
        fonts-urw-base35 \
 && rm -rf /var/lib/apt/lists/*

# Ruby toolchain under /opt/toolchains/ruby, built from a pinned tarball with clang and plain
# setjmp: with Ruby's default __builtin_setjmp, a Ruby exception raised from instrumented C++ leaves
# stale ASan stack poisoning behind and every error path reports a false stack-buffer-overflow.
ARG RUBY_VER=3.4.7
ARG RUBY_SHA256=23815a6d095696f7919090fdc3e2f9459b2c83d57224b2e446ce1f5f7333ef36
ARG PKGCONFIG_GEM_SHA256=3083c5400c5a1c50cdce3288ae8830a7b2a076e89ded3c0ff9533eae0e82cb7a
ARG OBSERVER_GEM_SHA256=d8a3107131ba661138d748e7be3dbafc0d82e732fffba9fccb3d7829880950ac
RUN set -eux; d=/opt/toolchains/ruby; mkdir -p "$d/src" /tmp/rb-build; \
    curl -fsSL -o /tmp/ruby.tgz https://cache.ruby-lang.org/pub/ruby/3.4/ruby-${RUBY_VER}.tar.gz; \
    echo "${RUBY_SHA256}  /tmp/ruby.tgz" | sha256sum -c -; \
    tar -xzf /tmp/ruby.tgz --strip-components=1 -C "$d/src"; cd /tmp/rb-build; \
    env -u CFLAGS -u CXXFLAGS -u LDFLAGS "$d/src/configure" --prefix="$d" --enable-shared \
        --disable-install-doc --with-setjmp-type=setjmp CC=clang CXX=clang++ \
        debugflags="-g -gdwarf-3" optflags="-O2"; \
    make -j"$(nproc)"; make install; \
    curl -fsSL -o /tmp/pkg-config-1.6.4.gem https://rubygems.org/downloads/pkg-config-1.6.4.gem; \
    curl -fsSL -o /tmp/observer-0.1.2.gem https://rubygems.org/downloads/observer-0.1.2.gem; \
    echo "${PKGCONFIG_GEM_SHA256}  /tmp/pkg-config-1.6.4.gem" | sha256sum -c -; \
    echo "${OBSERVER_GEM_SHA256}  /tmp/observer-0.1.2.gem" | sha256sum -c -; \
    "$d/bin/gem" install --local --no-document /tmp/pkg-config-1.6.4.gem /tmp/observer-0.1.2.gem; \
    cd / && rm -rf /tmp/rb-build /tmp/ruby.tgz /tmp/*.gem; chmod -R a+rX "$d"
ENV PATH=/opt/toolchains/ruby/bin:$PATH

# Upstream's RSpec suite (mayhem/test.sh) needs rspec 3.13 and pry (spec_helper requires it), all
# pure Ruby; sha256-pinned and installed from local files, like the build-time gems above.
RUN set -eux; mkdir /tmp/gems; cd /tmp/gems; : > SHA256SUMS; \
    echo 'c64ff16d9788119805cbc6a3f4b6d87cc22417c2d25976a3330de136896b5469  rspec-core-3.13.7.gem' >> SHA256SUMS; \
    echo 'bf538ca6d367ff5b0d85a87fdb5c0c6038f2cd1308a0eeba07476caa02d22f35  rspec-expectations-3.13.6.gem' >> SHA256SUMS; \
    echo 'ea5c7ff3054a6098ca6039aacef80aec69d5a8a3ef80be8fc88337359b672a30  rspec-mocks-3.13.9.gem' >> SHA256SUMS; \
    echo 'e4160030309b7e3e9d9863dfe720a35dfcc577162f5402cd68fc8c5258a0ffd6  rspec-support-3.13.8.gem' >> SHA256SUMS; \
    echo '9ae0d2cba7d4df3075fe8cd8602a8604993efc0dfa934cff568969efb1909962  diff-lcs-1.6.2.gem' >> SHA256SUMS; \
    echo '12d54b8640d3fa29c9211dd4ffb08f3fd8bf7a4fd9b5a73ce5b59c8709385b6b  pry-0.15.2.gem' >> SHA256SUMS; \
    echo 'dc530018a4684512f8f38143cd2a096c9f02a1fc2459edcfe534787a7fc77d4b  coderay-1.1.3.gem' >> SHA256SUMS; \
    echo '181301c9c45b731b4769bc81e8860e72f9161ad7d66dd99103c9ab84f560f5c5  method_source-1.1.0.gem' >> SHA256SUMS; \
    for g in rspec-core-3.13.7 rspec-expectations-3.13.6 rspec-mocks-3.13.9 rspec-support-3.13.8 diff-lcs-1.6.2 pry-0.15.2 coderay-1.1.3 method_source-1.1.0; do curl -fsSL -o "$g.gem" "https://rubygems.org/downloads/$g.gem"; done; \
    sha256sum -c SHA256SUMS; \
    gem install --local --no-document --ignore-dependencies ./*.gem; \
    cd / && rm -rf /tmp/gems; chmod -R a+rX /opt/toolchains/ruby

USER mayhem
WORKDIR /mayhem
COPY --chown=2000:2000 . /mayhem

RUN if [ -x /opt/mayhem/ccache/prefill ]; then /opt/mayhem/ccache/prefill bash mayhem/build.sh; \
    else bash mayhem/build.sh; fi

RUN if [ -f mayhem/test.sh ]; then bash mayhem/test.sh; else echo "no mayhem/test.sh"; fi

LABEL org.opencontainers.image.source="${REPO_URL}" \
      org.opencontainers.image.revision="${COMMIT}" \
      rlenv.tier="commit" \
      rlenv.source_date_epoch="${SOURCE_DATE_EPOCH}" \
      rlenv.user="mayhem"

USER mayhem
WORKDIR /mayhem
