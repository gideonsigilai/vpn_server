import 'package:get/get.dart';
import '../controllers/vpn_controller.dart';
import '../services/vpn_service.dart';

class VpnBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<VpnService>(() => VpnService());
    Get.lazyPut<VpnController>(() => VpnController());
  }
}
