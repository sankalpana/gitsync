#!/usr/bin/env bash
set -euo pipefail

STASH_CREATED=0
REMOTE="${REMOTE:-origin}"
CONFIG_FILE="${GITSYNC_CONFIG:-.gitsync.conf}"
YES=0

trap maybe_pop EXIT

usage() {
    cat <<'USAGE'
Usage:
  gitsync.sh [--config <file>] [--yes] pull <branch>
  gitsync.sh [--config <file>] [--yes] push <branch>

Config:
  Create .gitsync.conf in the repository root.

  2-level hierarchy:
    HIERARCHY_LEVELS=2
    BASE_BRANCH=master

  3-level hierarchy:
    HIERARCHY_LEVELS=3
    MAIN_FEATURE=Feature-branch
    FEATURE=Developer-feature-branch

Optional:
  REMOTE=origin

Behavior:
  2-level pull: stash, fetch, merge origin/master into master, merge master into <branch>, pop stash.
  3-level pull: stash, fetch, merge origin/MAIN_FEATURE into MAIN_FEATURE, then MAIN_FEATURE into FEATURE, then FEATURE into <branch>, pop stash.
  3-level push: merge <branch> into FEATURE and push FEATURE.
USAGE
}

confirm() {
    if [[ "${YES}" -eq 1 ]]; then
        return
    fi

    echo ""
    echo "========================================"
    echo "$1"
    echo "========================================"
    read -r -p "Continue? [y/N] " response
    case "${response}" in
        [yY][eE][sS]|[yY]) ;;
        *)
            echo "Aborted."
            exit 1
            ;;
    esac
}

maybe_stash() {
    if ! git diff --quiet HEAD || ! git diff --cached --quiet; then
        echo ""
        echo "--- Stashing uncommitted changes ---"
        git stash push -m "gitsync auto-stash"
        STASH_CREATED=1
    fi
}

maybe_pop() {
    if [[ "${STASH_CREATED}" -eq 1 ]]; then
        echo ""
        echo "--- Restoring stashed changes ---"
        git stash pop
        STASH_CREATED=0
    fi
}

load_config() {
    if [[ ! -f "${CONFIG_FILE}" ]]; then
        echo "Missing config file: ${CONFIG_FILE}"
        echo ""
        usage
        exit 1
    fi

    # shellcheck disable=SC1090
    source "${CONFIG_FILE}"

    HIERARCHY_LEVELS="${HIERARCHY_LEVELS:-3}"
    BASE_BRANCH="${BASE_BRANCH:-master}"

    if [[ "${HIERARCHY_LEVELS}" != "2" && "${HIERARCHY_LEVELS}" != "3" ]]; then
        echo "HIERARCHY_LEVELS must be 2 or 3."
        exit 1
    fi

    if [[ "${HIERARCHY_LEVELS}" == "3" ]]; then
        if [[ -z "${MAIN_FEATURE:-}" || -z "${FEATURE:-}" ]]; then
            echo "3-level config requires MAIN_FEATURE and FEATURE."
            exit 1
        fi
    fi
}

sync_base_from_remote() {
    local base_branch="$1"

    echo ""
    echo "--- Checking out ${base_branch} ---"
    git checkout "${base_branch}"

    echo "--- Merging ${REMOTE}/${base_branch} into ${base_branch} ---"
    git merge "${REMOTE}/${base_branch}" --no-edit
}

cmd_pull_2_level() {
    local branch="$1"

    confirm "Proceed to fetch ${REMOTE} and sync ${BASE_BRANCH} into ${branch}?"
    maybe_stash

    echo ""
    echo "--- Fetching ${REMOTE} ---"
    git fetch "${REMOTE}"

    sync_base_from_remote "${BASE_BRANCH}"

    echo ""
    echo "--- Checking out ${branch} ---"
    git checkout "${branch}"

    echo "--- Merging ${BASE_BRANCH} into ${branch} ---"
    git merge "${BASE_BRANCH}" --no-edit

    echo ""
    echo "--- Pull complete ---"
    maybe_pop
}

cmd_pull_3_level() {
    local sub_feature="$1"

    confirm "Proceed to fetch ${REMOTE} and sync ${MAIN_FEATURE} -> ${FEATURE} -> ${sub_feature}?"
    maybe_stash

    echo ""
    echo "--- Fetching ${REMOTE} ---"
    git fetch "${REMOTE}"

    sync_base_from_remote "${MAIN_FEATURE}"

    echo ""
    echo "--- Checking out ${FEATURE} ---"
    git checkout "${FEATURE}"

    echo "--- Merging ${MAIN_FEATURE} into ${FEATURE} ---"
    git merge "${MAIN_FEATURE}" --no-edit

    echo ""
    echo "--- Checking out ${sub_feature} ---"
    git checkout "${sub_feature}"

    echo "--- Merging ${FEATURE} into ${sub_feature} ---"
    git merge "${FEATURE}" --no-edit

    echo ""
    echo "--- Pull complete ---"
    maybe_pop
}

cmd_push_2_level() {
    local branch="$1"

    confirm "Push ${branch} to ${REMOTE}?"
    maybe_stash

    echo ""
    echo "--- Checking out ${branch} ---"
    git checkout "${branch}"

    echo "--- Pushing ${branch} ---"
    git push "${REMOTE}" "${branch}"

    echo ""
    echo "--- Push complete ---"
    maybe_pop
}

cmd_push_3_level() {
    local sub_feature="$1"

    confirm "Proceed to merge ${sub_feature} into ${FEATURE} and push ${FEATURE}?"
    maybe_stash

    echo ""
    echo "--- Checking out ${FEATURE} ---"
    git checkout "${FEATURE}"

    echo "--- Merging ${sub_feature} into ${FEATURE} ---"
    git merge "${sub_feature}" --no-edit

    echo ""
    echo "--- Pushing ${FEATURE} ---"
    git push "${REMOTE}" "${FEATURE}"

    echo ""
    echo "--- Returning to ${sub_feature} ---"
    git checkout "${sub_feature}"

    echo ""
    echo "--- Push complete ---"
    echo "Next step: open a PR from ${FEATURE} to ${MAIN_FEATURE}"
    maybe_pop
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --config)
            CONFIG_FILE="${2:-}"
            shift 2
            ;;
        --yes|-y)
            YES=1
            shift
            ;;
        --help|-h)
            usage
            exit 0
            ;;
        *)
            break
            ;;
    esac
done

COMMAND="${1:-}"
BRANCH="${2:-}"

if [[ -z "${COMMAND}" || -z "${BRANCH}" ]]; then
    usage
    exit 1
fi

load_config

case "${COMMAND}" in
    pull)
        if [[ "${HIERARCHY_LEVELS}" == "2" ]]; then
            cmd_pull_2_level "${BRANCH}"
        else
            cmd_pull_3_level "${BRANCH}"
        fi
        ;;
    push)
        if [[ "${HIERARCHY_LEVELS}" == "2" ]]; then
            cmd_push_2_level "${BRANCH}"
        else
            cmd_push_3_level "${BRANCH}"
        fi
        ;;
    *)
        usage
        exit 1
        ;;
esac
