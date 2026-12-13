# llm-toolkit — build/publish the dev images.
#
#   make build                  build base + every language/agent layer
#   make build-base             build the base image
#   make build-node             build base + node
#   make build-python           build base + python
#   make build-go               build base + go
#   make build-rust             build base + rust
#   make build-opencode         build base + opencode
#   make publish                build and push all images to $(LLM_REGISTRY)
#
# Set LLM_REGISTRY=ghcr.io/<you>/ to build and publish registry-tagged images;
# leave empty for local tags.

TOOLKIT_DIR := $(patsubst %/,%,$(dir $(abspath $(lastword $(MAKEFILE_LIST)))))

# Images. LLM_REGISTRY is the prefix before "llm-toolkit" (trailing slash), e.g.
# "ghcr.io/you/". Empty means local tags.
LLM_REGISTRY   ?=
LAYERS         := base node python go rust opencode
BASE_IMAGE     := $(LLM_REGISTRY)llm-toolkit:base
NODE_IMAGE     := $(LLM_REGISTRY)llm-toolkit:node
PYTHON_IMAGE   := $(LLM_REGISTRY)llm-toolkit:python
GO_IMAGE       := $(LLM_REGISTRY)llm-toolkit:go
RUST_IMAGE     := $(LLM_REGISTRY)llm-toolkit:rust
OPENCODE_IMAGE := $(LLM_REGISTRY)llm-toolkit:opencode
VERSION        := $(shell tr -d '[:space:]' < $(TOOLKIT_DIR)/images/VERSION 2>/dev/null)

.PHONY: help build build-base build-node build-python build-go build-rust build-opencode publish check-registry

help:
	@sed -n '3,11p' $(MAKEFILE_LIST) | sed 's/^# \{0,1\}//'

build: build-base build-node build-python build-go build-rust build-opencode

build-base:
	docker build -f $(TOOLKIT_DIR)/images/base/Dockerfile -t $(BASE_IMAGE) $(TOOLKIT_DIR)

build-node: build-base
	docker build -f $(TOOLKIT_DIR)/images/node/Dockerfile \
		--build-arg "BASE_REF=$(BASE_IMAGE)" -t $(NODE_IMAGE) $(TOOLKIT_DIR)

build-python: build-base
	docker build -f $(TOOLKIT_DIR)/images/python/Dockerfile \
		--build-arg "BASE_REF=$(BASE_IMAGE)" -t $(PYTHON_IMAGE) $(TOOLKIT_DIR)

build-go: build-base
	docker build -f $(TOOLKIT_DIR)/images/go/Dockerfile \
		--build-arg "BASE_REF=$(BASE_IMAGE)" -t $(GO_IMAGE) $(TOOLKIT_DIR)

build-rust: build-base
	docker build -f $(TOOLKIT_DIR)/images/rust/Dockerfile \
		--build-arg "BASE_REF=$(BASE_IMAGE)" -t $(RUST_IMAGE) $(TOOLKIT_DIR)

build-opencode: build-base
	docker build -f $(TOOLKIT_DIR)/images/opencode/Dockerfile \
		--build-arg "BASE_REF=$(BASE_IMAGE)" -t $(OPENCODE_IMAGE) $(TOOLKIT_DIR)

check-registry:
	@[ -n "$(LLM_REGISTRY)" ] || { echo "set LLM_REGISTRY, e.g. ghcr.io/<you>/" >&2; exit 1; }

publish: check-registry build
	docker push $(BASE_IMAGE)
	docker push $(NODE_IMAGE)
	docker push $(PYTHON_IMAGE)
	docker push $(GO_IMAGE)
	docker push $(RUST_IMAGE)
	docker push $(OPENCODE_IMAGE)
	@for h in $(LAYERS); do \
		docker tag "$(LLM_REGISTRY)llm-toolkit:$$h" "$(LLM_REGISTRY)llm-toolkit:$$h-$(VERSION)" && \
		docker push "$(LLM_REGISTRY)llm-toolkit:$$h-$(VERSION)"; \
	done
