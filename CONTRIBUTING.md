# Contributing

Thank you for helping. This page explains how to build and test the importer and what a pull request needs before a maintainer merges it.

The documentation lives as linked HTML pages in [`docs/`](docs/). Open [`docs/index.html`](docs/index.html) in a browser straight from the checkout. Read the page for the area you change before you change it: the pages say how the code works and list known bugs as warnings.

## Before you start

- For a bug, open an issue with the bug form first, unless the fix is a few lines.
- For a new feature or a larger change, open an issue with the feature form and wait for a maintainer's answer. That saves you work on something the project cannot take.
- Report a security vulnerability as [`SECURITY.md`](SECURITY.md) describes, never as a public issue.

## Set up

You need:

- A git clone. A zip download does not build, because the build derives the version number from git.
- The .NET 10 SDK.
- Node.js `^22.22.3`, `^24.15.0` or `>=26.0.0` with npm, as Angular 22 requires.
- Docker, to run a local CiviCRM.

Install the SPA packages once:

```sh
cd CiviCrmCsvImporter/ClientApp
npm ci --legacy-peer-deps
```

`--legacy-peer-deps` is required: one package still declares an older Angular as its peer.

## Run the app locally

The Aspire AppHost in `dev/AppHost` starts everything: MariaDB and CiviCRM in Docker with seeded test data, the backend and the SPA.

```sh
./scripts/app-host.sh              # Ctrl+C stops it
./scripts/kill-app-host.sh         # stops it from another terminal
```

The first start pulls about 2 GB of images and installs CiviCRM, which takes a few minutes. Then open http://localhost:4200 and log in as `demo@example.org` with the password `demo-api-key`. The backend does not reload: after a backend change, run `./scripts/app-host.sh --restart`.

[`docs/dev-setup.html`](docs/dev-setup.html) explains the ports, the test data, how to reset it, and how to run the app against a CiviCRM of your own.

## Build and test

Run these from the repository root before you open a pull request. Each must pass:

```sh
node docs/tools/check-docs.mjs
dotnet build CiviCrmCsvImporter.sln
(cd CiviCrmCsvImporter/ClientApp && npm run build)
```

The tests:

```sh
# backend, under two time zones and cultures, as the CI runs them
TZ=UTC LANG=C dotnet test --solution CiviCrmCsvImporter.sln
TZ=Europe/Berlin LANG=de_DE.UTF-8 dotnet test --solution CiviCrmCsvImporter.sln

# backend coverage, fails below the minimum
./scripts/test-coverage.sh

# SPA, once with coverage, fails below the minimum
(cd CiviCrmCsvImporter/ClientApp && npm run test:coverage)
```

Plain `npm test` starts watch mode and does not exit. The tests against the local CiviCRM skip themselves when no CiviCRM answers. [`docs/testing.html`](docs/testing.html) lists the minimum coverage, how to run single tests and how to add one.

## Pull requests

- **One topic per pull request.** Keep refactorings apart from fixes and features.
- **English** for code, comments, commit messages, the pull request and the docs.
- **The title becomes the commit.** A maintainer squash-merges every pull request into one commit on `main`. Its subject is the pull request title, its body the description. Write the title in the imperative, for example "Skip empty rows in the PayPal import".
- **The CI must be green.** It builds the solution and runs the backend tests in both time zones, the SPA build and tests with their minimum coverage, and the docs check.
- **Pull requests from forks** run the CI only after a maintainer has looked at the change and approved the run. Expect a short wait on your first push.
- **Invented data only.** Use `example.org` addresses and invented names, IBANs and amounts in code, tests, docs, screenshots and commits. Never include real donor data, API keys, site keys, passwords or a production `appsettings.*.json`.
- **Update the docs.** A change that alters documented behaviour updates the page that owns it in the same pull request. [`docs/WRITING.md`](docs/WRITING.md) holds the rules for the pages.
- **Follow the code style** of the file you change. [`docs/conventions.html`](docs/conventions.html) lists line endings, encodings and formatters per file type. Keep a file's format, so the diff shows only your change.

The maintainers get every pull request for review. Answer or resolve each review comment; a pull request with open conversations cannot be merged.

## License

By contributing, you agree that your contribution is licensed under the [MIT License](LICENSE) of this project.

Everyone in this project follows the [code of conduct](CODE_OF_CONDUCT.md).
