# Sourced from release_mac.sh and release_ios.sh before any signing. The
# no-argument form uploads. Never interpret a misspelled --check as that.
check=
if [ "$#" -eq 1 ] && [ "$1" = --check ]; then
  check=1
elif [ "$#" -ne 0 ]; then
  echo "Usage: $0 [--check]" >&2
  exit 2
fi

if [ "$(git rev-parse --is-shallow-repository)" != false ]; then
  echo "The build number needs the full git history." >&2
  exit 1
fi
changes=$(git status --porcelain)
if [ -n "$changes" ]; then
  echo "Commit or set aside the changes first: a release is built from a commit." >&2
  exit 1
fi

# Follow the release rule in STATUS without fetching or pushing anything.
if [ -z "$check" ]; then
  head=$(git rev-parse --verify HEAD)
  if [ "$(git branch --show-current)" != main ] ||
     [ "$(git rev-parse --verify --quiet refs/remotes/origin/main)" != "$head" ]; then
    echo "Upload requires main at the same commit as origin/main." >&2
    exit 1
  fi
fi
