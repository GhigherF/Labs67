# LR#10 — CI/CD с Jenkins (Непрерывная интеграция и непрерывное развертывание)

## 1. Теоретические сведения

### 1.1 CI/CD — что это и зачем нужно

CI/CD (Continuous Integration / Continuous Delivery / Continuous Deployment) — совокупность практик автоматизации разработки, проверки, сборки и доставки программного обеспечения. CI/CD позволяет организовать последовательный процесс, в котором изменения исходного кода автоматически проходят необходимые проверки и подготавливаются к развертыванию.

Без CI/CD разработчик может:
- изменить исходный код и забыть выполнить сборку;
- не заметить ошибку в одном из модулей;
- создать Docker-образ из неправильной версии приложения;
- развернуть приложение, которое не прошло тестирование.

### 1.2 Различия между CI, CD и Continuous Deployment

| Практика | Назначение | Что происходит |
|----------|------------|----------------|
| **Continuous Integration** (непрерывная интеграция) | Регулярное объединение изменений с общей версией проекта и автоматическая проверка | Разработчик делает commit → система получает код → восстанавливает зависимости → собирает проект → запускает тесты |
| **Continuous Delivery** (непрерывная доставка) | Автоматическая подготовка проверенной версии к развертыванию | После успешной сборки и тестирования приложение упаковывается в артефакт (Docker-образ), готовый к развертыванию. Развертывание может запускаться после ручного подтверждения |
| **Continuous Deployment** (непрерывное развертывание) | Автоматическое развертывание успешно прошедших всех проверок изменений в целевой среде без ручного подтверждения | Каждый успешный проход Pipeline автоматически обновляет приложение в Kubernetes |

### 1.3 Последовательность этапов Pipeline в ЛР#10

| Этап | Назначение | Команда |
|------|------------|---------|
| Checkout | Получение исходного кода из Git | `checkout scm` |
| Restore | Восстановление зависимостей .NET | `dotnet restore` |
| Build | Сборка проекта | `dotnet build --configuration Release` |
| Test | Запуск автоматических тестов | `dotnet test --configuration Release` |
| Package | Создание Docker-образа | `docker build -t hotel-server:%BUILD_NUMBER%` |
| Deploy | Развертывание новой версии в Kubernetes | `kubectl set image` + `kubectl rollout status` |

Переход к следующему этапу происходит только после успешного выполнения предыдущего. Если Unit-тесты завершились с ошибкой, Pipeline не переходит к созданию Docker-образа и развертыванию.

### 1.4 Роль Jenkins

Jenkins — сервер автоматизации для задач сборки, тестирования и доставки ПО. В ЛР Jenkins:
- получает исходный код из Git;
- запускает команды сборки (.NET);
- выполняет автоматические тесты;
- создает Docker-образы;
- взаимодействует с Kubernetes (kubectl);
- сохраняет результаты выполнения заданий;
- отображает ошибки и журналы;
- запускает последовательности действий в виде Pipeline.

Jenkinsfile хранится в Git-репозитории (способ "Pipeline script from SCM"), что позволяет версионировать процесс автоматизации вместе с кодом.

---

## 2. Структура проекта

### 2.1 Расположение файлов в Git-репозитории

Репозиторий: `https://github.com/GhigherF/Labs67`  
Ветка: `main`  
Путь к Pipeline: `clouds/11/Jenkinsfile`

```
clouds/11/
├── Jenkinsfile                 # Описание Jenkins Pipeline (6 этапов)
├── .gitignore                  # Исключает bin/, obj/, *.db, *.dll и пр.
├── README.md                   # Данный файл
└── Server/                     # Серверное C#-приложение
    ├── Server.csproj           # Основной проект (.NET 11 preview)
    ├── Program.cs              # Точка входа, настройка хоста
    ├── mr.buisness.cs          # BookingService, Hotel, Room, Guest, Booking, Payment
    ├── DistributedNode.cs
    ├── EventBroker.cs
    ├── EventBrokerCluster.cs
    ├── EventPublisher.cs
    ├── EventSubscriberRegistry.cs
    ├── EventLogSubscriber.cs
    ├── DomainEvent.cs
    ├── NodeCluster.cs
    ├── Dockerfile              # Сборка Docker-образа
    ├── deployment.yaml         # Kubernetes Deployment
    ├── service.yaml            # Kubernetes Service
    ├── configmap.yaml          # Kubernetes ConfigMap
    ├── appsettings.json
    ├── appsettings.Development.json
    ├── BD.sql
    ├── data.json
    ├── .dockerignore
    └── Properties/
        └── launchSettings.json
└── Server.Tests/               # Проект модульных тестов (xUnit)
    ├── Server.Tests.csproj
    └── BookingServiceTests.cs  # 5 тестов
```

### 2.2 Пути к проектам

| Параметр | Значение |
|----------|----------|
| Путь к серверному проекту | `clouds/11/Server/Server.csproj` |
| Путь к тестовому проекту | `clouds/11/Server.Tests/Server.Tests.csproj` |
| Версия .NET | .NET 11.0.100-preview.7.26381.103 |
| Тестовый фреймворк | xUnit 2.9.3 |
| Способ запуска тестов | `dotnet test` (Unit-тесты) |

### 2.3 Unit-тесты (Server.Tests)

5 тестов, все проходят:
1. `GetDatabaseStatus_ReturnsPrimaryActive` — статус БД (Primary активна)
2. `AddGuest_StoresGuest` — добавление гостя в БД
3. `CheckAvailability_UnknownRoom_ReturnsTrue` — проверка свободного номера
4. `CreateBooking_InvalidDates_ThrowsArgumentException` — валидация дат брони
5. `SetPrimaryAvailable_TogglesActiveDatabase` — переключение primary/replica

---

## 3. Jenkins Pipeline (Jenkinsfile)

### 3.1 Полное описание

Jenkinsfile содержит объявление Pipeline с шестью обязательными этапами. Каждый этап выполняется только после успешного завершения предыдущего.

```groovy
pipeline {
    agent any

    environment {
        DOCKER_IMAGE = 'hotel-server'
        SERVER_DEPLOYMENT = 'hotel-server-deployment'
        SERVER_CONTAINER = 'hotel-server'
        TAG = "${env.BUILD_NUMBER}"
        SOLUTION = 'clouds\\11\\Server\\Server.csproj'
        TEST_PROJECT = 'clouds\\11\\Server.Tests\\Server.Tests.csproj'
    }

    options {
        buildDiscarder(logRotator(numToKeepStr: '10'))
        timestamps()
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }
        stage('Restore') {
            steps {
                bat "dotnet restore %SOLUTION%"
            }
        }
        stage('Build') {
            steps {
                bat "dotnet build %SOLUTION% --configuration Release"
            }
        }
        stage('Test') {
            steps {
                bat "dotnet test %TEST_PROJECT% --configuration Release"
            }
        }
        stage('Package') {
            steps {
                bat "docker build -t %DOCKER_IMAGE%:%TAG% clouds/11/Server"
            }
        }
        stage('Deploy') {
            steps {
                bat "kubectl set image deployment/%SERVER_DEPLOYMENT% %SERVER_CONTAINER%=%DOCKER_IMAGE%:%TAG%"
                bat 'kubectl rollout status deployment/hotel-server-deployment --timeout=120s'
            }
        }
    }

    post {
        success { echo 'Pipeline завершён успешно' }
        failure { echo 'Pipeline завершён с ошибкой' }
        always { echo 'Итог сборки: ${currentBuild.result}' }
    }
}
```

### 3.2 Описание этапов

**Checkout** — `checkout scm` получает исходный код из Git-репозитория, указанного в настройках Jenkins Job. Используется ревизия коммита из ветки `main`.

**Restore** — `dotnet restore` восстанавливает NuGet-зависимости для серверного проекта. Проверяет возможность получения необходимых пакетов перед сборкой.

**Build** — `dotnet build --configuration Release` компилирует проект в режиме Release. Если есть ошибки компиляции, этап завершается с ошибкой.

**Test** — `dotnet test --configuration Release` запускает 5 Unit-тестов проекта `Server.Tests`. Если хоть один тест падает, этап завершается с ошибкой, и последующие этапы (Package, Deploy) не выполняются.

**Package** — `docker build -t hotel-server:%BUILD_NUMBER%` создает Docker-образ с уникальным тегом, равным номеру сборки Jenkins. Выполняется только после успешного прохождения тестов.

**Deploy** — `kubectl set image` обновляет образ в Deployment `hotel-server-deployment`, после чего `kubectl rollout status` ожидает завершения обновления.

---

## 4. Настройка Jenkins Job

### 4.1 Создание задания

1. Открыть веб-интерфейс Jenkins: `http://localhost:8081`
2. Нажать "New Item" → ввести имя `RIOT-CICD` → выбрать тип "Pipeline"
3. В разделе "Pipeline":
   - Definition: **Pipeline script from SCM**
   - SCM: **Git**
   - Repository URL: `https://github.com/GhigherF/Labs67`
   - Branches to build: `*/main`
   - Script Path: `clouds/11/Jenkinsfile`
4. (Опционально) В разделе "Build Triggers" включить **Poll SCM** с расписанием `H/2 * * * *` (проверка раз в 2 минуты)
5. Сохранить задание

### 4.2 Требования к окружению Jenkins

Процесс Jenkins должен иметь доступ к следующим командам (из того же PATH, в котором запущен Jenkins):
- `dotnet --version` — .NET SDK
- `git --version` — Git
- `docker --version` — Docker
- `kubectl version --client` — kubectl
- Доступ к веб-интерфейсу Jenkins

В данной реализации Jenkins запускается от текущего пользователя Windows, поэтому имеет доступ к Docker Desktop и локальному кластеру Kubernetes (контекст `docker-desktop`).

---

## 5. Результаты выполнения Pipeline

### 5.1 Успешный запуск (build #3)

Все 6 этапов завершены со статусом **SUCCESS**:

```
[Pipeline] stage (Checkout)    → Получение исходного кода из Git     → УСПЕХ
[Pipeline] stage (Restore)     → dotnet restore                      → УСПЕХ
[Pipeline] stage (Build)       → dotnet build --configuration Release → УСПЕХ (0 ошибок)
[Pipeline] stage (Test)        → dotnet test                         → УСПЕХ (5/5 тестов)
[Pipeline] stage (Package)     → docker build -t hotel-server:3     → УСПЕХ
[Pipeline] stage (Deploy)      → kubectl set image + rollout status  → УСПЕХ
```

Итог: `Finished: SUCCESS`

### 5.2 Проверка Docker-образа

После выполнения этапа Package образ доступен локально:
- Имя образа: `hotel-server`
- Тег: номер сборки Jenkins (например, `3`, `4`)
- Команда проверки: `docker images`
- Подробная информация: `docker image inspect hotel-server:3`

### 5.3 Проверка Kubernetes

После Deploy:
- Deployment `hotel-server-deployment` использует образ `hotel-server:4` (последний успешный тег)
- Pod `hotel-server-deployment-*` в состоянии `Running` (1/1)
- Rollout завершён успешно

```bash
kubectl get deployment hotel-server-deployment -o jsonpath='{.spec.template.spec.containers[0].image}'
# hotel-server:4

kubectl get pods -l app=hotel-server
# hotel-server-deployment-6ffb66f559-7xnhd   1/1     Running   0   8m

kubectl rollout status deployment/hotel-server-deployment
# deployment "hotel-server-deployment" successfully rolled out
```

### 5.4 Проверка через Service

После развертывания приложение доступно через Kubernetes Service. Контрольный запрос:

```bash
kubectl port-forward service/hotel-server-service 8080:8080
curl http://localhost:8080/
```

---

## 6. Моделирование ошибок

### 6.1 Ошибка тестирования

Для проверки остановки Pipeline при упавших тестах:
1. Временно изменить один из тестов в `Server.Tests/BookingServiceTests.cs` (например, изменить ожидаемое значение в `Assert`)
2. Закоммитить и запушить в Git
3. Запустить Pipeline

**Ожидаемый результат:**
- Checkout — УСПЕХ
- Restore — УСПЕХ
- Build — УСПЕХ
- Test — ОШИБКА (тест упал)
- Pipeline — `FAILED`
- Package и Deploy — НЕ ВЫПОЛНЯЮТСЯ

После эксперимента восстановить правильную реализацию теста, отправить исправление в Git и запустить Pipeline повторно (должен пройти успешно).

### 6.2 Ошибка развертывания

Временно указать неправильное имя Deployment или контейнера в этапе Deploy Jenkinsfile, запустить Pipeline — этап Deploy завершится с ошибкой. После этого восстановить правильное имя и запустить Pipeline повторно.

---

## 7. Таблица результатов проверки

| Проверяемый параметр | Результат |
|----------------------|-----------|
| Название Git-репозитория | `Labs67` |
| URL репозитория | `https://github.com/GhigherF/Labs67` |
| Используемая ветка | `main` |
| Название Jenkins Job | `RIOT-CICD` |
| Расположение Jenkinsfile | `clouds/11/Jenkinsfile` |
| Версия .NET SDK | 11.0.100-preview.7.26381.103 |
| Версия Git | 2.56.1.windows.1 |
| Версия Docker | 29.6.2 |
| Версия kubectl | v1.36.1 |
| Версия Jenkins | 2.580.3 |
| Результат первого запуска Pipeline | SUCCESS (build #3) |
| Количество Unit-тестов | 5 |
| Успешных тестов | 5 |
| Неуспешных тестов | 0 |
| Имя Docker-образа | `hotel-server` |
| Тег Docker-образа | номер сборки Jenkins (`%BUILD_NUMBER%`) |
| Имя Deployment | `hotel-server-deployment` |
| Имя контейнера | `hotel-server` |
| Статус Deployment | Running, rollout успешен |

---

## 8. Как подключается и где находится всё

### 8.1 Git-репозиторий
- **URL:** `https://github.com/GhigherF/Labs67`
- **Ветка:** `main`
- **Содержит:** исходный код сервера, тесты, Dockerfile, Jenkinsfile, конфигурационные файлы Kubernetes, `.gitignore`
- **Не содержит:** пароли, токены, секретные данные

### 8.2 Jenkins
- **URL:** `http://localhost:8081`
- **Job:** `RIOT-CICD` (Pipeline script from SCM)
- **Скрипт:** `clouds/11/Jenkinsfile`
- **Запуск:** вручную или по Poll SCM

### 8.3 Docker
- **Образ:** `hotel-server:<BUILD_NUMBER>`
- **Сборка:** `docker build -t hotel-server:%BUILD_NUMBER% clouds/11/Server`
- **Контекст:** `clouds/11/Server`

### 8.4 Kubernetes
- **Кластер:** Docker Desktop (локальный, контекст `docker-desktop`)
- **Deployment:** `hotel-server-deployment`
- **Контейнер:** `hotel-server`
- **Service:** `hotel-server-service`
- **Образ в Deployment:** обновляется через `kubectl set image`

---

## 9. Итог

Pipeline LR#10 реализует полную цепочку CI/CD:
1. ✅ Получение кода из Git (Checkout)
2. ✅ Восстановление зависимостей .NET (Restore)
3. ✅ Сборка проекта (Build)
4. ✅ Запуск Unit-тестов (Test, 5/5 проходят)
5. ✅ Создание Docker-образа с уникальным тегом (Package)
6. ✅ Развертывание в Kubernetes (Deploy)

Pipeline корректно останавливается при ошибке на любом обязательном этапе и не переходит к последующим этапам. После успешного прохождения всех этапов новая версия приложения развертывается в Kubernetes и становится доступной через Service.
