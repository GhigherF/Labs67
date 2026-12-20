FROM mcr.microsoft.com/dotnet/sdk:11.0-preview AS build
WORKDIR /src

COPY Server.csproj ./
RUN dotnet restore Server.csproj

COPY . ./
RUN dotnet publish Server.csproj -c Release -o /app/publish

FROM mcr.microsoft.com/dotnet/aspnet:11.0-preview AS runtime
WORKDIR /app
RUN mkdir -p /data

EXPOSE 8080
ENV ASPNETCORE_URLS=http://+:8080
ENV ASPNETCORE_ENVIRONMENT=Production
ENV HOTEL_DATABASE_PATH=/data/hotel.db

COPY --from=build /app/publish .

ENTRYPOINT ["dotnet", "Server.dll"]
