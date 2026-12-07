part of 'design_tokens.dart';

// nano_theme_specs.part.dart — Definiciones declarativas de los 37 temas de Nano AI.
// QUÉ HACE: Construye las listas oscuras, claras y automática de [NanoThemeCatalog].
// CÓMO FUNCIONA: Usa factorías compactas `_darkSpec` y `_lightSpec` para evitar código repetitivo.
// POR QUÉ EXISTE: Mantiene `nano_theme_catalog.part.dart` < 200 líneas (SRP).

NanoThemeSpec _darkSpec(
  String id,
  String sublabel,
  String description,
  IconData icon,
  NanoColors colors,
) => NanoThemeSpec(
  id: id,
  sublabel: sublabel,
  description: description,
  icon: icon,
  themeMode: ThemeMode.dark,
  previewBg: colors.background,
  previewAccent: colors.primary,
  darkColors: colors,
);

NanoThemeSpec _lightSpec(
  String id,
  String sublabel,
  String description,
  IconData icon,
  NanoColors colors,
) => NanoThemeSpec(
  id: id,
  sublabel: sublabel,
  description: description,
  icon: icon,
  themeMode: ThemeMode.light,
  previewBg: colors.background,
  previewAccent: colors.primary,
  lightColors: colors,
);

final List<NanoThemeSpec> _nanoDarkThemeSpecs = <NanoThemeSpec>[
  _darkSpec('Negro y Azul', 'Azul acero', 'Obsidiana nocturna con acento acero de alto contraste', CupertinoIcons.moon_stars, const NanoBlueDarkColors()),
  _darkSpec('Índigo Nocturno', 'Índigo', 'Azul medianoche profundo con acento índigo luminoso', CupertinoIcons.moon_zzz, const NanoIndigoDarkColors()),
  _darkSpec('Negro y Violeta', 'Amatista', 'Obsidiana amatista con violeta lavanda ejecutivo', CupertinoIcons.sparkles, const NanoVioletDarkColors()),
  _darkSpec('Negro y Rosa', 'Fucsia', 'Carbón rosado profundo con acento fucsia luminoso', CupertinoIcons.heart, const NanoRoseDarkColors()),
  _darkSpec('Negro y Carmesí', 'Rubí', 'Obsidiana cálida con rojo rubí suave sin fatiga', CupertinoIcons.flame_fill, const NanoCrimsonDarkColors()),
  _darkSpec('Negro y Coral', 'Terracota', 'Obsidiana oscura con ámbar coral vibrante', CupertinoIcons.sun_dust, const NanoCoralDarkColors()),
  _darkSpec('Bosque y Salvia', 'Oliva salvia', 'Carbón botánico oscuro con verde oliva sereno', CupertinoIcons.tree, const NanoSageDarkColors()),
  _darkSpec('Negro y Esmeralda', 'Esmeralda', 'Carbón nocturno con verde esmeralda luminoso', CupertinoIcons.leaf_arrow_circlepath, const NanoEmeraldDarkColors()),
  _darkSpec('Grafito y Cian', 'Cian técnico', 'Pizarra petróleo oscura con cian de alta claridad', CupertinoIcons.chevron_left_slash_chevron_right, const NanoTealDarkColors()),
  _darkSpec('Café y Bronce', 'Espresso', 'Espresso tostado profundo con bronce cepillado', CupertinoIcons.cube_box, const NanoEspressoDarkColors()),
  _darkSpec('Negro y Oro', 'Ámbar real', 'Obsidiana cálida con acento dorado sobrio', CupertinoIcons.flame, const NanoGoldDarkColors()),
  _darkSpec('Negro y Plata', 'Monocromo', 'Negro OLED puro con platino minimalista de alto contraste', CupertinoIcons.circle, const NanoSilverDarkColors()),
  _darkSpec('Gris Espacial', 'Titanio mate', 'Titanio cepillado anti-reflejos con ámbar cálido', CupertinoIcons.layers, const NanoSpaceGrayColors()),
  _darkSpec('Nórdico Polar', 'Ártico mate', 'Pizarra ártica mate con azul glaciar sereno de alta lectura', CupertinoIcons.snow, const NanoNordicDarkColors()),
  _darkSpec('Océano Abisal', 'Marino teal', 'Azul marino profundo con turquesa bioluminiscente técnico', CupertinoIcons.drop, const NanoAbyssalDarkColors()),
  _darkSpec('Vino y Ónix', 'Oro rosa', 'Borgoña nocturno ejecutivo con acento oro rosa champán', CupertinoIcons.star_circle, const NanoWineDarkColors()),
  _darkSpec('Cobalto OLED', 'OLED puro', 'Negro OLED absoluto con azul cobalto eléctrico de alto contraste', CupertinoIcons.bolt_circle, const NanoCobaltDarkColors()),
  _darkSpec('Jade y Basalto', 'Mineral', 'Carbón volcánico mineral con jade menta sereno', CupertinoIcons.hexagon_fill, const NanoJadeDarkColors()),
  _darkSpec('Cobre y Carbón', 'Metálico', 'Grafito neutro mate con cobre metálico bruñido', CupertinoIcons.compass, const NanoCopperDarkColors()),
];

final List<NanoThemeSpec> _nanoLightThemeSpecs = <NanoThemeSpec>[
  _lightSpec('Azul y Blanco', 'Azul royal', 'Blanco limpio con azul profesional de alta lectura', CupertinoIcons.sun_max, const NanoClassicLightColors()),
  _lightSpec('Índigo y Perla', 'Índigo', 'Blanco perlado limpio con índigo ejecutivo de alto contraste', CupertinoIcons.hexagon, const NanoIndigoLightColors()),
  _lightSpec('Violeta y Blanco', 'Violeta real', 'Porcelana luminosa con violeta real ejecutivo', CupertinoIcons.paintbrush, const NanoVioletLightColors()),
  _lightSpec('Rosa y Blanco', 'Rosé frost', 'Porcelana rosada luminosa con rosa fucsia ejecutivo', CupertinoIcons.heart_fill, const NanoRoseLightColors()),
  _lightSpec('Rojo y Blanco', 'Carmesí', 'Alabastro limpio con rojo carmesí de alto contraste', CupertinoIcons.suit_diamond, const NanoCrimsonLightColors()),
  _lightSpec('Terracota y Crema', 'Terracota', 'Crema suave luminosa con terracota quemada legible', CupertinoIcons.sun_haze, const NanoTerracottaLightColors()),
  _lightSpec('Salvia y Lino', 'Oliva salvia', 'Lino botánico claro con verde oliva ejecutivo', CupertinoIcons.leaf_arrow_circlepath, const NanoSageLightColors()),
  _lightSpec('Cian y Blanco', 'Glaciar', 'Blanco glaciar nítido con cian técnico legible', CupertinoIcons.wind, const NanoCyanLightColors()),
  _lightSpec('Esmeralda y Blanco', 'Verde frost', 'Cristal claro con verde esmeralda natural', CupertinoIcons.tree, const NanoLightColors()),
  _lightSpec('Marfil y Ámbar', 'Papel cálido', 'Marfil suave anti-fatiga visual con bronce legible', CupertinoIcons.book, const NanoWarmLightColors()),
  _lightSpec('Grafito y Blanco', 'Monocromo', 'Blanco arquitectónico puro con grafito de máximo contraste', CupertinoIcons.circle_fill, const NanoGraphiteLightColors()),
  _lightSpec('Nórdico Nieve', 'Escandinavo', 'Lienzo ártico limpio con azul acero escandinavo', CupertinoIcons.snow, const NanoNordicLightColors()),
  _lightSpec('Lavanda y Niebla', 'Lavanda', 'Porcelana fría suave con lavanda pizarra ejecutiva', CupertinoIcons.cloud, const NanoLavenderLightColors()),
  _lightSpec('Turquesa y Arena', 'Oceánico', 'Blanco costero luminoso con turquesa oceánico profundo', CupertinoIcons.drop_fill, const NanoTurquoiseLightColors()),
  _lightSpec('Cobalto y Nube', 'Corporativo', 'Blanco nube con azul cobalto corporativo de precisión', CupertinoIcons.shield_fill, const NanoCobaltLightColors()),
  _lightSpec('Arena y Café', 'Piedra cálida', 'Papel piedra cálido con espresso nogal de alta lectura', CupertinoIcons.square_stack_3d_up, const NanoSandLightColors()),
  _lightSpec('Burdeos y Marfil', 'Editorial', 'Porcelana marfil con vino burdeos editorial profundo', CupertinoIcons.bookmark_fill, const NanoBurgundyLightColors()),
];

final NanoThemeSpec _nanoSystemThemeSpec = NanoThemeSpec(
  id: 'Sistema',
  sublabel: 'Automático',
  description: 'Sincronizado automáticamente con Android / iOS',
  icon: CupertinoIcons.circle_lefthalf_fill,
  themeMode: ThemeMode.system,
  previewBg: const NanoSystemDarkColors().background,
  previewAccent: const NanoSystemLightColors().primary,
  darkColors: const NanoSystemDarkColors(),
  lightColors: const NanoSystemLightColors(),
);
