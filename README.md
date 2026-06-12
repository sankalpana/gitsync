# gitsync

`gitsync` is a small Bash utility for syncing Git branches in 2-level or 3-level branch hierarchies.

It helps developers keep their working branch updated by stashing local changes, fetching the remote, merging parent branches in order, and restoring the stash.

## Requirements

- Bash
- Git
- Existing local branches for the configured hierarchy

## Installation

Download `gitsync.sh` into your repository.

```bash
curl -o gitsync.sh https://example.com/gitsync.sh
chmod +x gitsync.sh
```

Or clone/copy the utility and place `gitsync.sh` in the repository where you want to run it.

Create a config file in the repository root:

```bash
cp .gitsync.conf.example .gitsync.conf
```

Edit `.gitsync.conf` for your branch hierarchy.

## Configuration

### 2-Level Hierarchy

Use this when developers work directly from `master`.

```bash
HIERARCHY_LEVELS=2
BASE_BRANCH=master
REMOTE=origin
```

Branch flow:

```text
master -> feature-branch
```

Pull sync:

```text
stash changes -> fetch -> merge origin/master into master -> merge master into feature branch -> pop stash
```

### 3-Level Hierarchy

Use this when work flows from a main feature branch to a developer feature branch, then to a sub-feature branch.

```bash
HIERARCHY_LEVELS=3
MAIN_FEATURE=Feature-branch
FEATURE=Developer-feature-branch
REMOTE=origin
```

Branch flow:

```text
MAIN_FEATURE -> FEATURE -> sub-feature-branch
```

Pull sync:

```text
stash changes -> fetch -> merge origin/MAIN_FEATURE into MAIN_FEATURE -> merge MAIN_FEATURE into FEATURE -> merge FEATURE into sub-feature branch -> pop stash
```

Push sync:

```text
stash changes -> merge sub-feature branch into FEATURE -> push FEATURE -> pop stash
```

## Usage

### Pull Latest Changes

For 2-level config:

```bash
./gitsync.sh pull my-feature-branch
```

For 3-level config:

```bash
./gitsync.sh pull my-sub-feature-branch
```

### Push Changes

For 2-level config, this pushes the selected branch:

```bash
./gitsync.sh push my-feature-branch
```

For 3-level config, this merges the sub-feature branch into `FEATURE` and pushes `FEATURE`:

```bash
./gitsync.sh push my-sub-feature-branch
```

## Options

Use a custom config file:

```bash
./gitsync.sh --config path/to/gitsync.conf pull my-feature-branch
```

Skip confirmation prompts:

```bash
./gitsync.sh --yes pull my-feature-branch
```

Show help:

```bash
./gitsync.sh --help
```

## Example `.gitsync.conf`

```bash
# 2-level example
HIERARCHY_LEVELS=2
BASE_BRANCH=master
REMOTE=origin
```

```bash
# 3-level example
HIERARCHY_LEVELS=3
MAIN_FEATURE=Feature-branch
FEATURE=Developer-feature-branch
REMOTE=origin
```

## Notes

- Run the script from inside the Git repository.
- The configured branches must already exist locally.
- The script creates an auto-stash only when there are uncommitted changes.
- If a merge conflict happens, Git stops the script. Resolve the conflict manually.
- Review changes before using `--yes`.
