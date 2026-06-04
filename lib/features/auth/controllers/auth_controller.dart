import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_colors.dart';

class AuthController extends GetxController {
  final ApiService _apiService = ApiService();
  final StorageService _storage = Get.find<StorageService>();

  final usernameController = TextEditingController();
  final passwordController = TextEditingController();
  final isLoading = false.obs;
  final obscurePassword = true.obs;

  void togglePasswordVisibility() {
    obscurePassword.value = !obscurePassword.value;
  }

  Future<void> login() async {
    final username = usernameController.text.trim();
    final password = passwordController.text.trim();

    if (username.isEmpty || password.isEmpty) {
      Fluttertoast.showToast(
        msg: 'Please enter username and password',
        backgroundColor: AppColors.error,
        textColor: Colors.white,
      );
      return;
    }

    isLoading.value = true;
    try {
      final response = await _apiService.login(username, password);

      await _storage.saveAuthData(
        username: username,
        userId: int.tryParse(response['user_id']?.toString() ?? '0') ?? 0,
        accessToken: response['token']?.toString() ?? '',
        refreshToken: response['refresh_token']?.toString() ?? '',
        expiresIn:
            int.tryParse(response['expires_in']?.toString() ?? '') ?? 900,
      );

      Fluttertoast.showToast(
        msg: 'Login successful!',
        backgroundColor: AppColors.success,
        textColor: Colors.white,
      );

      Get.offAllNamed(AppRoutes.dashboard);
    } catch (e) {
      Fluttertoast.showToast(
        msg: e.toString(),
        backgroundColor: AppColors.error,
        textColor: Colors.white,
      );
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> register() async {
    final username = usernameController.text.trim();
    final password = passwordController.text.trim();

    if (username.isEmpty || password.isEmpty) {
      Fluttertoast.showToast(
        msg: 'Please enter username and password',
        backgroundColor: AppColors.error,
        textColor: Colors.white,
      );
      return;
    }

    if (password.length < 6) {
      Fluttertoast.showToast(
        msg: 'Password must be at least 6 characters',
        backgroundColor: AppColors.error,
        textColor: Colors.white,
      );
      return;
    }

    isLoading.value = true;
    try {
      final response = await _apiService.register(username, password);

      await _storage.saveAuthData(
        username: username,
        userId: int.tryParse(response['user_id']?.toString() ?? '0') ?? 0,
        accessToken: response['token']?.toString() ?? '',
        refreshToken: response['refresh_token']?.toString() ?? '',
        expiresIn:
            int.tryParse(response['expires_in']?.toString() ?? '') ?? 900,
      );

      Fluttertoast.showToast(
        msg: 'Registration successful!',
        backgroundColor: AppColors.success,
        textColor: Colors.white,
      );

      Get.offAllNamed(AppRoutes.dashboard);
    } catch (e) {
      Fluttertoast.showToast(
        msg: e.toString(),
        backgroundColor: AppColors.error,
        textColor: Colors.white,
      );
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    usernameController.dispose();
    passwordController.dispose();
    super.onClose();
  }
}
