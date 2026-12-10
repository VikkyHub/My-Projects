# Build context must be the repository root (content JSON lives in mobile/assets/content):
#   docker build -f backend/Dockerfile -t speakeasy-api .
FROM mcr.microsoft.com/dotnet/sdk:8.0 AS build
WORKDIR /src
COPY mobile/assets/content mobile/assets/content
COPY backend/src/SpeakEasy.Api/SpeakEasy.Api.csproj backend/src/SpeakEasy.Api/
RUN dotnet restore backend/src/SpeakEasy.Api/SpeakEasy.Api.csproj
COPY backend/src backend/src
RUN dotnet publish backend/src/SpeakEasy.Api/SpeakEasy.Api.csproj -c Release -o /app --no-restore

FROM mcr.microsoft.com/dotnet/aspnet:8.0
WORKDIR /app
ENV ASPNETCORE_URLS=http://+:8080 \
    DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=false
RUN apt-get update && apt-get install -y --no-install-recommends tzdata && rm -rf /var/lib/apt/lists/*
COPY --from=build /app .
USER app
EXPOSE 8080
HEALTHCHECK CMD wget -qO- http://localhost:8080/health || exit 1
ENTRYPOINT ["dotnet", "SpeakEasy.Api.dll"]
