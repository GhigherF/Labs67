import 'package:provider/provider.dart';
import 'models/hotel_model.dart';
import 'models/booking_model.dart';
import 'services/hive_services.dart';
import 'services/auth.dart';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'models/user_model.dart';
import 'providers/auth_provider.dart';
import 'providers/hotel_provider.dart';
import 'providers/booking_provider.dart';
import 'providers/favorite_provider.dart';



Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await HiveService.init();
  await AuthService.initialize();
  debugPrint('========== CURRENT USER ==========');
  debugPrint('Name: ${AuthService.currentUser.value?.name}');
  debugPrint('Role: ${AuthService.currentUser.value?.role}');
  debugPrint('Can manage hotels: ${AuthService.canManageHotels}');
  debugPrint('Can manage users: ${AuthService.canManageUsers}');
  debugPrint('========== HIVE USERS ==========');

  for (final entry in HiveService.users.toMap().entries) {
    final user = UserModel.fromMap(entry.value);
    debugPrint('${user.name} | ${user.role}');
  }

  debugPrint('========== HIVE HOTELS ==========');

  for (final entry in HiveService.hotels.toMap().entries) {
    final hotel = HotelModel.fromMap(entry.value);
    debugPrint(
      '${hotel.name} | ${hotel.location} | \$${hotel.price} | ${hotel.rating}',
    );
  }
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ),
  );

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
}

class UserSwitcher extends StatelessWidget {
  const UserSwitcher({super.key});

  String roleName(String role) {
    switch (role) {
      case 'admin':
        return 'Администратор';
      case 'manager':
        return 'Менеджер';
      case 'user':
        return 'Пользователь';
      default:
        return 'Неизвестная роль';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, auth, child) {
        final currentUser = auth.currentUser;
        final users = auth.users;

        if (users.isEmpty) {
          return const Text('Нет пользователей');
        }

        return Flexible(
            child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: currentUser?.id,
            isExpanded: true,
            hint: const Text('Выбрать пользователя'),
            items: users.map((user) {
              return DropdownMenuItem<String>(
                value: user.id,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      user.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      roleName(user.role),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
            onChanged: (userId) async {
              if (userId != null) {
                await context.read<AuthProvider>().switchUser(userId);
                await context.read<FavoriteProvider>().refresh();
              }
            },
          ),
        ));
      },
    );
  }
}

class FavoritesPage extends StatelessWidget {
  const FavoritesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, auth, child) {
        final user = auth.currentUser;

        if (user == null) {
          return Scaffold(
            backgroundColor: Color(0xFFF2F6F9),
            appBar: AppBar(
              title: Text('Избранное'),
              backgroundColor: Color(0xFFF2F6F9),
            ),
            body: Center(
              child: Text('Пользователь не выбран'),
            ),
          );
        }

        return Consumer<FavoriteProvider>(
          builder: (context, favorites, child) {
            final favList = favorites.getFavorites();

            if (favList.isEmpty) {
              return Scaffold(
                backgroundColor: const Color(0xFFF2F6F9),
                appBar: AppBar(
                  title: const Text('Избранное'),
                  backgroundColor: const Color(0xFFF2F6F9),
                ),
                body: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.favorite_border,
                        size: 65,
                        color: Colors.grey,
                      ),
                      SizedBox(height: 15),
                      Text(
                        'В избранном пока пусто',
                        style: TextStyle(
                          fontSize: 17,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            final hotels = favList
                .map((favorite) {
              final data = HiveService.hotels.get(
                favorite.hotelId,
              );

              if (data == null) return null;

              return HotelModel.fromMap(data as Map);
            })
                .whereType<HotelModel>()
                .toList();

            return Scaffold(
              backgroundColor: const Color(0xFFF2F6F9),
              appBar: AppBar(
                title: const Text('Избранное'),
                backgroundColor: const Color(0xFFF2F6F9),
              ),
              body: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: hotels.length,
                itemBuilder: (context, index) {
                  final hotel = hotels[index];

                  return Card(
                    margin: const EdgeInsets.only(bottom: 14),
                    color: Colors.white,
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(10),
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset(
                          hotel.imagePath,
                          width: 75,
                          height: 75,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return const SizedBox(
                              width: 75,
                              height: 75,
                              child: Icon(Icons.hotel),
                            );
                          },
                        ),
                      ),
                      title: Text(
                        hotel.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        '${hotel.location}\n'
                            '\$${hotel.price.toStringAsFixed(2)} / ночь',
                      ),
                      isThreeLine: true,
                      trailing: IconButton(
                        icon: const Icon(
                          Icons.favorite,
                          color: Colors.red,
                        ),
                        onPressed: () async {
                          await context
                              .read<FavoriteProvider>()
                              .removeFavorite(hotel.id);
                        },
                      ),
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }
}

class AdminPage extends StatelessWidget {
  const AdminPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<HotelProvider>(
      builder: (context, hotels, child) {
        final hotelList = hotels.hotels;

        return Scaffold(
          backgroundColor: const Color(0xFFF2F6F9),
          appBar: AppBar(
            title: const Text('Управление отелями'),
            backgroundColor: const Color(0xFFF2F6F9),
          ),
          floatingActionButton: FloatingActionButton(
            backgroundColor: const Color(0xFF34D6CE),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const HotelFormPage(),
                ),
              );
            },
            child: const Icon(Icons.add),
          ),
          body: hotelList.isEmpty
              ? const Center(
                  child: Text('Отели пока не добавлены'),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: hotelList.length,
                  itemBuilder: (context, index) {
                    final hotel = hotelList[index];

                    return Card(
                      color: Colors.white,
                      margin: const EdgeInsets.only(bottom: 14),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.asset(
                                hotel.imagePath,
                                width: 85,
                                height: 85,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    width: 85,
                                    height: 85,
                                    color: Colors.grey[200],
                                    child: const Icon(Icons.hotel),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    hotel.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    hotel.location,
                                    style: const TextStyle(
                                      color: Colors.grey,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    '\$${hotel.price.toStringAsFixed(2)} / ночь',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              children: [
                                IconButton(
                                  tooltip: 'Редактировать',
                                  icon: const Icon(
                                    Icons.edit,
                                    color: Colors.blue,
                                  ),
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => HotelFormPage(
                                          hotel: hotel,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                                IconButton(
                                  tooltip: 'Удалить',
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    color: Colors.red,
                                  ),
                                  onPressed: () async {
                                    final confirmed = await showDialog<bool>(
                                      context: context,
                                      builder: (dialogContext) {
                                        return AlertDialog(
                                          title: const Text('Удаление отеля'),
                                          content: Text(
                                            'Удалить "${hotel.name}"?',
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () {
                                                Navigator.pop(
                                                  dialogContext,
                                                  false,
                                                );
                                              },
                                              child: const Text('Отмена'),
                                            ),
                                            TextButton(
                                              onPressed: () {
                                                Navigator.pop(
                                                  dialogContext,
                                                  true,
                                                );
                                              },
                                              child: const Text(
                                                'Удалить',
                                                style: TextStyle(
                                                  color: Colors.red,
                                                ),
                                              ),
                                            ),
                                          ],
                                        );
                                      },
                                    );

                                    if (confirmed != true) return;

                                    try {
                                      await context
                                          .read<HotelProvider>()
                                          .deleteHotel(hotel.id);

                                      if (!context.mounted) return;

                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('Отель удалён'),
                                        ),
                                      );
                                    } catch (e) {
                                      if (!context.mounted) return;

                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(content: Text(e.toString())),
                                      );
                                    }
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}

class UsersPage extends StatelessWidget {
  const UsersPage({super.key});

  String roleName(String role) {
    switch (role) {
      case 'admin':
        return 'Администратор';
      case 'manager':
        return 'Менеджер';
      default:
        return 'Пользователь';
    }
  }

  Color roleColor(String role) {
    switch (role) {
      case 'admin':
        return Colors.red;
      case 'manager':
        return Colors.orange;
      default:
        return Colors.blue;
    }
  }

  Future<void> _deleteUser(
      BuildContext context,
      UserModel user,
      ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удаление пользователя'),
        content: Text('Удалить пользователя ${user.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Удалить',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await context.read<AuthProvider>().deleteUser(user.id);

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Пользователь удалён')),
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, auth, child) {
        if (!auth.canManageUsers) {
          return const Scaffold(
            body: Center(
              child: Text('У вас нет доступа к этой странице'),
            ),
          );
        }

        final users = auth.users;

        return Scaffold(
          backgroundColor: const Color(0xFFF2F6F9),
          appBar: AppBar(
            title: const Text('Управление пользователями'),
            backgroundColor: const Color(0xFFF2F6F9),
          ),
          body: users.isEmpty
              ? const Center(
                  child: Text('Пользователей пока нет'),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: users.length,
                  itemBuilder: (context, index) {
                    final user = users[index];
                    final isCurrentUser =
                        auth.currentUser?.id == user.id;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        leading: CircleAvatar(
                          backgroundColor: roleColor(user.role).withOpacity(0.15),
                          child: Icon(
                            Icons.person,
                            color: roleColor(user.role),
                          ),
                        ),
                        title: Text(
                          user.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Row(
                            children: [
                              Text(
                                roleName(user.role),
                                style: TextStyle(
                                  color: roleColor(user.role),
                                ),
                              ),
                              if (isCurrentUser) ...[
                                const SizedBox(width: 8),
                                const Text(
                                  '• Текущий',
                                  style: TextStyle(
                                    color: Colors.green,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'edit') {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => UserFormPage(user: user),
                                ),
                              );
                            } else if (value == 'delete') {
                              _deleteUser(context, user);
                            }
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(Icons.edit_outlined),
                                  SizedBox(width: 8),
                                  Text('Редактировать'),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.delete_outline,
                                    color: Colors.red,
                                  ),
                                  SizedBox(width: 8),
                                  Text('Удалить'),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
          floatingActionButton: FloatingActionButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const UserFormPage(),
                ),
              );
            },
            child: const Icon(Icons.person_add),
          ),
        );
      },
    );
  }
}
class UserFormPage extends StatefulWidget {
  final UserModel? user;

  const UserFormPage({
    super.key,
    this.user,
  });

  @override
  State<UserFormPage> createState() => _UserFormPageState();
}

class _UserFormPageState extends State<UserFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;

  String _selectedRole = 'user';
  bool _isSaving = false;

  bool get isEditing => widget.user != null;

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController(
      text: widget.user?.name ?? '',
    );

    _selectedRole = widget.user?.role ?? 'user';
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _saveUser() async {
    if (!_formKey.currentState!.validate()) return;

    if (!context.read<AuthProvider>().canManageUsers) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final user = UserModel(
        id: widget.user?.id ?? context.read<AuthProvider>().generateUserId(),
        name: _nameController.text.trim(),
        role: _selectedRole,
      );

      if (isEditing) {
        await context.read<AuthProvider>().updateUser(user);
      } else {
        await context.read<AuthProvider>().addUser(user);
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isEditing
                ? 'Пользователь обновлён'
                : 'Пользователь добавлен',
          ),
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!context.read<AuthProvider>().canManageUsers) {
      return const Scaffold(
        body: Center(
          child: Text('У вас нет доступа к этой странице'),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF2F6F9),
      appBar: AppBar(
        title: Text(
          isEditing
              ? 'Редактирование пользователя'
              : 'Новый пользователь',
        ),
        backgroundColor: const Color(0xFFF2F6F9),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Имя пользователя',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(
                  hintText: 'Введите имя',
                  prefixIcon: const Icon(Icons.person_outline),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Введите имя пользователя';
                  }

                  if (value.trim().length < 2) {
                    return 'Имя должно содержать минимум 2 символа';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 24),

              const Text(
                'Роль пользователя',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 8),

              DropdownButtonFormField<String>(
                value: _selectedRole,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.white,
                  prefixIcon: const Icon(Icons.admin_panel_settings),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'user',
                    child: Text('Пользователь'),
                  ),
                  DropdownMenuItem(
                    value: 'manager',
                    child: Text('Менеджер'),
                  ),
                  DropdownMenuItem(
                    value: 'admin',
                    child: Text('Администратор'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _selectedRole = value;
                    });
                  }
                },
              ),

              const SizedBox(height: 32),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _saveUser,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isSaving
                      ? const CircularProgressIndicator(
                    color: Colors.white,
                  )
                      : Text(
                    isEditing
                        ? 'Сохранить изменения'
                        : 'Добавить пользователя',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
class HotelFormPage extends StatefulWidget {
  final HotelModel? hotel;

  const HotelFormPage({
    super.key,
    this.hotel,
  });

  @override
  State<HotelFormPage> createState() => _HotelFormPageState();
}

class _HotelFormPageState extends State<HotelFormPage> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _locationController;
  late final TextEditingController _priceController;
  late final TextEditingController _ratingController;
  late final TextEditingController _reviewsController;
  late final TextEditingController _imageController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _categoryController;
  late final TextEditingController _amenitiesController;

  bool get isEditing => widget.hotel != null;

  @override
  void initState() {
    super.initState();

    final hotel = widget.hotel;

    _nameController = TextEditingController(text: hotel?.name ?? '');
    _locationController = TextEditingController(text: hotel?.location ?? '');
    _priceController = TextEditingController(
      text: hotel?.price.toString() ?? '',
    );
    _ratingController = TextEditingController(
      text: hotel?.rating.toString() ?? '0',
    );
    _reviewsController = TextEditingController(
      text: hotel?.reviewsCount.toString() ?? '0',
    );
    _imageController = TextEditingController(
      text: hotel?.imagePath ?? '',
    );
    _descriptionController = TextEditingController(
      text: hotel?.description ?? '',
    );
    _categoryController = TextEditingController(
      text: hotel?.category ?? '',
    );
    _amenitiesController = TextEditingController(
      text: hotel?.amenities.join(', ') ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _locationController.dispose();
    _priceController.dispose();
    _ratingController.dispose();
    _reviewsController.dispose();
    _imageController.dispose();
    _descriptionController.dispose();
    _categoryController.dispose();
    _amenitiesController.dispose();

    super.dispose();
  }

  String? _requiredValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Обязательное поле';
    }

    return null;
  }

  String? _numberValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Введите число';
    }

    final number = double.tryParse(value.replaceAll(',', '.'));

    if (number == null || !number.isFinite) {
      return 'Некорректное число';
    }

    return null;
  }

  String? _ratingValidator(String? value) {
    final error = _numberValidator(value);

    if (error != null) return error;

    final rating = double.parse(value!.replaceAll(',', '.'));

    if (rating < 0 || rating > 5) {
      return 'Рейтинг должен быть от 0 до 5';
    }

    return null;
  }

  String? _reviewsValidator(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Введите количество отзывов';
    }

    final reviews = int.tryParse(value);

    if (reviews == null || reviews < 0) {
      return 'Введите целое неотрицательное число';
    }

    return null;
  }

  Widget _buildField({
    required String label,
    required TextEditingController controller,
    String? Function(String?)? validator,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        validator: validator,
        maxLines: maxLines,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Future<void> _saveHotel() async {
    if (!_formKey.currentState!.validate()) return;

    final oldHotel = widget.hotel;

    final hotel = HotelModel(
      id: oldHotel?.id ?? context.read<HotelProvider>().generateHotelId(),
      name: _nameController.text.trim(),
      location: _locationController.text.trim(),
      price: double.parse(
        _priceController.text.replaceAll(',', '.'),
      ),
      rating: double.parse(
        _ratingController.text.replaceAll(',', '.'),
      ),
      reviewsCount: int.parse(_reviewsController.text),
      imagePath: _imageController.text.trim(),
      description: _descriptionController.text.trim(),
      category: _categoryController.text.trim(),
      amenities: _amenitiesController.text
          .split(',')
          .map((value) => value.trim())
          .where((value) => value.isNotEmpty)
          .toList(),
    );

    try {
      if (isEditing) {
        await context.read<HotelProvider>().updateHotel(hotel);
      } else {
        await context.read<HotelProvider>().addHotel(hotel);
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isEditing ? 'Изменения сохранены' : 'Отель добавлен',
          ),
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F6F9),
      appBar: AppBar(
        title: Text(
          isEditing ? 'Редактирование отеля' : 'Новый отель',
        ),
        backgroundColor: const Color(0xFFF2F6F9),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _buildField(
              label: 'Название отеля',
              controller: _nameController,
              validator: _requiredValidator,
            ),
            _buildField(
              label: 'Расположение',
              controller: _locationController,
              validator: _requiredValidator,
            ),
            _buildField(
              label: 'Цена за ночь',
              controller: _priceController,
              validator: _numberValidator,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
            _buildField(
              label: 'Рейтинг (0–5)',
              controller: _ratingController,
              validator: _ratingValidator,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
            _buildField(
              label: 'Количество отзывов',
              controller: _reviewsController,
              validator: _reviewsValidator,
              keyboardType: TextInputType.number,
            ),
            _buildField(
              label: 'Путь к изображению',
              controller: _imageController,
              validator: _requiredValidator,
            ),
            _buildField(
              label: 'Описание',
              controller: _descriptionController,
              validator: _requiredValidator,
              maxLines: 4,
            ),
            _buildField(
              label: 'Категория',
              controller: _categoryController,
              validator: _requiredValidator,
            ),
            _buildField(
              label: 'Удобства через запятую',
              controller: _amenitiesController,
              maxLines: 2,
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _saveHotel,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF34D6CE),
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  isEditing ? 'Сохранить изменения' : 'Добавить отель',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
class EncryptionDemoPage extends StatefulWidget {
  const EncryptionDemoPage({super.key});

  @override
  State<EncryptionDemoPage> createState() => _EncryptionDemoPageState();
}

class _EncryptionDemoPageState extends State<EncryptionDemoPage> {
  bool _isRunning = false;
  EncryptionCheckResult? _result;

  Future<void> _runEncryptionTest() async {
    setState(() {
      _isRunning = true;
      _result = null;
    });

    try {
      final result =
      await HiveService.demonstrateWrongEncryptionKey();

      if (!mounted) return;

      setState(() {
        _result = result;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _result = EncryptionCheckResult(
          [
            EncryptionCheckStep('Ошибка', e.toString(), false),
          ],
          false,
        );
      });
    } finally {
      if (mounted) {
        setState(() {
          _isRunning = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!context.read<AuthProvider>().canManageUsers) {
      return const Scaffold(
        body: Center(
          child: Text('Только для администратора'),
        ),
      );
    }

    final result = _result;

    return Scaffold(
      backgroundColor: const Color(0xFFF2F6F9),
      appBar: AppBar(
        title: const Text('Шифрование'),
        backgroundColor: const Color(0xFFF2F6F9),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ElevatedButton.icon(
            onPressed: _isRunning ? null : _runEncryptionTest,
            icon: const Icon(Icons.lock_outline),
            label: const Text('Проверить'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E2022),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.all(14),
            ),
          ),
          const SizedBox(height: 12),
          if (_isRunning)
            const Center(child: CircularProgressIndicator())
          else if (result != null)
            ...result.steps.map(
              (step) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  step.ok ? Icons.check : Icons.close,
                  color: step.ok ? Colors.green : Colors.red,
                ),
                title: Text(step.title),
                subtitle: Text(step.detail),
              ),
            ),
        ],
      ),
    );
  }
}

class CompactionPage extends StatefulWidget {
  const CompactionPage({super.key});

  @override
  State<CompactionPage> createState() => _CompactionPageState();
}

class _CompactionPageState extends State<CompactionPage> {
  bool _isRunning = false;
  String _result = 'Операция ещё не выполнялась';

  Future<void> _compactBoxes() async {
    setState(() {
      _isRunning = true;
      _result = 'Выполняется компактизация...';
    });

    try {
      await HiveService.compactAllBoxes();

      if (!mounted) return;

      setState(() {
        _result = 'Компактизация всех Box успешно завершена.';
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _result = 'Ошибка компактизации: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isRunning = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!context.read<AuthProvider>().canManageUsers) {
      return const Scaffold(
        body: Center(
          child: Text('Доступ разрешён только администратору'),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF2F6F9),
      appBar: AppBar(
        title: const Text('Сжатие хранилища'),
        backgroundColor: const Color(0xFFF2F6F9),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Обслуживание хранилища',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _isRunning ? null : _compactBoxes,
              icon: const Icon(Icons.cleaning_services_outlined),
              label: const Text('Выполнить compact()'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E2022),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.all(16),
              ),
            ),
            const SizedBox(height: 30),
            const Text(
              'Результат операции',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  if (_isRunning)
                    const Padding(
                      padding: EdgeInsets.only(right: 12),
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      ),
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.only(right: 12),
                      child: Icon(
                        Icons.info_outline,
                        color: Colors.blue,
                      ),
                    ),
                  Expanded(
                    child: Text(
                      _result,
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}









class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(debugShowCheckedModeBanner: false, home: Page1());
  }
}

class Categories extends StatelessWidget {
  static const Map<String, Color> checkedColorScheme = {
    "font": Colors.white,
    "bgColor": Color(0xFF1F2427),
  };

  static const Map<String, Color> uncheckedColorScheme = {
    "font": Colors.black,
    "bgColor": Colors.white,
  };

  final bool checked;
  final String text;
  final String num;

  const Categories({
    super.key,
    required this.checked,
    required this.text,
    required this.num,
  });

  @override
  Widget build(BuildContext context) {
    final Color fontColor =
        (checked ? checkedColorScheme["font"] : uncheckedColorScheme["font"]) ??
        Colors.black;

    final Color bgColor =
        (checked
            ? checkedColorScheme["bgColor"]
            : uncheckedColorScheme["bgColor"]) ??
        Colors.white;

    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 29),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text, style: TextStyle(color: fontColor, fontSize: 19)),
            const SizedBox(width: 10),
            Text(
              num,
              style: TextStyle(color: fontColor.withOpacity(0.6), fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}


class Carousel extends StatefulWidget {
  const Carousel({super.key});

  @override
  State<Carousel> createState() => _CarouselState();
}

class _CarouselState extends State<Carousel> {
  final PageController _pageController =
  PageController(viewportFraction: 0.88);

  int currentIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<HotelProvider>(
      builder: (context, hotelProvider, child) {
        final hotels = hotelProvider.hotels;

        if (hotels.isEmpty) {
          return const SizedBox(
            height: 440,
            child: Center(
              child: Text('Отели пока не добавлены'),
            ),
          );
        }

        final safeIndex = currentIndex >= hotels.length
            ? hotels.length - 1
            : currentIndex;

        if (safeIndex != currentIndex) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;

            setState(() {
              currentIndex = safeIndex;
            });

            if (_pageController.hasClients) {
              _pageController.jumpToPage(safeIndex);
            }
          });
        }

        return SizedBox(
          height: 440,
          child: PageView.builder(
            controller: _pageController,
            itemCount: hotels.length,
            onPageChanged: (index) {
              setState(() {
                currentIndex = index;
              });
            },
            itemBuilder: (context, index) {
              final hotel = hotels[index];

              final String hotelId = hotel.id;
              final String name = hotel.name;
              final String location = hotel.location;
              final double rating = hotel.rating;
              final double price = hotel.price;
              final String image = hotel.imagePath;

              return GestureDetector(
                onTap: () async {
                  final result = await Navigator.push<int>(
                    context,
                    MaterialPageRoute(
                      builder: (context) => Page2(
                        hotel: hotel,
                        selectedIndex: index,
                      ),
                    ),
                  );

                  if (!mounted) return;

                  if (result != null &&
                      result >= 0 &&
                      result < hotels.length) {
                    setState(() {
                      currentIndex = result;
                    });

                    _pageController.animateToPage(
                      result,
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeInOut,
                    );

                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Получен результат из Page2: '
                              'индекс = $result, '
                              'отель = ${hotels[result].name}',
                        ),
                        duration: const Duration(seconds: 3),
                      ),
                    );
                  }
                },
                child: Container(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 25,
                  ),
                  child: Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      Positioned(
                        top: 165,
                        child: Container(
                          width: 280,
                          height: 270,
                          decoration: BoxDecoration(
                            color: Colors.grey[400],
                            borderRadius: BorderRadius.circular(32),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 90,
                        child: Container(
                          width: 325,
                          height: 320,
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(32),
                          ),
                        ),
                      ),
                      Container(
                        width: double.infinity,
                        height: 380,
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(32),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.06),
                              blurRadius: 12,
                              spreadRadius: 2,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(28),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.asset(
                                image,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    color: Colors.grey[300],
                                    child: const Icon(
                                      Icons.hotel,
                                      size: 60,
                                    ),
                                  );
                                },
                              ),
                              Positioned(
                                top: 16,
                                right: 16,
                                child: Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.95),
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.18),
                                        blurRadius: 10,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Consumer<AuthProvider>(
                                    builder: (context, auth, child) {
                                      final user = auth.currentUser;
                                      return Consumer<FavoriteProvider>(
                                        builder: (context, favorites, child) {
                                          final isFavorite = user != null &&
                                              favorites.isFavorite(hotelId);

                                          return IconButton(
                                            onPressed: () async {
                                              await context
                                                  .read<FavoriteProvider>()
                                                  .toggleFavorite(hotelId);
                                            },
                                            icon: Icon(
                                              isFavorite
                                                  ? Icons.favorite
                                                  : Icons.favorite_border,
                                              color: isFavorite
                                                  ? Colors.pinkAccent
                                                  : Colors.grey,
                                              size: 27,
                                            ),
                                          );
                                        },
                                      );
                                    },
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 12,
                                right: 12,
                                bottom: 12,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(22),
                                  child: BackdropFilter(
                                    filter: ImageFilter.blur(
                                      sigmaX: 12,
                                      sigmaY: 12,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 18,
                                        vertical: 16,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withOpacity(0.48),
                                        borderRadius: BorderRadius.circular(22),
                                        border: Border.all(
                                          color: Colors.white.withOpacity(0.15),
                                          width: 1,
                                        ),
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                        CrossAxisAlignment.end,
                                        children: [
                                          Expanded(
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  name,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 20,
                                                    fontWeight: FontWeight.w700,
                                                    height: 1.2,
                                                  ),
                                                ),
                                                const SizedBox(height: 10),
                                                Row(
                                                  children: [
                                                    const Icon(
                                                      Icons.location_on,
                                                      color: Colors.white70,
                                                      size: 17,
                                                    ),
                                                    const SizedBox(width: 5),
                                                    Flexible(
                                                      child: Text(
                                                        location,
                                                        style: const TextStyle(
                                                          color: Colors.white70,
                                                          fontSize: 13,
                                                          fontWeight:
                                                          FontWeight.w500,
                                                          height: 1.3,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                rating.toString(),
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              const Icon(
                                                Icons.star,
                                                color: Colors.amber,
                                                size: 19,
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
class BottomMenu extends StatelessWidget {
  const BottomMenu({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Container(
        height: 90,
        width: 330,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFEFEFEF),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Container(
              width: 74,
              height: 74,
              decoration: BoxDecoration(
                color: const Color(0xFF1F2427),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(Icons.search, color: Colors.white, size: 34),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Icon(
                Icons.notifications_none_rounded,
                color: Colors.black87,
                size: 34,
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Icon(
                Icons.favorite_border_rounded,
                color: Colors.black87,
                size: 34,
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Icon(
                Icons.calendar_today_rounded,
                color: Colors.black87,
                size: 32,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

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
                  constraints: const BoxConstraints(
                    minWidth: 16,
                    minHeight: 16,
                  ),
                  child: Text(
                    count.toString(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class Page2 extends StatelessWidget {
  final HotelModel hotel;
  final int selectedIndex;

  const Page2({
    super.key,
    required this.hotel,
    required this.selectedIndex,
  });

  @override
  Widget build(BuildContext context) {
    final double topPadding = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: const Color(0xFFF2F6F9),
      body: Stack(
        children: [
          SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 180),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HotelHeaderCard(
                  topPadding: topPadding,
                  image: hotel.imagePath,
                  price: hotel.price,
                  selectedIndex: selectedIndex,
                ),
                const SizedBox(height: 14),
                const PageIndicators(),
                const SizedBox(height: 36),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      HotelTitleSection(
                        name: hotel.name,
                        location: hotel.location,
                        rating: hotel.rating,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(
                            Icons.reviews_outlined,
                            size: 18,
                            color: Colors.grey,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${hotel.reviewsCount} отзывов',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(width: 16),
                          if (hotel.category.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.blue.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                hotel.category,
                                style: const TextStyle(
                                  color: Colors.blue,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 38),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Удобства',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (hotel.amenities.isEmpty)
                        const Text(
                          'Информация об удобствах пока не добавлена.',
                          style: TextStyle(
                            color: Colors.grey,
                            fontSize: 14,
                          ),
                        )
                      else
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: hotel.amenities.map((amenity) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                amenity,
                                style: const TextStyle(fontSize: 14),
                              ),
                            );
                          }).toList(),
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 38),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Об отеле',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        hotel.description.isNotEmpty
                            ? hotel.description
                            : 'Описание отеля пока не добавлено.',
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.6,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                GallerySection(image: hotel.imagePath),
              ],
            ),
          ),

          Align(
            alignment: Alignment.bottomCenter,
            child: BottomBookingBar(
              hotelId: hotel.id,
              hotelName: hotel.name,
              price: hotel.price,
            ),
          ),
        ],
      ),
    );
  }
}
class HotelHeaderCard extends StatelessWidget {
  final double topPadding;
  final String image;
  final double price;
  final int selectedIndex;

  const HotelHeaderCard({
    super.key,
    required this.topPadding,
    required this.image,
    required this.price,
    required this.selectedIndex,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.only(
        bottomLeft: Radius.circular(32),
        bottomRight: Radius.circular(32),
      ),
      child: Stack(
        children: [
          SizedBox(
            width: double.infinity,
            height: 320 + topPadding,
            child: Image.asset(
              image,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  color: Colors.grey[300],
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.hotel,
                    size: 60,
                    color: Colors.grey,
                  ),
                );
              },
            ),
          ),
          Positioned(
            top: topPadding + 16,
            left: 20,
            right: 20,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildCircleButton(
                  icon: Icons.chevron_left,
                  onTap: () => Navigator.pop(context, selectedIndex),
                ),
                _buildCircleButton(
                  icon: Icons.favorite,
                  iconColor: const Color(0xFFFF2D55),
                  onTap: () {},
                ),
              ],
            ),
          ),
          Positioned(
            bottom: 36,
            right: 0,
            child: ClipRRect(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                bottomLeft: Radius.circular(18),
              ),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  color: Colors.black.withOpacity(0.35),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('🔥', style: TextStyle(fontSize: 18)),
                          const SizedBox(width: 8),
                          Text(
                            '\$${price.toStringAsFixed(2)}/',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              height: 1.1,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      const Padding(
                        padding: EdgeInsets.only(left: 28),
                        child: Text(
                          'night',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCircleButton({
    required IconData icon,
    Color iconColor = Colors.black,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, color: iconColor, size: 24),
      ),
    );
  }
}

class HotelTitleSection extends StatelessWidget {
  final String name;
  final String location;
  final double rating;

  const HotelTitleSection({
    super.key,
    required this.name,
    required this.location,
    required this.rating,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
            color: Colors.black,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Icon(Icons.location_on, size: 20, color: Colors.grey),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                location,
                style: const TextStyle(color: Colors.grey, fontSize: 15),
              ),
            ),
            Text(
              rating.toString(),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.star, size: 20, color: Colors.amber),
          ],
        ),
      ],
    );
  }
}

class PageIndicators extends StatelessWidget {
  const PageIndicators({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildDot(10, Colors.black),
        const SizedBox(width: 19),
        _buildDot(6, Colors.grey),
        const SizedBox(width: 19),
        _buildDot(6, Colors.grey),
        const SizedBox(width: 19),
        _buildDot(6, Colors.grey),
        const SizedBox(width: 19),
        _buildDot(6, Colors.grey),
        const SizedBox(width: 19),
        _buildDot(6, Colors.grey),
      ],
    );
  }

  Widget _buildDot(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class AmenitiesSection extends StatelessWidget {
  const AmenitiesSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Amenities',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Row(
            children: const [
              Expanded(
                flex: 3,
                child: AmenityChip(icon: Icons.wifi, label: 'Wi-Fi'),
              ),
              SizedBox(width: 12),
              Expanded(
                flex: 4,
                child: AmenityChip(icon: Icons.air, label: 'Air conditioning'),
              ),
              SizedBox(width: 12),
              Expanded(flex: 2, child: AmenityChip(label: '+3')),
            ],
          ),
        ],
      ),
    );
  }
}

class AmenityChip extends StatelessWidget {
  final IconData? icon;
  final String label;

  const AmenityChip({super.key, this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFEBEFF3),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 20, color: Colors.black87),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AboutSection extends StatelessWidget {
  const AboutSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Text(
            'About',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 14),
          Text(
            'This is a perfect place to stay when you\'re at Siargao. Comes with parking lot & every tricycle driver knows the place.',
            style: TextStyle(
              color: Color(0xFF6E7985),
              fontSize: 15.5,
              height: 1.6,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}

class GallerySection extends StatelessWidget {
  final String image;

  const GallerySection({super.key, required this.image});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 85,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: 4,
        itemBuilder: (context, index) {
          return Container(
            width: 100,
            margin: const EdgeInsets.only(right: 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.asset(
                image,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: Colors.grey[300],
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.hotel,
                      size: 28,
                      color: Colors.grey,
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

class BottomBookingBar extends StatelessWidget {
  final String hotelId;
  final String hotelName;
  final double price;

  const BottomBookingBar({
    super.key,
    required this.hotelId,
    required this.hotelName,
    required this.price,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withOpacity(0.05),
                Colors.white.withOpacity(0.25),
                Colors.white.withOpacity(0.40),
              ],
            ),
            border: Border(
              top: BorderSide(
                color: Colors.white.withOpacity(0.3),
                width: 0.8,
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (context) => BookingPage(
                        hotelId: hotelId,
                        hotelName: hotelName,
                        price: price,
                      ),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1E2022),
                  elevation: 0,
                  splashFactory: NoSplash.splashFactory,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                child: const Text(
                  'Book',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
class BookingPage extends StatefulWidget {
  final String hotelId;
  final String hotelName;
  final double price;

  const BookingPage({
    super.key,
    required this.hotelId,
    required this.hotelName,
    required this.price,
  });

  @override
  State<BookingPage> createState() => _BookingPageState();
}
class BookingsPage extends StatelessWidget {
  const BookingsPage({super.key});

  String _statusName(String status) {
    switch (status) {
      case 'created':
        return 'Создано';
      case 'confirmed':
        return 'Подтверждено';
      case 'cancelled':
        return 'Отменено';
      default:
        return 'Неизвестно';
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'created':
        return Colors.orange;
      case 'confirmed':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year;

    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');

    return '$day.$month.$year в $hour:$minute';
  }

  Future<void> _cancelBooking(
      BuildContext context,
      BookingModel booking,
      ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Отмена бронирования'),
        content: Text(
          'Вы действительно хотите отменить бронирование '
              'отеля ${booking.hotelName}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Назад'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Отменить',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await context.read<BookingProvider>().updateStatus(
        booking.id,
        'cancelled',
      );

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Бронирование отменено'),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F6F9),
      appBar: AppBar(
        title: const Text('Мои бронирования'),
        backgroundColor: const Color(0xFFF2F6F9),
      ),
      body: Consumer<AuthProvider>(
        builder: (context, auth, child) {
          final user = auth.currentUser;
          if (user == null) {
            return const Center(
              child: Text('Выберите пользователя'),
            );
          }

          return Consumer<BookingProvider>(
            builder: (context, bookingsProvider, child) {
              final bookings = bookingsProvider.bookings;

              if (bookings.isEmpty) {
                return const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.calendar_month_outlined,
                        size: 64,
                        color: Colors.grey,
                      ),
                      SizedBox(height: 16),
                      Text(
                        'У вас пока нет бронирований',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: bookings.length,
                itemBuilder: (context, index) {
                  final booking = bookings[index];

                  final isActive =
                      booking.status != 'cancelled';

                  return Card(
                    margin: const EdgeInsets.only(bottom: 14),
                    color: Colors.white,
                    elevation: 1,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.hotel_outlined,
                                size: 24,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  booking.hotelName,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 18),

                          Text(
                            'Цена за ночь: '
                                '\$${booking.price.toStringAsFixed(2)}',
                            style: const TextStyle(fontSize: 15),
                          ),

                          const SizedBox(height: 10),

                          Text(
                            'Дата: ${_formatDate(booking.createdAt)}',
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.grey,
                            ),
                          ),

                          const SizedBox(height: 16),

                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: _statusColor(booking.status)
                                      .withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  _statusName(booking.status),
                                  style: TextStyle(
                                    color: _statusColor(booking.status),
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ),

                              const Spacer(),

                              if (isActive)
                                TextButton.icon(
                                  onPressed: () {
                                    _cancelBooking(context, booking);
                                  },
                                  icon: const Icon(
                                    Icons.close,
                                    color: Colors.red,
                                    size: 18,
                                  ),
                                  label: const Text(
                                    'Отменить',
                                    style: TextStyle(color: Colors.red),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
class _BookingPageState extends State<BookingPage> {
  bool _isSaving = false;

  Future<void> _confirmBooking() async {
    if (_isSaving) return;

    setState(() {
      _isSaving = true;
    });

    try {
      await context.read<BookingProvider>().addBooking(
        hotelId: widget.hotelId,
        hotelName: widget.hotelName,
        price: widget.price,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Бронирование успешно сохранено'),
        ),
      );

      Navigator.popUntil(context, (route) => route.isFirst);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Ошибка бронирования: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F6F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF2F6F9),
        elevation: 0,
        title: const Text(
          'Booking',
          style: TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
          ),
        ),
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 20),
            const Text(
              'Your reservation',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 25),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Hotel',
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.hotelName,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Price per night',
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '\$${widget.price.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _confirmBooking,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1E2022),
                  disabledBackgroundColor: Colors.grey,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                child: _isSaving
                    ? const CircularProgressIndicator(
                  color: Colors.white,
                )
                    : const Text(
                  'Confirm booking and go home',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 15),
          ],
        ),
      ),
    );
  }
}
class Page1 extends StatelessWidget {
  const Page1({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F6F9),
      appBar: AppBar(
        toolbarHeight: 80,
        backgroundColor: const Color(0xFFF2F6F9),
        title: Row(
          children: [
            Text.rich(
              TextSpan(
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
                children: [
                  const TextSpan(text: "Find "),
                  TextSpan(
                    text: "the best",
                    style: const TextStyle(backgroundColor: Color(0xFF34D6CE)),
                  ),
                  const TextSpan(text: "\nfor your holiday"),
                ],
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.only(right: 12, top: 15),
              child: Image.asset("assets/search.png", scale: 3, height: 29),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Инструменты устройства',
            icon: const Icon(Icons.devices_other_rounded),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (context) => const DeviceToolsPage(),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Избранное',
            icon: const FavoriteCountBadge(),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (context) => const FavoritesPage(),
                ),
              );
            },
          ),
          Consumer<AuthProvider>(
            builder: (context, auth, child) {
              if (auth.currentUser == null || !auth.canManageHotels) {
                return const SizedBox.shrink();
              }

              return IconButton(
                tooltip: 'Управление отелями',
                icon: const Icon(Icons.admin_panel_settings),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (context) => const AdminPage(),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),


      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(
                  left: 20,
                  right: 10,
                  top: 6,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.account_circle_outlined,
                      size: 25,
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'Текущий',
                      style: TextStyle(fontSize: 14),
                    ),
                    const SizedBox(width: 8),
                    const UserSwitcher(),
                    PopupMenuButton<String>(
                      tooltip: 'Меню пользователя',
                      icon: const Icon(Icons.more_vert),
                      onSelected: (value) {
                        if (value == 'users') {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const UsersPage(),
                            ),
                          );
                        } else if (value == 'bookings') {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const BookingsPage(),
                            ),
                          );
                        }
                      },
                      itemBuilder: (context) => [
                        if (context.read<AuthProvider>().canManageUsers)
                          const PopupMenuItem<String>(
                            value: 'users',
                            child: Row(
                              children: [
                                Icon(Icons.manage_accounts),
                                SizedBox(width: 12),
                                Text('Управление пользователями'),
                              ],
                            ),
                          ),
                        const PopupMenuItem<String>(
                          value: 'bookings',
                          child: Row(
                            children: [
                              Icon(Icons.calendar_month),
                              SizedBox(width: 12),
                              Text('Мои бронирования'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: SizedBox(
                  height: 60,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(left: 20),
                    children: const [
                      Categories(text: "All", num: "123", checked: false),
                      Categories(text: "Hotels", num: "24", checked: true),
                      Categories(text: "Apartaments", num: "99", checked: false),
                    ],
                  ),
                ),
              ),

              Row(
                children: const [
                  Padding(
                    padding: EdgeInsets.only(left: 20, top: 14),
                    child: Text(
                      "Popular hotels",
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Spacer(),
                  Padding(
                    padding: EdgeInsets.only(right: 20, top: 14),
                    child: Text(
                      "See all  〉",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),

              const Carousel(),

              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Colors.black,
                      shape: BoxShape.circle,
                    ),
                  ),
                  ...List.generate(
                    5,
                        (index) => Container(
                      margin: const EdgeInsets.symmetric(horizontal: 9),
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ),

              const BottomMenu(),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const WifiSSIDIndicator(),
    );
  }
}

class DeviceToolsPage extends StatefulWidget {
  const DeviceToolsPage({super.key});

  @override
  State<DeviceToolsPage> createState() => _DeviceToolsPageState();
}

class _DeviceToolsPageState extends State<DeviceToolsPage> {
  static const _deviceActions = MethodChannel('device_actions');
  static const _batteryChannel = MethodChannel('battery_channel');

  final _latitudeController = TextEditingController(text: '37.4219983');
  final _longitudeController = TextEditingController(text: '-122.084');
  Uint8List? _photoBytes;
  String _batteryLevel = 'Загрузка...';
  bool _isLoadingBattery = false;

  @override
  void initState() {
    super.initState();
    _loadBatteryLevel();
  }

  @override
  void dispose() {
    _latitudeController.dispose();
    _longitudeController.dispose();
    super.dispose();
  }

  Future<void> _loadBatteryLevel() async {
    if (_isLoadingBattery) return;

    setState(() {
      _isLoadingBattery = true;
    });

    try {
      final level = await _batteryChannel.invokeMethod<int>('getBatteryLevel');
      if (!mounted) return;
      setState(() {
        _batteryLevel = level == null ? 'Недоступно' : '$level%';
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _batteryLevel = error.message ?? 'Ошибка получения заряда';
      });
    } on MissingPluginException {
      if (!mounted) return;
      setState(() {
        _batteryLevel = 'Канал батареи недоступен';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingBattery = false;
        });
      }
    }
  }

  Future<void> _openMap() async {
    final latitude = double.tryParse(_latitudeController.text.trim());
    final longitude = double.tryParse(_longitudeController.text.trim());

    if (latitude == null ||
        longitude == null ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      _showMessage('Введите корректные координаты широты и долготы');
      return;
    }

    try {
      await _deviceActions.invokeMethod<void>('openMap', {
        'latitude': latitude,
        'longitude': longitude,
      });
    } on PlatformException catch (error) {
      _showMessage(error.message ?? 'Не удалось открыть карту');
    } on MissingPluginException {
      _showMessage('Канал открытия карт недоступен');
    }
  }

  Future<void> _capturePhoto() async {
    try {
      final photo = await _deviceActions.invokeMethod<Uint8List>(
        'capturePhoto',
      );
      if (!mounted || photo == null) return;
      setState(() {
        _photoBytes = photo;
      });
    } on PlatformException catch (error) {
      _showMessage(error.message ?? 'Не удалось открыть камеру');
    } on MissingPluginException {
      _showMessage('Канал камеры недоступен');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final platformName = switch (Theme.of(context).platform) {
      TargetPlatform.android => 'Android',
      TargetPlatform.iOS => 'iOS',
      _ => 'устройство',
    };

    return Scaffold(
      backgroundColor: const Color(0xFFF2F6F9),
      appBar: AppBar(
        title: const Text('Инструменты устройства'),
        backgroundColor: const Color(0xFFF2F6F9),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Открыть карту',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _latitudeController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Широта',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _longitudeController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Долгота',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _openMap,
                        icon: const Icon(Icons.map_outlined),
                        label: const Text('Открыть в приложении карт'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.battery_charging_full),
                  title: Text('Заряд батареи ($platformName)'),
                  subtitle: Text(_batteryLevel),
                  trailing: IconButton(
                    tooltip: 'Обновить заряд',
                    onPressed: _isLoadingBattery ? null : _loadBatteryLevel,
                    icon: _isLoadingBattery
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Фотография с камеры',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _capturePhoto,
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: const Text('Сделать фото'),
                      ),
                      if (_photoBytes case final bytes?) ...[
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(
                            bytes,
                            height: 240,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Хранилище Hive',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.lock_outline),
                        title: const Text(
                          'Проверка шифрования (неверный ключ)',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const EncryptionDemoPage(),
                            ),
                          );
                        },
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.cleaning_services_outlined),
                        title: const Text('Сжатие Box (compact)'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const CompactionPage(),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class WifiSSIDIndicator extends StatefulWidget {
  const WifiSSIDIndicator({super.key});

  @override
  State<WifiSSIDIndicator> createState() => _WifiSSIDIndicatorState();
}

class _WifiSSIDIndicatorState extends State<WifiSSIDIndicator>
    with WidgetsBindingObserver {
  static const platform = MethodChannel('wifi_channel');

  String wifiSSID = 'Получение Wi-Fi...';
  bool isLoading = false;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);
    getWifiSSID();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      getWifiSSID();
    }
  }

  Future<void> getWifiSSID() async {
    if (isLoading) return;

    setState(() {
      isLoading = true;
    });

    try {
      final String result = await platform.invokeMethod('getWifiSSID');

      if (!mounted) return;

      setState(() {
        wifiSSID = result;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;

      setState(() {
        wifiSSID = e.message ?? 'Ошибка получения Wi-Fi';
      });
    } on MissingPluginException {
      if (!mounted) return;

      setState(() {
        wifiSSID = 'Method Channel недоступен';
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFF202B38),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.12),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            const Icon(Icons.wifi, color: Colors.white, size: 24),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Подключённая Wi-Fi сеть',
                    style: TextStyle(color: Colors.white70, fontSize: 11),
                  ),

                  const SizedBox(height: 3),

                  Text(
                    wifiSSID,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),

            IconButton(
              onPressed: isLoading ? null : getWifiSSID,
              icon: isLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.refresh, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}
