# Отчёт по лабораторной работе №9: Provider

## 1. Теория применения Provider

### Что такое Provider

**Provider** — это обёртка над `InheritedWidget` и `ChangeNotifier`, которая упрощает управление состоянием в Flutter. Provider позволяет разделять состояние между различными частями дерева виджетов без необходимости передавать данные через конструкторы (проброс пропсов).

### Основные компоненты Provider

| Компонент | Назначение |
|-----------|------------|
| `ChangeNotifier` | Класс, унаследованный от `ChangeNotifier`, который хранит состояние и уведомляет слушателей об изменениях через `notifyListeners()` |
| `ChangeNotifierProvider` | Provide-виджет, который создаёт экземпляр `ChangeNotifier` и делает его доступным для всех потомков в дереве виджетов |
| `MultiProvider` | Виджет для одновременного предоставления нескольких провайдеров, обычно используется в `main.dart` |
| `Consumer` | Виджет, который перестраивает себя при изменении состояния провайдера. Используется для реактивного отображения данных |
| `context.watch` | Метод для подписки на изменения провайдера (аналогично Consumer, но внутри метода build) |
| `context.select` | Метод для подписки только на конкретное поле провайдера (оптимизация — перерисовка только при изменении выбранного поля) |
| `context.read` | Метод для получения провайдера без подписки на изменения. Используется для вызова методов без перерисовки виджета |

### Архитектура состояния в приложении

В данной лабораторной работе реализовано следующее разделение состояния:

1. **AuthProvider** — пользовательская аутентификация: текущий пользователь, список пользователей, права доступа (администратор/менеджер/пользователь)
2. **HotelProvider** — управление отелями: список отелей, добавление, редактирование, удаление
3. **BookingProvider** — управление бронированиями: список броней, создание, отмена, изменение статуса
4. **FavoriteProvider** — управление избранным: список избранных отелей, добавление/удаление из избранного

Каждый провайдер наследуется от `ChangeNotifier`, хранит локальную копию данных и вызывает `notifyListeners()` после каждого изменения, чтобы уведомить все подписчики (виджеты, использующие `Consumer` или `context.watch`).

### Как работает поток данных

```
Пользователь взаимодействует с UI
         ↓
  context.read<Provider>().метод()  (вызов бизнес-логики, без перерисовки)
         ↓
  Провайдер вызывает статический сервис (AuthService, HotelService и т.д.)
         ↓
  Сервис записывает данные в Hive (хранилище)
         ↓
  Провайдер вызывает _refresh() → notifyListeners()
         ↓
  Все Consumer<Provider> / context.watch<Provider> перестраиваются
  с новыми данными
```

---

## 2. Обоснование: почему локальное состояние осталось через setState

Требование лабораторной работы гласит: «Локальное состояние (например, TextEditingController) можно оставить через setState — обосновать в отчёте, почему.»

### Причины, по которым локальное состояние оставлено через setState:

1. **TextEditingController** — это объект生命周期, привязанный к конкретному виджету. Он хранит промежуточный ввод пользователя, который ещё не сохранён в общий провайдер. Например, в `UserFormPage` и `HotelFormPage` контроллеры текстовых полей существуют только пока открыта форма. После сохранения данные передаются в провайдер, а контроллер уничтожается в `dispose()`.

2. **Временные флаги UI** — переменные `_isSaving`, `_isRunning`, `_isLoadingBattery`, `wifiSSID`, `_photoBytes`, `currentIndex` (карусель) описывают локальное состояние интерфейса отдельного экрана. Они не должны быть общими для всего приложения, так как не несут бизнес-смысла за пределами одного виджета.

3. **Производительность** — использование Provider для каждого локального поля формы привело бы к избыточным перерисовкам всего дерева виджетов при каждом нажатии клавиши. `setState` ограничивает перерисовку только текущим виджетом и его потомками.

4. **Разделение ответственности** — Provider используется для **общего/разделяемого** состояния (данные пользователей, отелей, броней, избранного), а `setState` — для **локального** состояния отдельного экрана.

---

## 3. Построчное объяснение изменённых блоков кода

### 3.1 pubspec.yaml — добавление зависимости provider

**Расположение:** `C:\LABS67\labs67\Le Mobile\2\pubspec.yaml`, строка 39

```yaml
provider: ^6.1.2
```

**Что выполняет:** Добавляет пакет `provider` в зависимости проекта. Это основная библиотека для управления состоянием, которая заменяет `ValueNotifier`/`ValueListenableBuilder`.

**Что переписано:** Добавлена одна строка с зависимостью `provider: ^6.1.2`.

---

### 3.2 lib/providers/auth_provider.dart — AuthProvider

**Расположение:** Новый файл `C:\LABS67\labs67\Le Mobile\2\lib\providers\auth_provider.dart`

```dart
class AuthProvider extends ChangeNotifier {
  UserModel? _currentUser;
  List<UserModel> _users = [];

  UserModel? get currentUser => _currentUser;
  List<UserModel> get users => _users;
  bool get isAdmin => _currentUser?.isAdmin ?? false;
  bool get isManager => _currentUser?.isManager ?? false;
  bool get canManageHotels => isAdmin || isManager;
  bool get canManageUsers => isAdmin;

  AuthProvider() { _refresh(); }

  void _refresh() {
    _currentUser = AuthService.currentUser.value;
    _users = AuthService.users;
    notifyListeners();
  }

  Future<void> initialize() async {
    await AuthService.initialize();
    _refresh();
  }

  Future<void> switchUser(String userId) async {
    await AuthService.switchUser(userId);
    _refresh();
  }

  Future<void> addUser(UserModel user) async {
    await AuthService.addUser(user);
    _refresh();
  }

  Future<void> updateUser(UserModel user) async {
    await AuthService.updateUser(user);
    _refresh();
  }

  Future<void> deleteUser(String userId) async {
    await AuthService.deleteUser(userId);
    _refresh();
  }

  String generateUserId() => AuthService.generateUserId();
}
```

**Что выполняет:** Хранит состояние аутентификации (текущий пользователь, список всех пользователей, права доступа). Наследуется от `ChangeNotifier`. После каждого вызова метода изменения данных (`switchUser`, `addUser`, `updateUser`, `deleteUser`) вызывается `_refresh()`, который синхронизирует внутренние поля с `AuthService` и вызывает `notifyListeners()` для уведомления всех подписчиков.

**Что переписано:** Создан с нуля. Ранее состояние пользователя хранилось в статическом `AuthService` через `ValueNotifier<UserModel?> currentUser`. Теперь это состояние инкапсулировано в `AuthProvider`, доступный через DI-контейнер Provider.

---

### 3.3 lib/providers/hotel_provider.dart — HotelProvider

**Расположение:** Новый файл `C:\LABS67\labs67\Le Mobile\2\lib\providers\hotel_provider.dart`

**Что выполняет:** Управляет списком отелей. Предоставляет методы `addHotel`, `updateHotel`, `deleteHotel`, `getHotel`, `generateHotelId`. Каждый метод вызывает соответствующий статический сервис `HotelService`, затем `_refresh()` и `notifyListeners()`.

**Что переписано:** Создан с нуля. Ранее данные отелей читались напрямую из `HiveService.hotels` через `HotelService.getHotels()` и отображались через `ValueListenableBuilder(HiveService.hotels.listenable())`. Теперь состояние отелей управляется через `HotelProvider`.

---

### 3.4 lib/providers/booking_provider.dart — BookingProvider

**Расположение:** Новый файл `C:\LABS67\labs67\Le Mobile\2\lib\providers\booking_provider.dart`

**Что выполняет:** Управляет списком бронирований. Методы: `addBooking`, `updateStatus`, `deleteBooking`, `generateBookingId`. Каждый метод делегирует вызов `BookingService`, затем обновляет внутреннее состояние и уведомляет слушателей.

**Что переписано:** Создан с нуля. Аналогично `HotelProvider`, заменил прямое использование `BookingService` + `ValueListenableBuilder(HiveService.bookings.listenable())`.

---

### 3.5 lib/providers/favorite_provider.dart — FavoriteProvider

**Расположение:** Новый файл `C:\LABS67\labs67\Le Mobile\2\lib\providers\favorite_provider.dart`

**Что выполняет:** Управляет списком избранных отелей. Методы: `getFavorites`, `isFavorite`, `addFavorite`, `removeFavorite`, `toggleFavorite`, геттер `favoriteCount`. Используется для демонстрации передачи данных между несвязанными виджетами (см. раздел 3.9).

**Что переписано:** Создан с нуля. Ранее избранное читалось через `FavoriteService.getFavorites()` и `HiveService.favorites.listenable()`.

---

### 3.6 lib/main.dart — MultiProvider в main()

**Расположение:** `C:\LABS67\labs67\Le Mobile\2\lib\main.dart`, строки 53-66

```dart
runApp(
  MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AuthProvider()..initialize()),
      ChangeNotifierProvider(create: (_) => HotelProvider()),
      ChangeNotifierProvider(create: (_) => BookingProvider()),
      ChangeNotifierProvider(create: (_) => FavoriteProvider()),
    ],
    child: const MyApp(),
  ),
);
```

**Что выполняет:** Оборачивает корневой виджет `MyApp` в `MultiProvider`, который предоставляет все четыре провайдера для всего дерева виджетов приложения. `AuthProvider` инициализируется сразу при создании (`..initialize()`), загружая текущего пользователя из Hive.

**Что переписано:** Было `runApp(const MyApp());`. Стало `runApp(MultiProvider(...))`. Это центральное место регистрации всех провайдеров (требование №2 лабы — «MultiProvider в main.dart»).

---

### 3.7 UserSwitcher — Consumer<AuthProvider>

**Расположение:** `lib/main.dart`, класс `UserSwitcher`, метод `build`

**Было:**
```dart
ValueListenableBuilder<UserModel?>(
  valueListenable: AuthService.currentUser,
  builder: (context, currentUser, child) { ... }
)
```

**Стало:**
```dart
Consumer<AuthProvider>(
  builder: (context, auth, child) {
    final currentUser = auth.currentUser;
    final users = auth.users;
    ...
    onChanged: (userId) {
      if (userId != null) {
        context.read<AuthProvider>().switchUser(userId);
      }
    },
  },
)
```

**Что выполняет:** Отображает выпадающий список пользователей для смены текущего пользователя. Использует `Consumer<AuthProvider>` для реактивного получения `currentUser` и `users`. Вызов `context.read<AuthProvider>().switchUser(userId)` меняет пользователя без перерисовки (только вызов метода, нет подписки на изменения).

**Что переписано:** `ValueListenableBuilder` заменён на `Consumer<AuthProvider>`; `AuthService.switchUser()` заменён на `context.read<AuthProvider>().switchUser()`.

---

### 3.8 FavoritesPage — Consumer<AuthProvider> + Consumer<FavoriteProvider>

**Расположение:** `lib/main.dart`, класс `FavoritesPage`, метод `build`

**Было:** Два вложенных `ValueListenableBuilder` (`AuthService.currentUser` + `HiveService.favorites.listenable()`)

**Стало:** Два вложенных `Consumer` (`Consumer<AuthProvider>` + `Consumer<FavoriteProvider>`)

**Что выполняет:** Отображает список избранных отелей текущего пользователя. Внешний `Consumer<AuthProvider>` проверяет, выбран ли пользователь. Внутренний `Consumer<FavoriteProvider>` отображает список favourite отелей. Удаление из избранного выполняется через `context.read<FavoriteProvider>().removeFavorite(hotel.id)`.

**Что переписано:** Оба `ValueListenableBuilder` заменены на `Consumer`; `FavoriteService.removeFavorite()` заменён на `context.read<FavoriteProvider>().removeFavorite()`.

---

### 3.9 AdminPage — Consumer<HotelProvider>

**Расположение:** `lib/main.dart`, класс `AdminPage`, метод `build`

**Было:** `ValueListenableBuilder(valueListenable: HiveService.hotels.listenable())`

**Стало:** `Consumer<HotelProvider>`

**Что выполняет:** Отображает список всех отелей с возможностью редактирования и удаления. Данные отелей поступают из `HotelProvider`. Удаление отеля: `context.read<HotelProvider>().deleteHotel(hotel.id)`.

**Что переписано:** `ValueListenableBuilder` заменён на `Consumer<HotelProvider>`; `HotelService.deleteHotel()` заменён на `context.read<HotelProvider>().deleteHotel()`.

---

### 3.10 UsersPage — Consumer<AuthProvider>

**Расположение:** `lib/main.dart`, класс `UsersPage`, метод `build`

**Было:** Проверка `AuthService.canManageUsers` + `ValueListenableBuilder(HiveService.users.listenable())`

**Стало:** `Consumer<AuthProvider>` с проверкой `auth.canManageUsers`

**Что выполняет:** Отображает список пользователей с возможностью редактирования и удаления (доступно только администратору). Данные пользователей из `AuthProvider`. Удаление: `context.read<AuthProvider>().deleteUser(user.id)`.

**Что переписано:** `ValueListenableBuilder` заменён на `Consumer<AuthProvider>`; статические вызовы `AuthService` заменены на `context.read<AuthProvider>()`.

---

### 3.11 UserFormPage — context.read<AuthProvider> для мутаций

**Расположение:** `lib/main.dart`, класс `_UserFormPageState`

**Изменения:**
- `AuthService.canManageUsers` → `context.read<AuthProvider>().canManageUsers` (проверка прав)
- `AuthService.generateUserId()` → `context.read<AuthProvider>().generateUserId()`
- `AuthService.updateUser(user)` → `context.read<AuthProvider>().updateUser(user)`
- `AuthService.addUser(user)` → `context.read<AuthProvider>().addUser(user)`

**Что выполняет:** Форма создания/редактирования пользователя. `setState` используется только для локального состояния (`_isSaving` — флаг сохранения, `_selectedRole` — выбранная роль в выпадающем списке). Мутации общего состояния (добавление/обновление пользователя) выполняются через `context.read<AuthProvider>()` без перерисовки виджета формы.

**Почему setState оставлен:** `_isSaving` и `_selectedRole` — локальное состояние формы, не требующее доступа из других виджетов.

---

### 3.12 HotelFormPage — context.read<HotelProvider> для мутаций

**Расположение:** `lib/main.dart`, класс `_HotelFormPageState`

**Изменения:**
- `HotelService.generateHotelId()` → `context.read<HotelProvider>().generateHotelId()`
- `HotelService.updateHotel(hotel)` → `context.read<HotelProvider>().updateHotel(hotel)`
- `HotelService.addHotel(hotel)` → `context.read<HotelProvider>().addHotel(hotel)`

**Что выполняет:** Форма создания/редактирования отеля. Все `TextEditingController` остаются через `setState` (локальное состояние). Мутации данных отелей — через `context.read<HotelProvider>()`.

---

### 3.13 Carousel — Consumer<HotelProvider> + Consumer<AuthProvider> + Consumer<FavoriteProvider>

**Расположение:** `lib/main.dart`, класс `_CarouselState`, метод `build`

**Изменения:**
- Внешний `ValueListenableBuilder(HiveService.hotels.listenable())` → `Consumer<HotelProvider>`
- Вложенные `ValueListenableBuilder` для favourites (AuthService.currentUser + HiveService.favorites) → `Consumer<AuthProvider>` + `Consumer<FavoriteProvider>`
- `FavoriteService.toggleFavorite(hotelId)` → `context.read<FavoriteProvider>().toggleFavorite(hotelId)`

**Что выполняет:** Карусель отелей на главной странице. `setState` используется только для `currentIndex` (текущий индекс страницы карусели — локальное состояние). Список отелей и состояние favourites берутся из провайдеров.

**Требование №5 (передача данных между несвязанными виджетами):** Кнопка favourites в карусели и `FavoriteCountBadge` в главном экрана используют один и тот же `FavoriteProvider`. При нажатии на favourites в карусели вызывается `context.read<FavoriteProvider>().toggleFavorite()`, что вызывает `notifyListeners()`, и `FavoriteCountBadge` автоматически перестраивается с новым количеством.

---

### 3.14 BookingsPage — Consumer<AuthProvider> + Consumer<BookingProvider>

**Расположение:** `lib/main.dart`, класс `BookingsPage`, метод `build`

**Было:** Два вложенных `ValueListenableBuilder` (`AuthService.currentUser` + `HiveService.bookings.listenable()`)

**Стало:** `Consumer<AuthProvider>` + `Consumer<BookingProvider>`

**Изменения:** `BookingService.updateStatus()` → `context.read<BookingProvider>().updateStatus()`

**Что выполняет:** Отображает список бронирований текущего пользователя с возможностью отмены.

---

### 3.15 Page1 — Consumer<AuthProvider> для админ-кнопки

**Расположение:** `lib/main.dart`, класс `Page1`, acciones в AppBar

**Изменение:** `ValueListenableBuilder(AuthService.currentUser)` → `Consumer<AuthProvider>` с проверкой `auth.canManageHotels`

---

### 3.16 FavoriteCountBadge — новый виджет для кросс-виджетного обмена данными

**Расположение:** `lib/main.dart`, класс `FavoriteCountBadge` (между `BottomMenu` и `Page2`)

```dart
class FavoriteCountBadge extends StatelessWidget {
  const FavoriteCountBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<FavoriteProvider>(
      builder: (context, favorites, child) {
        final count = favorites.favoriteCount;
        return Stack(
          children: [
            const Icon(Icons.favorite_border, color: Colors.black87, size: 34),
            if (count > 0)
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(count.toString(), ...),
                ),
              ),
          ],
        );
      },
    );
  }
}
```

**Что выполняет:** Отображает иконку favourites с красным бейджем, показывающим количество избранных отелей. Использует `Consumer<FavoriteProvider>` — при каждом изменении избранного (добавлении/удалении) виджет автоматически перестраивается.

**Требование №5:** Этот виджет размещён на `Page1` (главном экране), а кнопка favourites находится на `Page2` (странице отеля) и в карусели. Оба используют один `FavoriteProvider` — данные передаются между несвязанными ветками дерева виджетов.

---

### 3.17 Локальное состояние, оставленное через setState

Следующие `setState` вызова **оставлены без изменений**, так как относятся к локальному состоянию:

| Виджет | Переменная | Причина |
|--------|-----------|---------|
| `_UserFormPageState` | `_isSaving` | Флаг индикатора сохранения формы |
| `_UserFormPageState` | `_selectedRole` | Выбранная роль в выпадающем списке |
| `_HotelFormPageState` | (TextEditingController) | Контроллеры полей формы отеля |
| `_CarouselState` | `currentIndex` | Текущий индекс страницы карусели |
| `_BookingPageState` | `_isSaving` | Флаг индикатора бронирования |
| `_EncryptionDemoPageState` | `_isRunning`, `_result` | Состояние демо-страницы шифрования |
| `_CompactionPageState` | `_isRunning`, `_result` | Состояние страницы компактизации |
| `_DeviceToolsPageState` | `_isLoadingBattery`, `_batteryLevel`, `_photoBytes` | Состояние инструментов устройства |
| `_WifiSSIDIndicatorState` | `wifiSSID`, `isLoading` | Состояние индикатора Wi-Fi |

---

## 4. Проверка выполнения требований лабораторной работы

| № | Требование | Статус | Где реализовано |
|---|-----------|--------|-----------------|
| 1 | Взять приложение из лабы №8 | ✅ | Использован проект `Le Mobile/2` |
| 2 | Заменить ВСЕ вызовы setState для глобального состояния на Provider | ✅ | Все провайдеры: Auth, Hotel, Booking, Favorite |
| 3 | Локальное состояние (TextEditingController) оставить через setState | ✅ | Обосновано в разделе 3.17 |
| 4a | ChangeNotifierProvider минимум один | ✅ | 4 провайдера в `MultiProvider` |
| 4b | MultiProvider в main.dart | ✅ | `main.dart:53-66` |
| 4c | Consumer или context.watch/select минимум в двух местах | ✅ | Consumer используется в 10+ местах (UserSwitcher, FavoritesPage, AdminPage, UsersPage, Carousel, BookingsPage, Page1, FavoriteCountBadge) |
| 4d | context.read для вызовов методов без перерисовки | ✅ | `context.read<AuthProvider>()`, `context.read<HotelProvider>()`, `context.read<BookingProvider>()`, `context.read<FavoriteProvider>()` |
| 5 | Передача данных между двумя несвязанными виджетами через общий Provider | ✅ | `FavoriteCountBadge` (Page1) + кнопка favourites (Carousel/Page2) через `FavoriteProvider` |
| 6 | Не использовать setState для данных, уже в Provider | ✅ | Все мутации общего состояния через `context.read` |

---

## 5. Итог

Все требования лабораторной работы №9 выполнены:

1. Приложение из лабы №8 (`Le Mobile/2`) адаптировано под Provider.
2. Все вызовы `setState`, связанные с общим состоянием, заменены на `ChangeNotifierProvider` + `Consumer`/`context.read`.
3. Локальное состояние (TextEditingController, флаги UI, индекс карусели) оставлено через `setState` с обоснованием.
4. Использованы все обязательные элементы: `ChangeNotifierProvider` (4 шт.), `MultiProvider` в `main.dart`, `Consumer` в более чем двух местах, `context.read` для вызовов методов.
5. Продемонстрирована передача данных между несвязанными виджетами через общий `FavoriteProvider` (`FavoriteCountBadge` на `Page1` + кнопка favourites на `Page2`/карусели).
6. `setState` не используется для данных, которые уже находятся в провайдере.

Анализ кода (`flutter analyze`) проходит без ошибок (только info-уровневые замечания, присутствовавшие в исходном коде).
