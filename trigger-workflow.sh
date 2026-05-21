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
: ${TIMEOUT:=300}

# Validate required inputs
if [ -z "$FORGEJO_URL" ]; then
	echo "Error: FORGEJO_URL is required"
	exit 1
fi

if [ -z "$TOKEN" ]; then
	echo "Error: TOKEN is required"
	exit 1
fi

if [ -z "$REPO" ]; then
	echo "Error: REPO is required"
	exit 1
fi

if [ -z "$WORKFLOW" ]; then
	echo "Error: WORKFLOW is required"
	exit 1
fi

# Normalize URL (remove trailing slash)
FORGEJO_URL="${FORGEJO_URL%/}"

ENDPOINT="${FORGEJO_URL}/repos/${REPO}/actions/workflows/${WORKFLOW}/dispatches"

echo "→ Repository: ${REPO}:${REF}"
echo "→ Workflow: ${WORKFLOW}"
echo "→ Inputs: ${INPUTS}"

RESPONSE=$(curl -s -w "\n%{http_code}" -X POST \
	-H "Authorization: token ${TOKEN}" \
	-H "Accept: application/json" \
	-H "Content-Type: application/json" \
	"${ENDPOINT}" \
	-d "{\"ref\": \"${REF}\", \"inputs\": ${INPUTS}, \"return_run_info\": true}")

HTTP_CODE=$(echo "$RESPONSE" | tail -n1)
BODY=$(echo "$RESPONSE" | sed '$d')

if [ "$HTTP_CODE" != "201" ]; then
	echo "✗ Failed to trigger workflow (HTTP $HTTP_CODE)"
	echo "  Response: $BODY"
	exit 1
fi

RUN_ID=$(echo "$BODY" | jq -r '.id // empty')
RUN_URL="${FORGEJO_URL%/api/v1}/${REPO}/actions/runs/${RUN_ID}"

echo "✓ Workflow triggered: ${RUN_URL:-unknown}"

echo "run-id=${RUN_ID}" >>$GITHUB_OUTPUT
echo "run-url=${RUN_URL}" >>$GITHUB_OUTPUT

${WAIT} || exit 0

echo "→ Waiting for completion (timeout: ${TIMEOUT}s)..."

RUNS_ENDPOINT="${FORGEJO_URL}/repos/${REPO}/actions/runs/${RUN_ID}"
START_TIME=$(date +%s)

while true; do
	CURRENT_TIME=$(date +%s)
	ELAPSED=$((CURRENT_TIME - START_TIME))

	if [ $ELAPSED -ge $TIMEOUT ]; then
		echo "✗ Timeout waiting for workflow to complete"
		exit 1
	fi

	RUN_RESPONSE=$(curl -s \
		-H "Authorization: token ${TOKEN}" \
		-H "Accept: application/json" \
		"${RUNS_ENDPOINT}")

	RUN_STATUS=$(echo "$RUN_RESPONSE" | jq -r '.status // empty')
	RUN_CONCLUSION=$(echo "$RUN_RESPONSE" | jq -r '.conclusion // empty')

	echo "  Status: ${RUN_STATUS}, Conclusion: ${RUN_CONCLUSION:-running}"

	if [ "$RUN_STATUS" == "completed" ]; then
		if [ "$RUN_CONCLUSION" == "success" ]; then
			echo "✓ Workflow completed successfully"
			exit 0
		else
			echo "✗ Workflow completed with: ${RUN_CONCLUSION}"
			exit 1
		fi
	fi

	sleep 10
done
