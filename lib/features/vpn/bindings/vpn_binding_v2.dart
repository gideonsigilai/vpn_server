import 'package:get/get.dart';
import '../controllers/vpn_controller_v2.dart';
import '../services/vpn_service.dart';

class VpnBindingV2 extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<VpnService>(() => VpnService());
    Get.lazyPut<VpnControllerV2>(() => VpnControllerV2());
  }
}
