#!/bin/bash
# save.sh <branch> <status line> <token> : keeps a run's results on a branch of their own
cd results || exit 0
git init -q -b "$1"; git config user.name "Orion OS Builder"; git config user.email builder@orion-os.invalid
echo "$2" >status.txt; git add -A; git commit -qm "Results: $2"
git push -qf "https://x-access-token:$3@github.com/$GITHUB_REPOSITORY" "$1"
