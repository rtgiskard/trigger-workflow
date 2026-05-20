# trigger-workflow

<!-- action-docs-description source="action.yml" -->
## Description

Trigger a workflow in another repository via Forgejo/Gitea API.
<!-- action-docs-description source="action.yml" -->
<!-- action-docs-inputs source="action.yml" -->
## Inputs

| name | description | required | default |
| --- | --- | --- | --- |
| `forgejo-url` | <p>Forgejo/Gitea API base URL (e.g. https://git.example.com/api/v1)</p> | `true` | `""` |
| `token` | <p>API token with workflow permission on target repo</p> | `true` | `""` |
| `repo` | <p>Target repository (owner/repo format)</p> | `true` | `""` |
| `workflow` | <p>Workflow filename to trigger (e.g. build.yml)</p> | `true` | `""` |
| `ref` | <p>Branch or tag ref to run workflow on (default: main)</p> | `false` | `"main"` |
| `inputs` | <p>Workflow inputs as JSON string (e.g. {"package": "foo", "version": "v1.0"})</p> | `false` | `"{}"` |
| `wait` | <p>Wait for workflow to complete (default: false)</p> | `false` | `"false"` |
| `timeout` | <p>Timeout in seconds when waiting (default: 300)</p> | `false` | `"300"` |
| `verbose` | <p>Increase verbosity for debugging</p> | `false` | `"false"` |
<!-- action-docs-inputs source="action.yml" -->

<!-- action-docs-outputs source="action.yml" -->
## Outputs

| name | description |
| --- | --- |
| `run-id` | <p>The ID of the triggered workflow run</p> |
| `run-url` | <p>URL to view the workflow run</p> |
<!-- action-docs-outputs source="action.yml" -->

## Examples

### Basic Usage

Trigger a workflow in another repository:

```yaml
jobs:
  trigger:
    runs-on: docker
    steps:
      - uses: actions/trigger-workflow@v1
        with:
          forgejo-url: https://git.example.com/api/v1
          token: ${{ secrets.FORGEJO_TOKEN }}
          repo: owner/thirdparty
          workflow: 02_dispatch.yaml
          inputs: '{"package": "my-package", "version": "v1.0.0"}'
```

### Trigger on Tag Push

Trigger thirdparty build when source repo pushes a tag:

```yaml
on:
  push:
    tags:
      - 'v*'

jobs:
  trigger-build:
    runs-on: docker
    steps:
      - uses: actions/trigger-workflow@v1
        with:
          forgejo-url: https://git.dev.oo/api/v1
          token: ${{ secrets.FORGEJO_TOKEN }}
          repo: giskard/thirdparty
          workflow: 02_dispatch.yaml
          inputs: |
            {
              "package": "my-package",
              "version": "${{ forgejo.ref_name }}",
              "source_repo": "${{ forgejo.repository }}"
            }
```

### Wait for Completion

Wait for the triggered workflow to finish:

```yaml
jobs:
  trigger:
    runs-on: docker
    steps:
      - uses: actions/trigger-workflow@v1
        with:
          forgejo-url: https://git.example.com/api/v1
          token: ${{ secrets.FORGEJO_TOKEN }}
          repo: owner/thirdparty
          workflow: build.yml
          inputs: '{"package": "foo"}'
          wait: true
          timeout: 600
```

### Verbose Mode

Enable verbose output for debugging:

```yaml
jobs:
  trigger:
    runs-on: docker
    steps:
      - uses: actions/trigger-workflow@v1
        with:
          forgejo-url: https://git.example.com/api/v1
          token: ${{ secrets.FORGEJO_TOKEN }}
          repo: owner/thirdparty
          workflow: build.yml
          verbose: true
```

## Requirements

- `curl` - for API requests
- `jq` - for JSON parsing (required when `wait: true`)

## Update the README

Using [action-docs](https://github.com/npalm/action-docs):

```shell
# Edit the action.yml file and run:
npx action-docs --update-readme
```