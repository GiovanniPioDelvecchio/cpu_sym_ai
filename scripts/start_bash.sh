#!/bin/bash

set -a
source .env
set +a

IMAGE_NAME=cpu_only
MODELS_DIR=./models/
CONTAINER_NAME=cpu_llm_container

# --------------------------------------------------
# Remove existing container if it exists
# --------------------------------------------------
if docker ps -a --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
    echo "Container ${CONTAINER_NAME} already exists. Removing it..."
    docker stop ${CONTAINER_NAME} 2>/dev/null || true
    docker rm ${CONTAINER_NAME} 2>/dev/null || true
fi

# --------------------------------------------------
# Run container
# --------------------------------------------------
docker run --rm \
  --name $CONTAINER_NAME \
  --memory=14g \
  -v ${MODELS_DIR}:/models \
  -v ./scripts:/workdir/scripts \
  -v ./src:/workdir/src \
  -v ./benchmarks:/workdir/benchmarks \
  -v ./models:/workdir/models \
  --env-file .env \
  -it $IMAGE_NAME:latest \
  /bin/bash


# benchmark commands:
# top -bn1 > /workdir/benchmarks/top_snapshot.txt