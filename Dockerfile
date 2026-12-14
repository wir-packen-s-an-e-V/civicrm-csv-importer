# syntax=docker/dockerfile:1

# Image of the importer: the backend serves the API, the SignalR hub and the SPA on port 8080.
# Settings come from environment variables only; docs/deployment.html lists them.
#
# The build context must hold .git with history back to the last tag: GitVersion derives the
# version that the log and the login response show. A ZIP download or a shallow clone fails.
# In GitHub Actions, check out with fetch-depth: 0 and pass context: . to build-push-action:
# its default Git context is shallow and drops .git.

# Node for the SPA build, copied into the SDK stage below.
FROM --platform=$BUILDPLATFORM node:26-slim@sha256:d1bc497dd8ceb2b022365a924f667bca16d1cfe64079911ede70f426a8346818 AS node

# The build stage runs on the build machine's platform. The publish output is
# framework-dependent and portable, so one build serves every target platform.
FROM --platform=$BUILDPLATFORM mcr.microsoft.com/dotnet/sdk:10.0@sha256:aff8e56307cc2389d1b07d60a2d9512402361d445be6e24630e1edf89ae50bcd AS build
COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /usr/local/lib/node_modules/npm /usr/local/lib/node_modules/npm
RUN ln -s ../lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm
ENV DOTNET_CLI_TELEMETRY_OPTOUT=1 \
    DOTNET_NOLOGO=1 \
    NG_CLI_ANALYTICS=false

WORKDIR /src

# SPA packages first: this layer changes only with the lock file.
COPY CiviCrmCsvImporter/ClientApp/package.json CiviCrmCsvImporter/ClientApp/package-lock.json CiviCrmCsvImporter/ClientApp/
RUN --mount=type=cache,target=/root/.npm \
    npm ci --prefix CiviCrmCsvImporter/ClientApp --legacy-peer-deps --no-audit --no-fund

COPY . .

# The publish target of the project runs npm install and npm run build for the SPA.
RUN --mount=type=cache,target=/root/.nuget/packages \
    dotnet publish CiviCrmCsvImporter/CiviCrmCsvImporter.csproj -c Release -p:UseAppHost=false -o /app

# The SPA calls the API on its own origin: an empty apibase makes every URL relative.
# The checked-in index.html points at a test server, app.config.json at localhost.
RUN spa=/app/ClientApp/dist/civiimporter/browser \
    && sed -i -E 's/("apibase"[[:space:]]*:[[:space:]]*)"[^"]*"/\1""/' "$spa/index.html" "$spa/assets/app.config.json" \
    && grep -q '"apibase": ""' "$spa/index.html" \
    && grep -q '"apibase": ""' "$spa/assets/app.config.json"


FROM mcr.microsoft.com/dotnet/aspnet:10.0@sha256:e4f02c02f087efd118ac2d279306df7ef2c686945dd9e42e53a5666564830cd7 AS runtime

LABEL org.opencontainers.image.source="https://github.com/wir-packen-s-an-e-V/civicrm-csv-importer" \
      org.opencontainers.image.description="Imports PayPal and bank donations (CSV, camt.052) into CiviCRM" \
      org.opencontainers.image.licenses="MIT"

# Kestrel:Endpoints in appsettings.json wins over ASPNETCORE_HTTP_PORTS, so the URL is set here.
# TZ matters: the bank duplicate check hashes the booking date with the server's UTC offset.
ENV ASPNETCORE_ENVIRONMENT=Production \
    Kestrel__Endpoints__Http__Url=http://+:8080 \
    TZ=Europe/Berlin \
    AppSettings__TransactionLogPath=/var/lib/civiimporter/transaction-logs

WORKDIR /app
COPY --from=build /app .

# The app writes CSV mappings and filenames.json into data/, creates pdf/ and pdfresults/
# in its working directory, and keeps the transaction logs outside /tmp.
RUN mkdir -p pdf pdfresults /var/lib/civiimporter/transaction-logs \
    && chown -R "$APP_UID:$APP_UID" data pdf pdfresults /var/lib/civiimporter

USER $APP_UID
EXPOSE 8080
ENTRYPOINT ["dotnet", "CiviCrmCsvImporter.dll"]
