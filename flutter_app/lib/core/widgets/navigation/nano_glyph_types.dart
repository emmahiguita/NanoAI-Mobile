/// Tipos de glifos vectoriales y estados visuales del sistema Nano.
///
/// Qué hace: define el catálogo cerrado [NanoGlyphType] y los estados de
/// interacción [NanoIconState] consumidos por [NanoIcon] y [NanoGlyph].
/// Por qué existe: evita dependencias circulares entre los trazadores de
/// formas, el painter y el widget interactivo.
enum NanoGlyphType {
  home,
  chat,
  models,
  terminal,
  settings,
  automation,
  microphone,
  arrowForward,
  search,
  attachment,
  close,
  send,
  clock,
  rules,
  tuning,
  reply,
  bluetooth,
  browser,
  linux,
  notification,
  files,
  back,
  chevronDown,
  chevronUp,
  statusOk,
  statusWarning,
  statusError,
  security,
  voice,
  memory,
  cpu,
  vision,
  assistant,
  code,
  audioSplit,
}

enum NanoIconState { normal, active, selected, disabled }
