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

# Build API endpoint
ENDPOINT="${FORGEJO_URL}/repos/${REPO}/actions/workflows/${WORKFLOW}/dispatches"

echo "* Target repository: ${REPO}:${REF}"
echo "* Triggering workflow: ${WORKFLOW}"
echo "* Inputs: ${INPUTS}"

# Trigger the workflow
RESPONSE=$(curl -s -w "\n%{http_code}" -X POST \
	-H "Authorization: token ${TOKEN}" \
	-H "Accept: application/json" \
	-H "Content-Type: application/json" \
	"${ENDPOINT}" \
	-d "{\"ref\": \"${REF}\", \"inputs\": ${INPUTS}}")

HTTP_CODE=$(echo "$RESPONSE" | tail -n1)
BODY=$(echo "$RESPONSE" | sed '$d')

if [ "$HTTP_CODE" != "204" ]; then
	echo "Error: Failed to trigger workflow (HTTP $HTTP_CODE)"
	echo "Response: $BODY"
	exit 1
fi

echo "Workflow triggered successfully"

# If wait is enabled, poll for run status
if ${WAIT}; then
	echo "Waiting for workflow to complete (timeout: ${TIMEOUT}s)..."

	# Get the latest run for this workflow
	RUNS_ENDPOINT="${FORGEJO_URL}/repos/${REPO}/actions/workflows/${WORKFLOW}/runs"

	START_TIME=$(date +%s)

	while true; do
		CURRENT_TIME=$(date +%s)
		ELAPSED=$((CURRENT_TIME - START_TIME))

		if [ $ELAPSED -ge $TIMEOUT ]; then
			echo "Error: Timeout waiting for workflow to complete"
			exit 1
		fi

		# Get latest run
		RUNS_RESPONSE=$(curl -s \
			-H "Authorization: token ${TOKEN}" \
			-H "Accept: application/json" \
			"${RUNS_ENDPOINT}?limit=1")

		RUN_ID=$(echo "$RUNS_RESPONSE" | jq -r '.workflow_runs[0].id // empty')
		RUN_STATUS=$(echo "$RUNS_RESPONSE" | jq -r '.workflow_runs[0].status // empty')
		RUN_CONCLUSION=$(echo "$RUNS_RESPONSE" | jq -r '.workflow_runs[0].conclusion // empty')

		if [ -z "$RUN_ID" ]; then
			echo "Waiting for run to start..."
			sleep 5
			continue
		fi

		echo "Run ID: ${RUN_ID}, Status: ${RUN_STATUS}, Conclusion: ${RUN_CONCLUSION:-running}"

		# Check if completed
		if [ "$RUN_STATUS" == "completed" ]; then
			if [ "$RUN_CONCLUSION" == "success" ]; then
				echo "Workflow completed successfully"
				RUN_URL="${FORGEJO_URL%/api/v1}/${REPO}/actions/runs/${RUN_ID}"
				echo "* RUN_URL: ${RUN_URL}"
				echo "run-id=${RUN_ID}" >>$GITHUB_OUTPUT
				echo "run-url=${RUN_URL}" >>$GITHUB_OUTPUT
				exit 0
			else
				echo "Error: Workflow completed with conclusion: ${RUN_CONCLUSION}"
				exit 1
			fi
		fi

		sleep 10
	done
else
	# Just output a placeholder URL (we don't know the run ID without waiting)
	RUN_URL="${FORGEJO_URL%/api/v1}/${REPO}/actions"
	echo "* RUN_URL: ${RUN_URL}"
	echo "run-url=${RUN_URL}" >>$GITHUB_OUTPUT
fi
