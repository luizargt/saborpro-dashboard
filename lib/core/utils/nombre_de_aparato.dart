/// El nombre con que el dueño reconoce un aparato, a partir del que guarda el
/// POS al abrir, cobrar y cerrar una caja (`DeviceIdentityService.model()` de
/// saborpro_app): en Android es "fabricante modelo" con el código de fábrica
/// ("samsung SM-A165M"), en iPhone y iPad el código del equipo ("iPhone14,5"),
/// en el navegador "Chrome · Windows" y en la app vieja de Windows el nombre de
/// la computadora.
///
/// "SM-A165M" no le dice nada al dueño; "Samsung Galaxy A16" sí. Un código que
/// no se sabe traducir no se muestra: queda la marca sola ("OPPO").
library;

/// Null si no se sabe nada del aparato (vacío o "Desconocido").
String? nombreDeAparato(String? modelo) {
  final texto = (modelo ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
  if (texto.isEmpty || texto.toLowerCase() == 'desconocido') return null;
  return _navegador(texto) ?? _apple(texto) ?? _conFabricante(texto) ?? _computadora(texto);
}

// ── NAVEGADOR ────────────────────────────────────────────────────────────────

/// "Chrome · Windows" → "Windows (Chrome)": el sistema dice cuál aparato es; el
/// navegador, cuál de sus ventanas.
String? _navegador(String t) {
  if (t == 'Navegador web') return t;
  final partes = t.split(' · ');
  if (partes.length != 2) return null;
  final navegador = partes[0].trim();
  final sistema = partes[1].trim();
  if (navegador.isEmpty || navegador == 'Navegador') return sistema;
  return '$sistema ($navegador)';
}

// ── APPLE ────────────────────────────────────────────────────────────────────

final _codigoApple = RegExp(r'^(iPhone|iPad|iPod)\d+,\d+$');
final _codigoMac = RegExp(r'^(MacBookPro|MacBookAir|MacBook|iMac|Macmini|MacPro|Mac)\d+,\d+$');

String? _apple(String t) {
  final equipo = _codigoApple.firstMatch(t);
  if (equipo != null) {
    final familia = equipo[1]!;
    return _iPhones[t] ?? _iPads[t] ?? (_iPadsPro.contains(t) ? 'iPad Pro' : familia == 'iPod' ? 'iPod touch' : familia);
  }
  final mac = _codigoMac.firstMatch(t);
  if (mac != null) {
    return const {
      'MacBookPro': 'MacBook Pro',
      'MacBookAir': 'MacBook Air',
      'MacBook': 'MacBook',
      'iMac': 'iMac',
      'Macmini': 'Mac mini',
      'MacPro': 'Mac Pro',
      'Mac': 'Mac',
    }[mac[1]];
  }
  if (t == 'arm64' || t == 'x86_64' || t == 'i386') return 'Simulador de iPhone';
  return null;
}

const _iPhones = {
  'iPhone8,1': 'iPhone 6s',
  'iPhone8,2': 'iPhone 6s Plus',
  'iPhone8,4': 'iPhone SE',
  'iPhone9,1': 'iPhone 7',
  'iPhone9,3': 'iPhone 7',
  'iPhone9,2': 'iPhone 7 Plus',
  'iPhone9,4': 'iPhone 7 Plus',
  'iPhone10,1': 'iPhone 8',
  'iPhone10,4': 'iPhone 8',
  'iPhone10,2': 'iPhone 8 Plus',
  'iPhone10,5': 'iPhone 8 Plus',
  'iPhone10,3': 'iPhone X',
  'iPhone10,6': 'iPhone X',
  'iPhone11,2': 'iPhone XS',
  'iPhone11,4': 'iPhone XS Max',
  'iPhone11,6': 'iPhone XS Max',
  'iPhone11,8': 'iPhone XR',
  'iPhone12,1': 'iPhone 11',
  'iPhone12,3': 'iPhone 11 Pro',
  'iPhone12,5': 'iPhone 11 Pro Max',
  'iPhone12,8': 'iPhone SE (2.ª generación)',
  'iPhone13,1': 'iPhone 12 mini',
  'iPhone13,2': 'iPhone 12',
  'iPhone13,3': 'iPhone 12 Pro',
  'iPhone13,4': 'iPhone 12 Pro Max',
  'iPhone14,4': 'iPhone 13 mini',
  'iPhone14,5': 'iPhone 13',
  'iPhone14,2': 'iPhone 13 Pro',
  'iPhone14,3': 'iPhone 13 Pro Max',
  'iPhone14,6': 'iPhone SE (3.ª generación)',
  'iPhone14,7': 'iPhone 14',
  'iPhone14,8': 'iPhone 14 Plus',
  'iPhone15,2': 'iPhone 14 Pro',
  'iPhone15,3': 'iPhone 14 Pro Max',
  'iPhone15,4': 'iPhone 15',
  'iPhone15,5': 'iPhone 15 Plus',
  'iPhone16,1': 'iPhone 15 Pro',
  'iPhone16,2': 'iPhone 15 Pro Max',
  'iPhone17,3': 'iPhone 16',
  'iPhone17,4': 'iPhone 16 Plus',
  'iPhone17,1': 'iPhone 16 Pro',
  'iPhone17,2': 'iPhone 16 Pro Max',
  'iPhone17,5': 'iPhone 16e',
  'iPhone18,3': 'iPhone 17',
  'iPhone18,1': 'iPhone 17 Pro',
  'iPhone18,2': 'iPhone 17 Pro Max',
  'iPhone18,4': 'iPhone Air',
};

const _iPads = {
  'iPad5,1': 'iPad mini 4',
  'iPad5,2': 'iPad mini 4',
  'iPad5,3': 'iPad Air 2',
  'iPad5,4': 'iPad Air 2',
  'iPad6,11': 'iPad (5.ª generación)',
  'iPad6,12': 'iPad (5.ª generación)',
  'iPad7,5': 'iPad (6.ª generación)',
  'iPad7,6': 'iPad (6.ª generación)',
  'iPad7,11': 'iPad (7.ª generación)',
  'iPad7,12': 'iPad (7.ª generación)',
  'iPad11,6': 'iPad (8.ª generación)',
  'iPad11,7': 'iPad (8.ª generación)',
  'iPad12,1': 'iPad (9.ª generación)',
  'iPad12,2': 'iPad (9.ª generación)',
  'iPad13,18': 'iPad (10.ª generación)',
  'iPad13,19': 'iPad (10.ª generación)',
  'iPad15,7': 'iPad (A16)',
  'iPad15,8': 'iPad (A16)',
  'iPad11,1': 'iPad mini (5.ª generación)',
  'iPad11,2': 'iPad mini (5.ª generación)',
  'iPad14,1': 'iPad mini (6.ª generación)',
  'iPad14,2': 'iPad mini (6.ª generación)',
  'iPad16,1': 'iPad mini (A17 Pro)',
  'iPad16,2': 'iPad mini (A17 Pro)',
  'iPad11,3': 'iPad Air (3.ª generación)',
  'iPad11,4': 'iPad Air (3.ª generación)',
  'iPad13,1': 'iPad Air (4.ª generación)',
  'iPad13,2': 'iPad Air (4.ª generación)',
  'iPad13,16': 'iPad Air (5.ª generación)',
  'iPad13,17': 'iPad Air (5.ª generación)',
  'iPad14,8': 'iPad Air 11" (M2)',
  'iPad14,9': 'iPad Air 11" (M2)',
  'iPad14,10': 'iPad Air 13" (M2)',
  'iPad14,11': 'iPad Air 13" (M2)',
  'iPad15,3': 'iPad Air 11" (M3)',
  'iPad15,4': 'iPad Air 11" (M3)',
  'iPad15,5': 'iPad Air 13" (M3)',
  'iPad15,6': 'iPad Air 13" (M3)',
};

const _iPadsPro = {
  'iPad6,3', 'iPad6,4', 'iPad6,7', 'iPad6,8', 'iPad7,1', 'iPad7,2', 'iPad7,3', 'iPad7,4', //
  'iPad8,1', 'iPad8,2', 'iPad8,3', 'iPad8,4', 'iPad8,5', 'iPad8,6', 'iPad8,7', 'iPad8,8', //
  'iPad8,9', 'iPad8,10', 'iPad8,11', 'iPad8,12', 'iPad13,4', 'iPad13,5', 'iPad13,6', 'iPad13,7', //
  'iPad13,8', 'iPad13,9', 'iPad13,10', 'iPad13,11', 'iPad14,3', 'iPad14,4', 'iPad14,5', 'iPad14,6', //
  'iPad16,3', 'iPad16,4', 'iPad16,5', 'iPad16,6',
};

// ── ANDROID: "fabricante modelo" ─────────────────────────────────────────────

/// Cómo se escribe cada marca (Android la da en minúsculas o en mayúsculas).
const _marcas = {
  'samsung': 'Samsung',
  'motorola': 'Motorola',
  'xiaomi': 'Xiaomi',
  'redmi': 'Xiaomi',
  'poco': 'Xiaomi',
  'huawei': 'Huawei',
  'honor': 'Honor',
  'oppo': 'OPPO',
  'realme': 'realme',
  'vivo': 'vivo',
  'oneplus': 'OnePlus',
  'google': 'Google',
  'zte': 'ZTE',
  'tcl': 'TCL',
  'alcatel': 'Alcatel',
  'lenovo': 'Lenovo',
  'nokia': 'Nokia',
  'hmd global': 'Nokia',
  'lge': 'LG',
  'lg': 'LG',
  'sony': 'Sony',
  'asus': 'ASUS',
  'amazon': 'Amazon',
  'blu': 'BLU',
  'infinix': 'Infinix',
  'tecno': 'TECNO',
  'itel': 'itel',
  'hisense': 'Hisense',
  'meizu': 'Meizu',
  'nothing': 'Nothing',
  'blackview': 'Blackview',
  'doogee': 'DOOGEE',
  'ulefone': 'Ulefone',
  'oukitel': 'OUKITEL',
  'teclast': 'Teclast',
  'chuwi': 'CHUWI',
  'alldocube': 'Alldocube',
  'sunmi': 'SUNMI',
  'pax': 'PAX',
  'imin': 'iMin',
  'telpo': 'Telpo',
  'urovo': 'Urovo',
  'newland': 'Newland',
};

/// Terminales de cobro: su modelo ("V2s", "A920") es el nombre impreso en el
/// aparato, aunque parezca un código.
const _deCobro = {'SUNMI', 'PAX', 'iMin', 'Telpo', 'Urovo', 'Newland'};

/// Fabricantes que no dicen nada: placas y aparatos sin marca.
const _sinMarca = {'alps', 'mediatek', 'rockchip', 'allwinner', 'amlogic', 'unknown', 'sprd', 'qualcomm', 'android', 'incar'};

String? _conFabricante(String t) {
  final bajo = t.toLowerCase();
  // El fabricante es la primera palabra, salvo los de dos ("HMD Global").
  final largo = bajo.startsWith('hmd global ') ? 10 : t.indexOf(' ');
  if (largo <= 0) return null;
  final fabricante = t.substring(0, largo);
  var modelo = t.substring(largo + 1).trim();
  if (modelo.isEmpty) return null;

  final marca = _marcas[fabricante.toLowerCase()] ?? (_sinMarca.contains(fabricante.toLowerCase()) ? null : fabricante);
  // "ZTE ZTE Blade A51", "Infinix Infinix X6525": la marca ya viene en el modelo.
  for (final repetida in {fabricante, if (marca != null) marca}) {
    if (modelo.toLowerCase().startsWith('${repetida.toLowerCase()} ')) {
      modelo = modelo.substring(repetida.length + 1).trim();
    }
  }

  final comercial = _nombresComerciales['${fabricante.toLowerCase()} ${modelo.toUpperCase()}'];
  if (comercial != null) return comercial;
  if (marca == 'Samsung') {
    final galaxy = _samsung(modelo);
    if (galaxy != null) return 'Samsung $galaxy';
  }
  if (marca == null) return _pareceCodigo(modelo) ? 'Aparato Android' : modelo;
  if (_deCobro.contains(marca)) return '$marca ${modelo.replaceAll('_', ' ')}';
  return _pareceCodigo(modelo) ? marca : '$marca $modelo';
}

/// "SM-A165M", "CPH2269", "23129RAA4G", "MAR-LX3A": un código de fábrica, no un
/// nombre. "moto g54 5G", "Redmi Note 13", "Pixel 7" o "V2s" son nombres.
bool _pareceCodigo(String modelo) {
  if (modelo.contains(' ')) return false;
  final cifras = RegExp(r'\d').allMatches(modelo).length;
  if (cifras >= 3) return true;
  final minusculas = RegExp(r'[a-z]').hasMatch(modelo);
  return !minusculas && modelo.length >= 5 && RegExp(r'\d').hasMatch(modelo);
}

// ── NOMBRES COMERCIALES ──────────────────────────────────────────────────────

/// Códigos de fábrica que no se leen solos, con su nombre comercial según la
/// lista oficial de Google Play (storage.googleapis.com/play_public/
/// supported_devices.csv): los que se vieron en negocios el 7-dic-2026. Un
/// código que la lista vende con nombres distintos (TCL 9465X: TAB 11 o
/// NXTPAPER 11) no entra y queda la marca. Llave: el fabricante en minúsculas
/// y el código sin la marca repetida.
const _nombresComerciales = {
  'xiaomi 220333QL': 'Xiaomi Redmi 10C',
  'xiaomi 22101316G': 'Xiaomi Redmi Note 12 Pro 5G',
  'xiaomi 23073RPBFL': 'Xiaomi Redmi Pad SE',
  'xiaomi 24075RP89G': 'Xiaomi Redmi Pad SE 8.7',
  'xiaomi 24094RAD4G': 'Xiaomi Redmi Note 14 5G',
  'xiaomi 24117RN76L': 'Xiaomi Redmi Note 14',
  'xiaomi 2409BRN2CL': 'Xiaomi Redmi 14C',
  'xiaomi 25028RN03L': 'Xiaomi Redmi A5',
  'xiaomi 25040RP0AL': 'Xiaomi Redmi Pad 2',
  'xiaomi 25078RA3EL': 'Xiaomi Redmi 15C',
  'xiaomi 25099RP13G': 'Xiaomi Redmi Pad 2 Pro',
  'xiaomi 2510DRA23L': 'Xiaomi Redmi Note 15',
  'xiaomi 2510ERA8BG': 'Xiaomi Redmi Note 15 Pro+ 5G',
  'xiaomi 25128RN17L': 'Xiaomi Redmi A7 Pro',
  'honor ABR-NX3': 'Honor 400 Lite',
  'honor ALI-NX3': 'Honor Magic6 Lite 5G',
  'honor BRP-NX3': 'Honor Magic7 Lite',
  'honor CLK-LX3': 'Honor X7b',
  'honor CMA-LX3': 'Honor X7',
  'honor ELN-L03': 'Honor Pad X9',
  'honor FNE-NX9': 'Honor 70',
  // La lista solo trae la JMS-W09 (wifi): las tres letras son el producto,
  // como ELN-W09 y ELN-L03 (Pad X9) o NDL-W09 y NDL-L03 (Pad X8a).
  'honor JMS-L03': 'Honor Pad X7',
  'honor LBU-LX3': 'Honor X6e',
  'honor NAA-LX3': 'Honor X5d',
  'honor NLA-LX3': 'Honor X5c',
  'honor WDY-LX3': 'Honor X6a',
  'honor WOD-LX3': 'Honor X5 Plus',
  'oppo CPH2477': 'OPPO A17',
  'oppo CPH2557': 'OPPO A79 5G',
  'oppo CPH2819': 'OPPO A6x',
  'infinix X669D': 'Infinix HOT 30i',
  'infinix X6855': 'Infinix NOTE 50 Pro',
  'infinix X6886': 'Infinix HOT 60 Pro+',
  'lenovo TB-X505L': 'Lenovo Tab M10 HD',
  'lenovo TB305XU': 'Lenovo Tab K9 / Tab One',
  'lenovo YT-J706X': 'Lenovo Yoga Tab 11',
  'tcl 6125F': 'TCL 20E',
  'tcl 8092': 'Alcatel 1T10 SMART',
  'tcl 9137W': 'TCL TAB 8 LE',
  'tcl T513W': 'TCL K32 5G',
  'nubia NX809J': 'nubia REDMAGIC 11 Pro+',
  'cubot TAB_70': 'CUBOT TAB 70',
};

// ── SAMSUNG ──────────────────────────────────────────────────────────────────

final _codigoSamsung = RegExp(r'^SM-([A-Z])(\d{3})', caseSensitive: false);

/// "SM-A165M" → "Galaxy A16". Null si no es un código "SM-" (se queda el modelo).
String? _samsung(String modelo) {
  final m = _codigoSamsung.firstMatch(modelo);
  if (m == null) return null;
  final serie = m[1]!.toUpperCase();
  final numero = m[2]!;
  final codigo = '$serie$numero';
  final conocido = _samsungCodigos[codigo] ?? _samsungPrefijos[codigo.substring(0, 3)];
  if (conocido != null) return conocido;
  switch (serie) {
    case 'A':
    case 'M':
      return _galaxyNumerada(serie, numero);
    case 'E':
      return _galaxyNumerada('F', numero);
    case 'S':
      return _galaxyS(numero);
    case 'F':
      return _galaxyZ(numero);
    case 'J':
      return 'Galaxy J${numero[0]}';
    case 'T':
    case 'X':
    case 'P':
      return 'Galaxy Tab';
    case 'N':
      return 'Galaxy Note';
    default:
      return 'Galaxy';
  }
}

/// Galaxy A, M y F desde 2019: dos cifras de la serie y una de la variante
/// (A165 = A16, A166 = A16 5G, A057 = A05s). Las de 2015 a 2018 terminan en 0 y
/// no siguen la regla: las que no están en la tabla quedan como "Galaxy A".
String _galaxyNumerada(String serie, String numero) {
  final n = numero.substring(0, 2);
  final variante = numero[2];
  if (variante == '0') return 'Galaxy $serie';
  final sufijo = switch (variante) {
    '6' => ' 5G',
    '7' => n == '12' || n == '13' ? '' : 's',
    _ => '',
  };
  return 'Galaxy $serie$n$sufijo';
}

/// SM-S9x1 = S(22+x), S9x6 = S(22+x)+, S9x8 = S(22+x) Ultra; SM-S7x1 = S(22+x) FE.
/// Los SM-S1xx y S2xx son Galaxy A de operadoras de EE. UU.: solo "Galaxy".
String _galaxyS(String numero) {
  final generacion = 22 + int.parse(numero[1]);
  if (numero[0] == '9') {
    final variante = switch (numero[2]) {
      '6' => '+',
      '8' => ' Ultra',
      _ => '',
    };
    return 'Galaxy S$generacion$variante';
  }
  if (numero[0] == '7' && numero[2] == '1') return 'Galaxy S$generacion FE';
  return 'Galaxy';
}

/// SM-F7x = Z Flip (F711 = Flip3), SM-F9x = Z Fold (F916 = Fold2).
String _galaxyZ(String numero) {
  final d = int.parse(numero[1]);
  if (numero[0] == '7') return d == 0 ? 'Galaxy Z Flip' : 'Galaxy Z Flip${d + 2}';
  if (numero[0] == '9') return d == 0 ? 'Galaxy Fold' : 'Galaxy Z Fold${d + 1}';
  return 'Galaxy Z';
}

/// Los que no siguen la regla de su serie.
const _samsungCodigos = {
  'A300': 'Galaxy A3',
  'A310': 'Galaxy A3 (2016)',
  'A320': 'Galaxy A3 (2017)',
  'A500': 'Galaxy A5',
  'A510': 'Galaxy A5 (2016)',
  'A520': 'Galaxy A5 (2017)',
  'A530': 'Galaxy A8 (2018)',
  'A730': 'Galaxy A8+ (2018)',
  'A600': 'Galaxy A6',
  'A605': 'Galaxy A6+',
  'A700': 'Galaxy A7',
  'A710': 'Galaxy A7 (2016)',
  'A720': 'Galaxy A7 (2017)',
  'A750': 'Galaxy A7 (2018)',
  'A920': 'Galaxy A9 (2018)',
  'A260': 'Galaxy A2 Core',
  'A013': 'Galaxy A01 Core',
  'A022': 'Galaxy A02',
  'A032': 'Galaxy A03 Core',
  'A042': 'Galaxy A04e',
  'A102': 'Galaxy A10e',
  'A202': 'Galaxy A20e',
  'A528': 'Galaxy A52s 5G',
  'A908': 'Galaxy A90 5G',
  'M022': 'Galaxy M02',
  'J250': 'Galaxy J2 Pro',
  'J260': 'Galaxy J2 Core',
  'J410': 'Galaxy J4 Core',
  'J415': 'Galaxy J4+',
  'J610': 'Galaxy J6+',
  'J701': 'Galaxy J7 Neo',
  'J730': 'Galaxy J7 Pro',
  'G530': 'Galaxy Grand Prime',
  'G531': 'Galaxy Grand Prime',
  'G532': 'Galaxy Grand Prime Plus',
  'G570': 'Galaxy J5 Prime',
  'G610': 'Galaxy J7 Prime',
  'G611': 'Galaxy J7 Prime 2',
  'G920': 'Galaxy S6',
  'G925': 'Galaxy S6 edge',
  'G930': 'Galaxy S7',
  'G935': 'Galaxy S7 edge',
  'G950': 'Galaxy S8',
  'G955': 'Galaxy S8+',
  'G960': 'Galaxy S9',
  'G965': 'Galaxy S9+',
  'G970': 'Galaxy S10e',
  'G973': 'Galaxy S10',
  'G975': 'Galaxy S10+',
  'G977': 'Galaxy S10 5G',
  'G770': 'Galaxy S10 Lite',
  'G980': 'Galaxy S20',
  'G981': 'Galaxy S20',
  'G985': 'Galaxy S20+',
  'G986': 'Galaxy S20+',
  'G988': 'Galaxy S20 Ultra',
  'G780': 'Galaxy S20 FE',
  'G781': 'Galaxy S20 FE',
  'G990': 'Galaxy S21 FE',
  'G991': 'Galaxy S21',
  'G996': 'Galaxy S21+',
  'G998': 'Galaxy S21 Ultra',
  'N950': 'Galaxy Note8',
  'N960': 'Galaxy Note9',
  'N970': 'Galaxy Note10',
  'N975': 'Galaxy Note10+',
  'N770': 'Galaxy Note10 Lite',
  'N980': 'Galaxy Note20',
  'N981': 'Galaxy Note20',
  'N985': 'Galaxy Note20 Ultra',
  'N986': 'Galaxy Note20 Ultra',
  'S937': 'Galaxy S25 Edge',
};

/// Tabletas por la serie y dos cifras: X110, X115 y X117 son la Tab A9 (wifi,
/// LTE y de operadora).
const _samsungPrefijos = {
  'T11': 'Galaxy Tab 3 Lite',
  'T23': 'Galaxy Tab 4',
  'T28': 'Galaxy Tab A 7.0',
  'T29': 'Galaxy Tab A 8.0',
  'T35': 'Galaxy Tab A 8.0',
  'T37': 'Galaxy Tab E 8.0',
  'T38': 'Galaxy Tab A 8.0',
  'T51': 'Galaxy Tab A 10.1',
  'T56': 'Galaxy Tab E 9.6',
  'T58': 'Galaxy Tab A 10.1',
  'T59': 'Galaxy Tab A 10.5',
  'T22': 'Galaxy Tab A7 Lite',
  'T50': 'Galaxy Tab A7',
  'X20': 'Galaxy Tab A8',
  'X11': 'Galaxy Tab A9',
  'X21': 'Galaxy Tab A9+',
  'X13': 'Galaxy Tab A11',
  'X23': 'Galaxy Tab A11+',
  'P61': 'Galaxy Tab S6 Lite',
  'P62': 'Galaxy Tab S6 Lite',
  'T72': 'Galaxy Tab S5e',
  'T82': 'Galaxy Tab S3',
  'T83': 'Galaxy Tab S4',
  'T86': 'Galaxy Tab S6',
  'T87': 'Galaxy Tab S7',
  'T97': 'Galaxy Tab S7+',
  'T73': 'Galaxy Tab S7 FE',
  'X70': 'Galaxy Tab S8',
  'X80': 'Galaxy Tab S8+',
  'X90': 'Galaxy Tab S8 Ultra',
  'X71': 'Galaxy Tab S9',
  'X81': 'Galaxy Tab S9+',
  'X91': 'Galaxy Tab S9 Ultra',
  'X51': 'Galaxy Tab S9 FE',
  'X61': 'Galaxy Tab S9 FE+',
  'X40': 'Galaxy Tab S10 Lite',
  'X52': 'Galaxy Tab S10 FE',
  'X62': 'Galaxy Tab S10 FE+',
  'X82': 'Galaxy Tab S10+',
  'X92': 'Galaxy Tab S10 Ultra',
  'T57': 'Galaxy Tab Active3',
  'T63': 'Galaxy Tab Active4 Pro',
  'X30': 'Galaxy Tab Active5',
};

// ── COMPUTADORA ──────────────────────────────────────────────────────────────

/// La app vieja de Windows guardaba el nombre de la computadora. El que pone
/// Windows solo ("DESKTOP-4KJ2H1L") no dice nada; el que le puso el dueño
/// ("CAJA-1") sí.
String _computadora(String t) {
  if (RegExp(r'^(DESKTOP|LAPTOP)-[A-Z0-9]{4,}$', caseSensitive: false).hasMatch(t)) return 'Computadora con Windows';
  return t;
}
