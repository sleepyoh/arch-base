set dotenv-filename := "image-template.env"
set dotenv-load

export image_name := env_var("IMAGE_NAME")
export repo_organization := env_var("REPO_ORGANIZATION")
export image_desc := env_var("IMAGE_DESC")
export default_tag := env_var("DEFAULT_TAG")

# vsock address of the test VM (just run-vm, just ssh)
vm_cid := "4242"

[private]
default:
    @just --list

# Check Just Syntax
[group('Just')]
check:
    just --unstable --fmt --check -f Justfile

# Build the image using the specified parameters
build $target_image=image_name $tag=default_tag:
    #!/usr/bin/env bash

    set -euox pipefail

    LABELS=()
    if [[ -z "$(git status -s)" ]]; then
        GIT_SHA=$(git rev-parse --short HEAD)
        LABELS+=("--label" "org.opencontainers.image.documentation=https://raw.githubusercontent.com/{{ repo_organization }}/{{ image_name }}/${GIT_SHA}/README.md")
        LABELS+=("--label" "org.opencontainers.image.source=https://github.com/{{ repo_organization }}/{{ image_name }}/blob/${GIT_SHA}/Containerfile")
        LABELS+=("--label" "org.opencontainers.image.url=https://github.com/{{ repo_organization }}/{{ image_name }}/tree/${GIT_SHA}")
        LABELS+=("--label" "org.opencontainers.image.version={{ default_tag }}.$(date +%Y%m%d)-${GIT_SHA}")
    fi

    LABELS+=("--label" "org.opencontainers.image.created=$(date -u +%Y\-%m\-%d\T%H\:%M\:%S\Z)")
    LABELS+=("--label" "org.opencontainers.image.description={{ image_desc }}")
    LABELS+=("--label" "org.opencontainers.image.title={{ image_name }}")
    LABELS+=("--label" "org.opencontainers.image.vendor={{ repo_organization }}")

    # This actually builds the image!
    PODMAN_BUILD_ARGS=("${LABELS[@]}" --pull=newer --tag "${target_image}:${tag}" --file Containerfile)

    podman build "${PODMAN_BUILD_ARGS[@]}" .

# Generate Default Tag
[group('Utility')]
generate-default-tag $tag=default_tag:
    #!/usr/bin/env bash
    set -eoux pipefail

    echo "${tag}"

# Generate Tags
[group('Utility')]
generate-build-tags $target_image=image_name $tag=default_tag:
    #!/usr/bin/bash
    set -eoux pipefail

    DATE=$(date +%Y%m%d)
    BUILD_TAGS=()
    if [[ -z "$(git status -s)" ]]; then
        GIT_SHA=$(git rev-parse --short HEAD)
        BUILD_TAGS+=("${tag}-${GIT_SHA}")
        BUILD_TAGS+=("${tag}-${DATE}-${GIT_SHA}")
        BUILD_TAGS+=("${DATE}-${GIT_SHA}")
    fi

    BUILD_TAGS+=("${DATE}")
    BUILD_TAGS+=("${tag}")
    BUILD_TAGS+=("${tag}-${DATE}")

    echo "${BUILD_TAGS[@]}"

# Tag Images
[group('Utility')]
tag-images $target_image=image_name $tag=default_tag tags="":
    #!/usr/bin/env bash
    set -eoux pipefail

    # Get Image, and untag
    IMAGE=$(podman inspect ${target_image}:${tag} | jq -r .[].Id)
    podman untag ${IMAGE}

    # Tag Image
    for tag in {{ tags }}; do
        podman tag $IMAGE "${target_image}:${tag}"
    done

    # Show Images
    podman images

# Image Name
[group('Utility')]
[private]
image_name $target_image=image_name:
    #!/usr/bin/env bash
    set -eoux pipefail

    echo "${image_name}"

# Copy the image into root's podman storage, which bootc install runs from.
# Must be OCI format: docker-archive makes bootc's composefs pull fail with
# "Invalid splitstream content type" (composefs/composefs-rs#452).
# Loading an oci-archive doesn't set the name, so tag it by ID afterwards, and check
# that root's copy is the exact image we just built.
[private]
_root-image $target_image $tag:
    #!/usr/bin/env bash
    set -euox pipefail
    # Without a terminal, ask for the sudo password through SSH_ASKPASS (e.g. ksshaskpass)
    if [[ ! -t 0 && -n "${SSH_ASKPASS:-}" ]]; then
        export SUDO_ASKPASS="${SSH_ASKPASS}"
        sudo() { command sudo -A "$@"; }
    fi
    # Ask for the password up front, unless sudo podman needs none (NOPASSWD rule)
    sudo -n podman --version >/dev/null 2>&1 || sudo -v
    ID=$(podman image inspect --format '{{{{.Id}}' "${target_image}:${tag}")
    echo "Installing ${target_image}:${tag}, built $(podman image inspect --format '{{{{.Created}}' "${target_image}:${tag}"), ID ${ID:0:12}"
    podman save --format oci-archive "${target_image}:${tag}" | sudo podman load
    sudo podman tag "${ID}" "${target_image}:${tag}"
    ROOT_ID=$(sudo podman image inspect --format '{{{{.Id}}' "${target_image}:${tag}")
    if [[ "${ROOT_ID}" != "${ID}" ]]; then
        echo "Root's ${target_image}:${tag} is ${ROOT_ID:0:12}, expected ${ID:0:12}" >&2
        exit 1
    fi

# Installs with the composefs backend and systemd-boot, the path bootc supports on Arch.
# The installed system updates from $update_from (e.g. ghcr.io/<owner>/arch-base:latest).
# Left empty, it tracks the local image and "bootc upgrade" has nothing to pull.
# Make a bootable disk image (bootable.img) from the locally built image, for testing in a VM
[group('Virtual Machine')]
disk-image $target_image=("localhost/" + image_name) $tag=default_tag $filesystem="ext4" $update_from="": (_root-image target_image tag)
    #!/usr/bin/env bash
    set -euox pipefail
    if [[ ! -t 0 && -n "${SSH_ASKPASS:-}" ]]; then
        export SUDO_ASKPASS="${SSH_ASKPASS}"
        sudo() { command sudo -A "$@"; }
    fi

    # Start from a clean slate: old disk, its qcow2 copy and the VM's firmware/TPM state
    rm -rf bootable.img bootable.qcow2 bootable.img.efinvramstate bootable.img.tpmstate
    fallocate -l 30G bootable.img

    IMGREF=()
    if [[ -n "${update_from}" ]]; then
        IMGREF=(--target-imgref "${update_from}")
    fi

    sudo podman run \
        --rm --privileged --pid=host \
        --security-opt label=type:unconfined_t \
        -v /var/lib/containers:/var/lib/containers \
        -v /dev:/dev \
        -v "${PWD}:/data" \
        "${target_image}:${tag}" \
        bootc install to-disk \
            --composefs-backend \
            --bootloader systemd \
            --via-loopback /data/bootable.img \
            --filesystem "${filesystem}" \
            "${IMGREF[@]}" \
            --wipe

    # bootable.img was created by us above, so it should still be ours
    [[ -O bootable.img ]] || sudo chown "$(id -u):$(id -g)" bootable.img

# Write it to the real disk from a live USB with dd (full size, no conv=sparse).
# Make a full-size install image: $img is a new sparse file of $size bytes (the disk's exact size)
[group('Install')]
install-image $img $size $target_image=("localhost/" + image_name) $tag=default_tag $update_from="": (_root-image target_image tag)
    #!/usr/bin/env bash
    set -euox pipefail
    if [[ ! -t 0 && -n "${SSH_ASKPASS:-}" ]]; then
        export SUDO_ASKPASS="${SSH_ASKPASS}"
        sudo() { command sudo -A "$@"; }
    fi

    if [[ -e "${img}" ]]; then
        echo "${img} already exists; remove it first" >&2
        exit 1
    fi
    truncate -s "${size}" "${img}"

    IMGREF=()
    if [[ -n "${update_from}" ]]; then
        IMGREF=(--target-imgref "${update_from}")
    fi
    dir=$(dirname "$(realpath "${img}")")
    name=$(basename "${img}")

    sudo podman run \
        --rm --privileged --pid=host \
        --security-opt label=type:unconfined_t \
        -v /var/lib/containers:/var/lib/containers \
        -v /dev:/dev \
        -v "${dir}:/data" \
        "${target_image}:${tag}" \
        bootc install to-disk \
            --composefs-backend \
            --bootloader systemd \
            --via-loopback "/data/${name}" \
            --filesystem ext4 \
            "${IMGREF[@]}" \
            --wipe

    # Apparent size (the disk's) and the space it actually uses
    ls -lsh "${img}"

# Convert bootable.img to bootable.qcow2 for GNOME Boxes
[group('Virtual Machine')]
qcow2:
    qemu-img convert -p -O qcow2 bootable.img bootable.qcow2

# Secure Boot off: systemd-boot in the image is unsigned.
# SSH into it with "just ssh" (over vsock, no network setup needed).
# Boot bootable.img with UEFI in systemd-vmspawn (fallback if Boxes won't boot it)
[group('Virtual Machine')]
run-vm ram="6G":
    #!/usr/bin/env bash
    set -euo pipefail

    # Key only for this test VM, kept in the repo folder (gitignored)
    if [[ ! -f .vm-ssh/id_ed25519 ]]; then
        mkdir -p .vm-ssh
        ssh-keygen -q -t ed25519 -N "" -C "arch-base-vm" -f .vm-ssh/id_ed25519
    fi

    systemd-vmspawn \
      -M "arch-base" \
      --console=gui \
      --secure-boot=no \
      --cpus=4 \
      --ram=$(echo {{ ram }} | /usr/bin/numfmt --from=iec) \
      --network-user-mode \
      --vsock=yes --vsock-cid={{ vm_cid }} \
      --pass-ssh-key=no \
      --set-credential=ssh.ephemeral-authorized_keys-all:"$(cat .vm-ssh/id_ed25519.pub)" \
      -i ./bootable.img

# SSH into the VM started by "just run-vm" as root (optionally run a command: just ssh 'cmd')
[group('Virtual Machine')]
[positional-arguments]
ssh *ARGS:
    ssh -i .vm-ssh/id_ed25519 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR root@vsock/{{ vm_cid }} "$@"
