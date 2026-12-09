#!/usr/bin/env bash
# Read-only drift report for this repo.
# Prints signals. Does not delete branches, change settings, merge, or push.
#
# Usage (from anywhere in the clone):
#   ./scripts/guardrail-check.sh
#
# Needs git, gh (read access), jq, and node. Honors REPO and RELEASE:
#   REPO=daltarescu-4581/stepbop-app RELEASE=release/<name>   (RELEASE only if a release branch exists)

set -u
set -o pipefail

REPO="${REPO:-daltarescu-4581/stepbop-app}"
# This repo has no release branch today; work branches come off main.
RELEASE="${RELEASE:-}"

for cmd in git gh jq node; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Missing '$cmd'. Install it and run this again."
    exit 1
  fi
done

root="$(git rev-parse --show-toplevel 2>/dev/null || true)"
if [ -z "$root" ]; then
  echo "Run this inside the stepbop-app clone."
  exit 1
fi
cd "$root"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

echo "Guardrail check for ${REPO}"
if [ -n "$RELEASE" ]; then echo "Release branch: ${RELEASE}"; else echo "Release branch: (none; work branches come off main)"; fi
echo "Read-only. This script does not delete branches or change GitHub."
echo

echo "== Repository settings =="
if gh api "repos/${REPO}" >"$tmp/repo.json" 2>"$tmp/repo.err"; then
  delete_on_merge="$(jq -r '.delete_branch_on_merge' "$tmp/repo.json")"
  echo "default branch: $(jq -r '.default_branch' "$tmp/repo.json")"
  echo "private: $(jq -r '.private' "$tmp/repo.json")"
  if [ "$delete_on_merge" = "true" ]; then
    echo "Automatically delete head branches: on"
  else
    echo "DRIFT  Automatically delete head branches is off (delete_branch_on_merge=${delete_on_merge})."
    echo "       Settings → General → Pull Requests → Automatically delete head branches."
  fi
else
  echo "Could not read repository settings."
  cat "$tmp/repo.err"
fi
echo

if [ -n "$RELEASE" ]; then echo "== Branch protection (main and ${RELEASE}) =="; else echo "== Branch protection (main) =="; fi
for branch in main ${RELEASE:+"$RELEASE"}; do
  enc="$(printf '%s' "$branch" | jq -sRr @uri)"
  if gh api "repos/${REPO}/branches/${enc}/protection" >"$tmp/prot.json" 2>"$tmp/prot.err"; then
    echo "OK     ${branch} has a protection payload."
    jq -r '
      "       pull request required: \(.required_pull_request_reviews != null)",
      "       force pushes enabled: \(.allow_force_pushes.enabled // .allow_force_pushes)",
      "       deletions enabled: \(.allow_deletions.enabled // .allow_deletions)",
      "       status checks: \([.required_status_checks.contexts[]?] | join(", ") | if . == "" then "(none)" else . end)"
    ' "$tmp/prot.json"
  else
    msg="$(jq -r '.message // empty' "$tmp/prot.json" 2>/dev/null || true)"
    if [ -z "$msg" ]; then
      msg="$(tr '\n' ' ' <"$tmp/prot.err")"
    fi
    echo "DRIFT  ${branch}: protection not confirmed."
    echo "       ${msg}"
    echo "       An admin checks Settings → Branches. A 403 from a non-admin token is not proof the branch is protected."
  fi
done
echo

echo "== Rulesets =="
if gh api "repos/${REPO}/rulesets" >"$tmp/rules.json" 2>"$tmp/rules.err"; then
  count="$(jq 'if type == "array" then length else 0 end' "$tmp/rules.json")"
  echo "rulesets visible: ${count}"
  jq -r '.[]? | "       \(.name) enforcement=\(.enforcement)"' "$tmp/rules.json"
else
  msg="$(jq -r '.message // empty' "$tmp/rules.json" 2>/dev/null || true)"
  if [ -z "$msg" ]; then
    msg="$(tr '\n' ' ' <"$tmp/rules.err")"
  fi
  echo "Rulesets not readable: ${msg}"
fi
echo

echo "== Merge commits on main that are not a GitHub pull-request merge =="
echo "First-parent history of origin/main. A GitHub pull-request merge subject starts with 'Merge pull request #'."
if ! git fetch origin main --quiet; then
  echo "git fetch origin main failed. Using the origin/main already in this clone."
fi
if git rev-parse --verify --quiet origin/main >/dev/null; then
  drift=0
  while IFS="$(printf '\t')" read -r sha subject; do
    [ -z "$sha" ] && continue
    case "$subject" in
      "Merge pull request #"*) ;;
      *)
        echo "DRIFT  ${sha}  ${subject}"
        drift=$((drift + 1))
        ;;
    esac
  done < <(git log origin/main --first-parent --merges --pretty=tformat:'%h%x09%s')
  if [ "$drift" -eq 0 ]; then
    echo "None. Every first-parent merge commit on main is a GitHub pull-request merge."
  else
    echo "${drift} merge commit(s) on main did not come from a pull-request merge."
  fi
else
  echo "origin/main is not in this clone."
fi
echo

echo "== Remote branches =="
if ! gh pr list --repo "$REPO" --state all --limit 1000 --json number,state,headRefName,title >"$tmp/prs.json" 2>"$tmp/pr.err"; then
  echo "Could not list pull requests."
  cat "$tmp/pr.err"
  exit 1
fi
pr_count="$(jq 'length' "$tmp/prs.json")"
if [ "$pr_count" -ge 1000 ]; then
  echo "Warning: pull-request list hit 1000. Older pull requests may be missing from this report."
fi
if ! git ls-remote --heads origin | awk '{print $2}' | sed 's#refs/heads/##' | sort >"$tmp/branches.txt"; then
  echo "Could not list remote heads."
  exit 1
fi

RELEASE="$RELEASE" node --input-type=module - "$tmp/prs.json" "$tmp/branches.txt" <<'EOF'
import { readFileSync } from "node:fs";

const release = process.env.RELEASE || "";
const prs = JSON.parse(readFileSync(process.argv[2], "utf8"));
const branches = readFileSync(process.argv[3], "utf8").split("\n").filter(Boolean);
const byHead = new Map();
for (const pr of prs) {
  const list = byHead.get(pr.headRefName) ?? [];
  list.push(pr);
  byHead.set(pr.headRefName, list);
}

const keepNamed = new Set(["main", release].filter(Boolean));
const open = [];
const merged = [];
const noPr = [];
const closed = [];
const otherRelease = [];

for (const branch of branches) {
  const related = byHead.get(branch) ?? [];
  const states = new Set(related.map((pr) => pr.state));
  if (keepNamed.has(branch)) continue;
  if (branch.startsWith("release/")) {
    otherRelease.push({ branch, related });
    continue;
  }
  if (states.has("OPEN")) {
    open.push({ branch, related: related.filter((pr) => pr.state === "OPEN") });
    continue;
  }
  if (states.has("MERGED")) {
    merged.push({
      branch,
      numbers: related.filter((pr) => pr.state === "MERGED").map((pr) => pr.number).sort((a, b) => a - b),
    });
    continue;
  }
  if (related.length > 0) {
    closed.push({ branch, related });
    continue;
  }
  noPr.push(branch);
}

const line = (pr) => `#${pr.number} ${pr.title}`;

console.log(`Open pull-request branches (keep; ${open.length}):`);
for (const item of open) {
  console.log(`  KEEP   ${item.branch}  ${item.related.map(line).join("; ")}`);
}
if (open.length === 0) console.log("  (none)");

console.log("");
console.log(`Merged pull requests whose branches are still on the remote (safe to delete once Dave approves; ${merged.length}):`);
for (const item of merged) {
  console.log(`  DRIFT  ${item.branch}  ${item.numbers.map((n) => `#${n}`).join(", ")}`);
}
if (merged.length === 0) console.log("  (none)");

console.log("");
console.log(`Branches with no pull request (not release branches; ${noPr.length}):`);
for (const branch of noPr) console.log(`  DRIFT  ${branch}`);
if (noPr.length === 0) console.log("  (none)");

console.log("");
console.log(`Closed pull requests that were not merged (look before deleting; ${closed.length}):`);
for (const item of closed) {
  console.log(`  LOOK   ${item.branch}  ${item.related.map(line).join("; ")}`);
}
if (closed.length === 0) console.log("  (none)");

console.log("");
console.log(`release/* branches${release ? ` besides ${release}` : ""} (${otherRelease.length}):`);
for (const item of otherRelease) {
  const prsText = item.related.length ? item.related.map(line).join("; ") : "no pull request";
  console.log(`  LOOK   ${item.branch}  ${prsText}`);
}
if (otherRelease.length === 0) console.log("  (none)");
EOF
