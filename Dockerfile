FROM ubuntu:24.04

# Build variables. The quil-lang dependencies are cloned at these refs; the
# third-party Lisp libraries come from the pinned Quicklisp dist.
ARG QUICKLISP_VERSION=2024-10-12
ARG QUICKLISP_URL=http://beta.quicklisp.org/dist/quicklisp/${QUICKLISP_VERSION}/distinfo.txt
ARG quilc_ref=master
ARG magicl_ref=master
ARG clos_encounters_ref=main

# Dependencies
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
    build-essential \
    ca-certificates \
    curl \
    gfortran \
    git \
    libblas-dev \
    libffi-dev \
    liblapack-dev \
    libssl-dev \
    libz-dev \
    libzmq3-dev \
    pkg-config \
    sbcl \
    && rm -rf /var/lib/apt/lists/*

# Quicklisp setup
RUN curl -fsSL -o /tmp/quicklisp.lisp 'https://beta.quicklisp.org/quicklisp.lisp' \
    && sbcl --noinform --non-interactive --load /tmp/quicklisp.lisp \
            --eval "(quicklisp-quickstart:install :dist-url \"${QUICKLISP_URL}\")" \
    && sbcl --noinform --non-interactive --load ~/quicklisp/setup.lisp \
            --eval '(ql-util:without-prompting (ql:add-to-init-file))' \
    && echo '#+quicklisp(push (truename "/src") ql:*local-project-directories*)' >> ~/.sbclrc \
    && rm -f /tmp/quicklisp.lisp

# The quil-lang dependencies: qvm-app depends on cl-quil (quilc), which depends
# on magicl and clos-encounters. The Makefile finds them through
# RIGETTI_LISP_LIBRARY_HOME, which the CI sets to /src.
WORKDIR /src
RUN git clone --depth 1 --branch ${quilc_ref} https://github.com/quil-lang/quilc.git \
    && git clone --depth 1 --branch ${magicl_ref} https://github.com/quil-lang/magicl.git \
    && git clone --depth 1 --branch ${clos_encounters_ref} https://github.com/quil-lang/clos-encounters.git

ARG build_target=qvm

# build the qvm app
COPY . /src/qvm
WORKDIR /src/qvm
RUN git clean -fdx && make RIGETTI_LISP_LIBRARY_HOME=/src ${build_target} install

EXPOSE 5000

ENTRYPOINT ["./qvm"]
