#!/bin/bash
# SPDX-License-Identifier: MIT

set -e

if ${VERBOSE:-false}; then set -x; fi

: ${FORGEJO_URL:=}
: ${TOKEN:=}
: ${REPO:=}
: ${WORKFLOW:=}
: ${REF:=main}
: ${INPUTS:={}}
: ${WAIT:=false}
: ${TIMEOUT:=10}

die() { echo "$1" && exit "${2:-1}"; }

FORGEJO_URL="${FORGEJO_URL%/}"

[ -z "$FORGEJO_URL" ] && die "Error: FORGEJO_URL is required"
[ -z "$TOKEN" ] && die "Error: TOKEN is required"
[ -z "$REPO" ] && die "Error: REPO is required"
[ -z "$WORKFLOW" ] && die "Error: WORKFLOW is required"

fetch_run_response() {
	curl -s \
		-H "Authorization: token ${TOKEN}" \
		-H "Accept: application/json" \
		"${FORGEJO_URL}/repos/${REPO}/actions/runs/${1}"
}

ENDPOINT="${FORGEJO_URL}/repos/${REPO}/actions/workflows/${WORKFLOW}/dispatches"

echo "→ Repository: ${REPO}:${REF}"
echo "→ Workflow: ${WORKFLOW}"
echo "→ Inputs: ${INPUTS}"

MERGED_INPUTS=$(echo "$INPUTS" | yq -o=json ".timeout = \"$TIMEOUT\"")

RESPONSE=$(curl -s -w "\n%{http_code}" -X POST \
	-H "Authorization: token ${TOKEN}" \
	-H "Accept: application/json" \
	-H "Content-Type: application/json" \
	"${ENDPOINT}" \
	-d "{\"ref\": \"${REF}\", \"inputs\": ${MERGED_INPUTS}, \"return_run_info\": true}")

HTTP_CODE=$(echo "$RESPONSE" | tail -n1)
BODY=$(echo "$RESPONSE" | sed '$d')

[ "$HTTP_CODE" != "201" ] && die "✗ Failed to trigger workflow (HTTP $HTTP_CODE)\n  Response: $BODY"

RUN_ID=$(echo "$BODY" | yq -r '.id')

RUN_RESPONSE=$(fetch_run_response "$RUN_ID")
RUN_URL=$(echo "$RUN_RESPONSE" | yq -r '.html_url')

echo "✓ Workflow triggered: ${RUN_URL}"

echo "run_id=${RUN_ID}" >>$GITHUB_OUTPUT
echo "run_url=${RUN_URL}" >>$GITHUB_OUTPUT

${WAIT} || exit 0

echo "→ Waiting for completion (timeout: ${TIMEOUT}m)..."
START_TIME=$(date +%s)

while true; do
	[ $TIMEOUT -gt 0 ] && {
		CURRENT_TIME=$(date +%s)
		ELAPSED=$((CURRENT_TIME - START_TIME))

		[ $ELAPSED -gt $((TIMEOUT * 60)) ] && die "✗ Timeout waiting for workflow to complete"
	}

	RUN_RESPONSE=$(fetch_run_response "$RUN_ID")
	RUN_STATUS=$(echo "$RUN_RESPONSE" | yq -r '.status')

	echo "  Status: ${RUN_STATUS}"

	case "$RUN_STATUS" in
	success) die "✓ Workflow completed successfully" 0 ;;
	failure) die "✗ Workflow failed" ;;
	cancelled) die "✗ Workflow cancelled" ;;
	esac

	sleep 10
done
