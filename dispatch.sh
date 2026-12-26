#!/usr/bin/env bash
set -euo pipefail

[[ ${ACCOUNT_ID:-} =~ ^[A-Za-z0-9_-]+$ ]] || { echo 'Invalid account ID' >&2; exit 2; }
[[ ${MODE:-} =~ ^(both|kcs|labs)$ ]] || { echo 'Mode must be both, kcs, or labs' >&2; exit 2; }
[[ ${KC_PARALLEL:-} =~ ^[0-9]+$ ]] && (( KC_PARALLEL >= 1 && KC_PARALLEL <= 256 )) || { echo 'Invalid kc_parallel' >&2; exit 2; }
[[ ${LAB_PARALLEL:-} =~ ^[0-9]+$ ]] && (( LAB_PARALLEL >= 1 && LAB_PARALLEL <= 70 )) || { echo 'Invalid lab_parallel' >&2; exit 2; }
[[ ${AGREE_TERMS:-} == true || ${AGREE_TERMS:-} == false ]] || { echo 'agree_terms must be true or false' >&2; exit 2; }
[[ ${BACKEND_OWNER:-} =~ ^[A-Za-z0-9-]+$ && ${BACKEND_REPO:-} =~ ^[A-Za-z0-9_.-]+$ && ${BACKEND_REF:-} =~ ^[A-Za-z0-9_./-]+$ ]] || { echo 'Invalid backend target' >&2; exit 2; }
[[ -n ${BACKEND_TOKEN:-} ]] || { echo 'Missing backend token' >&2; exit 2; }
command -v jq >/dev/null || { echo 'jq is required on the caller runner' >&2; exit 2; }

base="https://api.github.com/repos/$BACKEND_OWNER/$BACKEND_REPO/actions/workflows"
headers=(-H 'Accept: application/vnd.github+json' -H "Authorization: Bearer $BACKEND_TOKEN" -H 'X-GitHub-Api-Version: 2026-03-10' -H 'Content-Type: application/json')

dispatch() {
  local lane=$1 workflow=$2 payload=$3 response code body run_id run_url
  response=$(curl --silent --show-error --location --retry 3 --retry-all-errors --max-time 60 \
    "${headers[@]}" -X POST "$base/$workflow/dispatches" --data "$payload" -w '\n%{http_code}')
  code=${response##*$'\n'}
  body=${response%$'\n'*}
  if [[ $code != 200 && $code != 204 ]]; then
    echo "GitHub rejected $lane dispatch (HTTP $code): $body" >&2
    return 1
  fi
  run_id=$(jq -r '.workflow_run_id // empty' <<<"$body" 2>/dev/null || true)
  run_url=$(jq -r '.html_url // empty' <<<"$body" 2>/dev/null || true)
  if [[ -n ${GITHUB_OUTPUT:-} ]]; then
    printf '%s_run_id=%s\n%s_run_url=%s\n' "$lane" "$run_id" "$lane" "$run_url" >> "$GITHUB_OUTPUT"
  fi
  echo "Dispatched $lane for $ACCOUNT_ID${run_url:+: $run_url}"
}

if [[ $MODE == both || $MODE == kcs ]]; then
  payload=$(jq -nc --arg ref "$BACKEND_REF" --arg account "$ACCOUNT_ID" --arg parallel "$KC_PARALLEL" \
    '{ref:$ref,inputs:{account:$account,parallel:$parallel}}')
  dispatch kc aws-kc-per-job.yml "$payload"
fi
if [[ $MODE == both || $MODE == labs ]]; then
  payload=$(jq -nc --arg ref "$BACKEND_REF" --arg account "$ACCOUNT_ID" --arg parallel "$LAB_PARALLEL" --arg agree "$AGREE_TERMS" \
    '{ref:$ref,inputs:{account:$account,parallel:$parallel,agree_terms:$agree}}')
  dispatch lab aws-labs-only.yml "$payload"
fi
