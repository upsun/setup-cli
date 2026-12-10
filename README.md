# Setup Upsun CLI

A GitHub Action that installs the [Upsun CLI](https://github.com/upsun/cli) and adds it to the `PATH`, so that later steps can run it.

```yaml
- uses: upsun/setup-cli@v1
- name: Push to staging
  env:
    UPSUN_CLI_TOKEN: ${{ secrets.UPSUN_CLI_TOKEN }}
  run: upsun push --target staging
```

The action installs the latest CLI release by default. It verifies the download against the release's checksums, and with the [gh CLI](https://cli.github.com/) (available on GitHub-hosted runners), against the release's attestation. It also sets `UPSUN_CLI_NO_INTERACTION=1`, so that commands do not ask questions.

It supports Linux (x64, arm64), macOS and Windows runners.

## Authentication

Create an [API token](https://docs.upsun.com/anchors/cli/api-token/) for a separate machine user, with access to the projects it needs, and store it as a [secret](https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-secrets). Pass the secret as `UPSUN_CLI_TOKEN` in the `env` of the steps that need it, not of the whole job or workflow, so that other steps cannot read it.

## Inputs

| Name      | Default  | Description                                |
|-----------|----------|--------------------------------------------|
| `version` | `latest` | The CLI version to install, e.g. `5.19.1`. |

## Outputs

| Name      | Description                                 |
|-----------|---------------------------------------------|
| `version` | The installed CLI version.                  |
| `path`    | The directory containing the CLI executable. |

## Versions

The action's versions are separate from the CLI's: `upsun/setup-cli@v1` installs the latest CLI, which aims to stay compatible with existing usage. To pin the CLI, set `version`. Dependabot does not update `with` inputs.

## License

[MIT](LICENSE)
