import 'package:flutter_test/flutter_test.dart';
import 'package:saborpro_reports/core/utils/nombre_de_aparato.dart';

/// Lo que guarda el POS (`DeviceIdentityService.model()`) → lo que lee el dueño.
void main() {
  void dice(String? modelo, String? esperado) => expect(nombreDeAparato(modelo), esperado, reason: modelo);

  test('los de Restaurante Esmeralda el 6 y 7 de diciembre', () {
    dice('SUNMI V2s', 'SUNMI V2s');
    dice('samsung SM-A165M', 'Samsung Galaxy A16');
  });

  test('Galaxy A, M y F: la serie y la variante', () {
    dice('samsung SM-A155M', 'Samsung Galaxy A15');
    dice('samsung SM-A156M', 'Samsung Galaxy A15 5G');
    dice('samsung SM-A057M', 'Samsung Galaxy A05s');
    dice('samsung SM-A055M', 'Samsung Galaxy A05');
    dice('samsung SM-A037M', 'Samsung Galaxy A03s');
    dice('samsung SM-A032M', 'Samsung Galaxy A03 Core');
    dice('samsung SM-A217M', 'Samsung Galaxy A21s');
    dice('samsung SM-A127M', 'Samsung Galaxy A12', );
    dice('samsung SM-A137F', 'Samsung Galaxy A13');
    dice('samsung SM-A256E', 'Samsung Galaxy A25 5G');
    dice('samsung SM-A546E', 'Samsung Galaxy A54 5G');
    dice('samsung SM-A528B', 'Samsung Galaxy A52s 5G');
    dice('samsung SM-A520F', 'Samsung Galaxy A5 (2017)');
    dice('samsung SM-A510M', 'Samsung Galaxy A5 (2016)');
    dice('samsung SM-A810F', 'Samsung Galaxy A', );
    dice('samsung SM-M236B', 'Samsung Galaxy M23 5G');
    dice('samsung SM-E625F', 'Samsung Galaxy F62');
  });

  test('tabletas Samsung', () {
    dice('samsung SM-X110', 'Samsung Galaxy Tab A9');
    dice('samsung SM-X115', 'Samsung Galaxy Tab A9');
    dice('samsung SM-X216B', 'Samsung Galaxy Tab A9+');
    dice('samsung SM-X200', 'Samsung Galaxy Tab A8');
    dice('samsung SM-T225', 'Samsung Galaxy Tab A7 Lite');
    dice('samsung SM-T505', 'Samsung Galaxy Tab A7');
    dice('samsung SM-T295', 'Samsung Galaxy Tab A 8.0');
    dice('samsung SM-P613', 'Samsung Galaxy Tab S6 Lite');
    dice('samsung SM-X999', 'Samsung Galaxy Tab');
    // Las de 2025, que ya están en cajas de clientes.
    dice('samsung SM-X133', 'Samsung Galaxy Tab A11');
    dice('samsung SM-X135G', 'Samsung Galaxy Tab A11');
    dice('samsung SM-X230', 'Samsung Galaxy Tab A11+');
    dice('samsung SM-X236B', 'Samsung Galaxy Tab A11+');
    dice('samsung SM-X400', 'Samsung Galaxy Tab S10 Lite');
  });

  test('códigos de fábrica con nombre comercial (lista de Google Play)', () {
    dice('Xiaomi 23073RPBFL', 'Xiaomi Redmi Pad SE');
    dice('Xiaomi 24075RP89G', 'Xiaomi Redmi Pad SE 8.7');
    dice('Xiaomi 25040RP0AL', 'Xiaomi Redmi Pad 2');
    dice('HONOR JMS-L03', 'Honor Pad X7');
    dice('HONOR NLA-LX3', 'Honor X5c');
    dice('HONOR BRP-NX3', 'Honor Magic7 Lite');
    dice('OPPO CPH2477', 'OPPO A17');
    dice('INFINIX Infinix X6886', 'Infinix HOT 60 Pro+');
    dice('LENOVO TB305XU', 'Lenovo Tab K9 / Tab One');
    dice('LENOVO Lenovo TB-X505L', 'Lenovo Tab M10 HD');
    dice('TCL 9137W', 'TCL TAB 8 LE');
    dice('CUBOT TAB_70', 'CUBOT TAB 70');
    // El fabricante como venga escrito.
    dice('xiaomi 23073rpbfl', 'Xiaomi Redmi Pad SE');
    // Un código que la lista vende con dos nombres se queda en la marca.
    dice('TCL 9465X', 'TCL');
    dice('HONOR ALT-NX3', 'Honor');
    // El mismo código con otro fabricante no es ese aparato.
    dice('OPPO 23073RPBFL', 'OPPO');
  });

  test('Galaxy S, Z, Note, J y las de antes', () {
    dice('samsung SM-S918B', 'Samsung Galaxy S23 Ultra');
    dice('samsung SM-S921B', 'Samsung Galaxy S24');
    dice('samsung SM-S926B', 'Samsung Galaxy S24+');
    dice('samsung SM-S711B', 'Samsung Galaxy S23 FE');
    dice('samsung SM-S937B', 'Samsung Galaxy S25 Edge');
    dice('samsung SM-S135DL', 'Samsung Galaxy');
    dice('samsung SM-G991B', 'Samsung Galaxy S21');
    dice('samsung SM-G532M', 'Samsung Galaxy Grand Prime Plus');
    dice('samsung SM-F731B', 'Samsung Galaxy Z Flip5');
    dice('samsung SM-F946B', 'Samsung Galaxy Z Fold5');
    dice('samsung SM-N975F', 'Samsung Galaxy Note10+');
    dice('samsung SM-J701M', 'Samsung Galaxy J7 Neo');
    dice('samsung SM-J710MN', 'Samsung Galaxy J7');
    // Sin "SM-": un código que no se sabe leer se queda en la marca.
    dice('samsung GT-I9300', 'Samsung');
  });

  test('iPhone, iPad y Mac por su código', () {
    dice('iPhone14,5', 'iPhone 13');
    dice('iPhone14,6', 'iPhone SE (3.ª generación)');
    dice('iPhone17,5', 'iPhone 16e');
    dice('iPad13,18', 'iPad (10.ª generación)');
    dice('iPad12,2', 'iPad (9.ª generación)');
    dice('iPad8,1', 'iPad Pro');
    // Uno que salga después de esta tabla: la familia, nunca el código.
    dice('iPhone99,1', 'iPhone');
    dice('iPad99,9', 'iPad');
    dice('MacBookPro18,1', 'MacBook Pro');
    dice('Macmini9,1', 'Mac mini');
    dice('Mac14,2', 'Mac');
  });

  test('navegadores: el sistema y, entre paréntesis, el navegador', () {
    dice('Chrome · Windows', 'Windows (Chrome)');
    dice('Safari · iPhone', 'iPhone (Safari)');
    dice('Edge · Windows', 'Windows (Edge)');
    dice('Navegador · Linux', 'Linux');
    dice('Navegador web', 'Navegador web');
  });

  test('otras marcas: bien escritas, sin repetir la marca y sin códigos', () {
    dice('motorola moto g54 5G', 'Motorola moto g54 5G');
    dice('Xiaomi Redmi Note 13', 'Xiaomi Redmi Note 13');
    dice('Xiaomi 23129RAA4G', 'Xiaomi');
    dice('OPPO CPH2269', 'OPPO');
    dice('HUAWEI MAR-LX3A', 'Huawei');
    dice('ZTE ZTE Blade A51', 'ZTE Blade A51');
    dice('Infinix Infinix X6525', 'Infinix');
    dice('HMD Global Nokia G21', 'Nokia G21');
    dice('Google Pixel 7', 'Google Pixel 7');
    dice('Lenovo TB-X606F', 'Lenovo');
    dice('Kalley K-Tab', 'Kalley K-Tab');
  });

  test('terminales de cobro: su modelo es su nombre aunque parezca código', () {
    dice('PAX A920', 'PAX A920');
    dice('SUNMI P2_PRO', 'SUNMI P2 PRO');
    dice('iMin D4-503', 'iMin D4-503');
  });

  test('aparatos sin marca y computadoras', () {
    dice('alps rk3288_box', 'Aparato Android');
    dice('rockchip Caja Barra', 'Caja Barra');
    dice('DESKTOP-4KJ2H1L', 'Computadora con Windows');
    dice('CAJA-1', 'CAJA-1');
  });

  test('sin dato no hay nombre', () {
    dice(null, null);
    dice('', null);
    dice('   ', null);
    dice('Desconocido', null);
  });
}
