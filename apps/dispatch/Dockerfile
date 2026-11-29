# DISPATCH · internal API (internal ingress)
# Multi-stage build. Terraform runs it in the cloud with ACR Tasks (az acr build):
# no Docker needed on your laptop.
ARG SDK_IMAGE=mcr.microsoft.com/dotnet/sdk:10.0
ARG RUNTIME_IMAGE=mcr.microsoft.com/dotnet/aspnet:10.0-noble-chiseled

FROM ${SDK_IMAGE} AS build
WORKDIR /src
COPY Dispatch.csproj .
RUN dotnet restore
COPY . .
RUN dotnet publish Dispatch.csproj -c Release -o /app --no-restore

# Chiseled image: no shell, no package manager, runs as the non-root "app" user.
FROM ${RUNTIME_IMAGE}
WORKDIR /app
COPY --from=build /app .
USER $APP_UID
ENV ASPNETCORE_HTTP_PORTS=8080
EXPOSE 8080
ENTRYPOINT ["dotnet", "Dispatch.dll"]
