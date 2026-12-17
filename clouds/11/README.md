# LR#10 — CI/CD с Jenkins (Continuous Integration / Continuous Deployment)

## Состав работы
Продолжение проекта из ЛР#9 (вариант из ЛР#1): распределённое серверное приложение на C# (.NET 11 preview) — сервер бронирования отелей с EventBroker, NodeCluster и BookingService.

## Структура папки `clouds/11/`

```
clouds/11/
├── Jenkinsfile                 # Pipeline с 6 этапами (Checkout, Restore, Build, Test, Package, Deploy)
├── .gitignore                  # Исключает bin/, obj/, *.db, *.dll и пр.
├── README.md                   # Этот файл
└── Server/                     # Серверное C#-приложение (перенесено из clouds/9)
    ├── Server.csproj
    ├── Program.cs
    ├── mr.buisness.cs          # BookingService, Hotel, Room, Guest, Booking, Payment
    ├── DistributedNode.cs
    ├── EventBroker.cs
    ├── EventBrokerCluster.cs
    ├── EventPublisher.cs
    ├── EventSubscriberRegistry.cs
    ├── EventLogSubscriber.cs
    ├── DomainEvent.cs
    ├── NodeCluster.cs
    ├── Dockerfile
    ├── deployment.yaml
    ├── service.yaml
    ├── configmap.yaml
    ├── appsettings.json
    ├── appsettings.Development.json
    ├── BD.sql
    ├── data.json
    ├── .dockerignore
    └── Properties/
        └── launchSettings.json
└── Server.Tests/               # Проект модульных тестов (xUnit)
    ├── Server.Tests.csproj
    └── BookingServiceTests.cs  # 5 тестов BookingService
```

## Jenkins Pipeline (Jenkinsfile)

Шесть этапов, переход к следующему только после успеха предыдущего:

| Этап | Команда | Назначение |
|------|---------|------------|
| Checkout | `checkout scm` | Получение кода из Git |
| Restore | `dotnet restore clouds/11/Server/Server.csproj` | Восстановление зависимостей .NET |
| Build | `dotnet build clouds/11/Server/Server.csproj --configuration Release` | Сборка проекта |
| Test | `dotnet test clouds/11/Server.Tests/Server.Tests.csproj --configuration Release` | Запуск 5 Unit-тестов |
| Package | `docker build -t hotel-server:%BUILD_NUMBER% clouds/11/Server` | Сборка Docker-образа с уникальным тегом |
| Deploy | `kubectl set image deployment/hotel-server-deployment hotel-server=hotel-server:%BUILD_NUMBER%`<br>`kubectl rollout status deployment/hotel-server-deployment --timeout=120s` | Обновление образа в Kubernetes и ожидание rollout |

Тег Docker-образа = номер сборки Jenkins (`%BUILD_NUMBER%`).  
Контейнер в Deployment: `hotel-server`, Deployment: `hotel-server-deployment`.

## Unit-тесты (Server.Tests)

5 тестов, все проходят:
1. `GetDatabaseStatus_ReturnsPrimaryActive` — статус БД (Primary активна)
2. `AddGuest_StoresGuest` — добавление гостя в БД
3. `CheckAvailability_UnknownRoom_ReturnsTrue` — проверка свободного номера
4. `CreateBooking_InvalidDates_ThrowsArgumentException` — валидация дат брони
5. `SetPrimaryAvailable_TogglesActiveDatabase` — переключение primary/replica

## Jenkins Job

- **Название:** `RIOT-CICD`
- **Тип:** Pipeline
- **Definition:** Pipeline script from SCM
- **SCM:** Git
- **Repository URL:** `https://github.com/GhigherF/Labs67`
- **Ветка:** `main`
- **Script Path:** `clouds/11/Jenkinsfile`
- **Триггер:** Poll SCM (каждые 5 мин) / ручной запуск

## Версии инструментов

| Инструмент | Версия |
|------------|--------|
| .NET SDK | 11.0.100-preview.7.26381.103 |
| Git | 2.56.1.windows.1 |
| Docker | 29.6.2 |
| kubectl | v1.36.1 |
| Jenkins | 2.580.3 |
| Java (JDK) | Eclipse Temurin 25.0.5.1 LTS |

## Проверка результата

После успешного Deploy:
```bash
kubectl rollout status deployment/hotel-server-deployment
kubectl get deployments
kubectl get pods
kubectl port-forward service/hotel-server-service 8081:80
curl http://localhost:8081/          # главная страница
curl http://localhost:8081/api/rooms  # список комнат
```

## Моделирование ошибки

Для проверки остановки Pipeline при упавших тестах:
1. Временно изменить тест в `Server.Tests/BookingServiceTests.cs` так, чтобы он падал.
2. Закоммитить и запустить Pipeline — этап Test завершится с ошибкой, Package и Deploy не запустятся.
3. Вернуть тест к исходному состоянию, повторный запуск — все этапы SUCCESS.

## Результат выполнения Pipeline (build #3)

Все 6 этапов завершены со статусом **SUCCESS**:
- Код получен из Git (rev 8d2e94e)
- Зависимости восстановлены
- Проект собран (0 ошибок)
- 5/5 Unit-тестов пройдены
- Docker-образ `hotel-server:3` собран
- Образ развёрнут в Kubernetes (rollout успешно)
