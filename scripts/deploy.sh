#!/usr/bin/env bash
# Build, push to the local registry, apply manifests, wait for the rollout, check health.
# Run on the server from the repo. FORCE=1 allows uncommitted changes.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
REGISTRY="${REGISTRY:-localhost:30500}"
APP=animated-vg
HOST=vg.dayshmookh.work

tag="$(git rev-parse --short HEAD)"
if [[ -n "$(git status --porcelain)" ]]; then
  [[ "${FORCE:-0}" == "1" ]] || { git status --short >&2; echo "Uncommitted changes. Commit, or run FORCE=1 $0" >&2; exit 1; }
  tag="$tag-dirty-$(date +%Y%m%d%H%M%S)"
fi
image="$REGISTRY/$APP:$tag"

echo "Building and pushing $image..."
# Host network for the build: the server's resolv.conf lists only an IPv6 nameserver,
# which build containers on the docker bridge cannot reach. BUILD_NETWORK=default turns this off.
docker buildx build --load --network="${BUILD_NETWORK:-host}" -t "$image" --label "org.opencontainers.image.revision=$tag" .
docker push "$image"

echo "Applying manifests..."
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/service.yaml -f k8s/ingress.yaml
sed "s|IMAGE_PLACEHOLDER|$image|" k8s/deployment.yaml | kubectl apply -f -
kubectl -n "$APP" rollout status "deploy/$APP" --timeout=120s

sleep 2
echo "Public: $(curl -fsS --max-time 10 "https://$HOST/healthz" || echo FAILED)"
echo "Deployed $image."
