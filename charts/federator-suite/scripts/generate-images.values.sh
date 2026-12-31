#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VALUES_DIR="$SCRIPT_DIR/../values"
IMAGES_FILE="$VALUES_DIR/images.yaml"

rendered=$(mktemp "$VALUES_DIR/.images.yaml.XXXXXX")
trap 'rm -f -- "$rendered"' EXIT
cp -- "$IMAGES_FILE" "$rendered"

find_latest_image() {
    local repository registry_id region repository_name images image

    repository=$(yq -er ".$1" "$rendered")
    IFS=. read -r registry_id _ _ region _ <<< "${repository%%/*}"
    repository_name="${repository#*/}"

    images=$(aws ecr describe-images --profile "${AWS_PROFILE:-dev}" --region "$region" \
        --registry-id "$registry_id" --repository-name "$repository_name" --filter tagStatus=TAGGED \
        --query 'imageDetails[].{tags:imageTags,pushedAt:imagePushedAt,digest:imageDigest}' --output json --no-cli-pager)

    if ! image=$(jq -ce 'map(.tag = ([.tags[] | select(test("^[0-9]+[.][0-9]+[.][0-9]+-20"))] | first) | select(.tag != null)) | max_by(.pushedAt)' <<< "$images"); then
        printf 'No build tag found for %s\n' "$repository" >&2
        return 1
    fi
    image_tag=$(jq -r '.tag' <<< "$image")
    image_digest=$(jq -r '.digest // empty' <<< "$image")
    if [[ ! "$image_digest" =~ ^sha256:[0-9a-f]{64}$ ]]; then
        printf 'ECR did not report a valid digest for %s:%s\n' "$repository" "$image_tag" >&2
        return 1
    fi
}


update_pinned_image_digest() {
    local repository tag

    repository=$(yq -er ".$1.repository" "$rendered") || return 1
    tag=$(yq -er ".$1.tag" "$rendered") || return 1
    crane digest "$repository:${tag%%@*}"
}


generate_certificateManager_image() {
    find_latest_image certificateManager.image.repository
    TAG="$image_tag" DIGEST="$image_digest" yq -i '.certificateManager.image.tag = strenv(TAG) | .certificateManager.image.digest = strenv(DIGEST)' "$rendered"
}

generate_federatorClient_image() {
    find_latest_image federatorClient.image.repository
    TAG="$image_tag" DIGEST="$image_digest" yq -i '.federatorClient.image.tag = strenv(TAG) | .federatorClient.image.digest = strenv(DIGEST)' "$rendered"
}

generate_federatorServer_image() {
    find_latest_image federatorServer.image.repository
    TAG="$image_tag" DIGEST="$image_digest" yq -i '.federatorServer.image.tag = strenv(TAG) | .federatorServer.image.digest = strenv(DIGEST)' "$rendered"
}

generate_secureOpaAgent_image() {
    find_latest_image secureOpaAgent.image.repository
    TAG="$image_tag" DIGEST="$image_digest" yq -i '.secureOpaAgent.image.tag = strenv(TAG) | .secureOpaAgent.image.digest = strenv(DIGEST)' "$rendered"
}

generate_kafka_image() {
    local digest

    digest=$(update_pinned_image_digest kafka.ui.image)
    DIGEST="$digest" yq -i '.kafka.ui.image.digest = strenv(DIGEST)' "$rendered"
}

generate_valkey_image() {
    local tag digest

    tag=$(yq -er '.valkey.valkey.image.tag' "$rendered")
    digest=$(update_pinned_image_digest valkey.valkey.image)
    TAG="${tag%%@*}@$digest" yq -i '.valkey.valkey.image.tag = strenv(TAG)' "$rendered"
}

generate_valkey_ui_image() {
    local digest

    digest=$(update_pinned_image_digest valkey.ui.image)
    DIGEST="$digest" yq -i '.valkey.ui.image.digest = strenv(DIGEST)' "$rendered"
}

generate_vault_image() {
    local tag digest

    tag=$(yq -er '.vault.vault.server.image.tag' "$rendered")
    digest=$(update_pinned_image_digest vault.vault.server.image)
    TAG="${tag%%@*}@$digest" yq -i '.vault.vault.server.image.tag = strenv(TAG)' "$rendered"
}

generate_vault_setup_image() {
    local image registry_id region repository tag digest

    image=$(yq -er '.vault.vault.server.extraContainers[] | select(.name == "vault-setup") | .image' "$rendered")
    image="${image%%@*}"
    IFS=. read -r registry_id _ _ region _ <<< "${image%%/*}"
    repository="${image#*/}"
    tag="${repository##*:}"
    repository="${repository%:*}"

    digest=$(aws ecr describe-images --profile "${AWS_PROFILE:-dev}" --region "$region" \
        --registry-id "$registry_id" --repository-name "$repository" --image-ids "imageTag=$tag" \
        --query 'imageDetails[0].imageDigest' --output text --no-cli-pager)
    IMAGE="$image@$digest" yq -i '(.vault.vault.server.extraContainers[] | select(.name == "vault-setup") | .image) = strenv(IMAGE)' "$rendered"
}

generate_certificateManager_image
generate_federatorClient_image
generate_federatorServer_image
generate_secureOpaAgent_image

generate_kafka_image
generate_valkey_image
generate_valkey_ui_image
generate_vault_image
generate_vault_setup_image


chmod 644 "$rendered"
mv -f -- "$rendered" "$IMAGES_FILE"
printf 'Updated %s\n' "$IMAGES_FILE"
