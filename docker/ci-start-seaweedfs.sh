#!/usr/bin/env bash
# Starts SeaweedFS as the S3 test partner of the integration tests in CI, on the port CANVAZ_TEST_S3_ENDPOINT names.
set -euo pipefail

docker run --detach --name canvaz-seaweedfs \
  --publish 127.0.0.1:59000:9000 \
  --volume "$(pwd)/docker/seaweedfs-init/s3-config.json:/etc/seaweedfs/s3.json:ro" \
  chrislusf/seaweedfs:3.97 server -dir=/data -s3 -s3.port=9000 \
    -s3.config=/etc/seaweedfs/s3.json -filer=true -ip.bind=0.0.0.0

for _ in $(seq 1 30); do
  if curl --silent --output /dev/null http://127.0.0.1:59000/; then
    exit 0
  fi
  sleep 2
done
echo "SeaweedFS did not become ready"
docker logs canvaz-seaweedfs
exit 1
