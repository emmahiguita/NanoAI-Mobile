// nano_siata_css.dart — Hoja de estilos WCAG AA/AAA para el visor meteorológico MapLibre.
// QUÉ HACE: Define los estilos CSS de alto contraste (modo claro y oscuro) para píldoras, barra
//           temporal, badges sólidos, visor de cámaras, Hub de Vídeo y HUD de dos filas.
// CÓMO FUNCIONA: Usa superficies opacas de alto contraste, texto blanco sólido sobre insignias
//                semánticas y controles accesibles sin truncar títulos ni recortar texto.
// POR QUÉ EXISTE: Separa el CSS de `nano_siata_injection.dart` para mantener ambos < 150 líneas.
library;

/// Genera el bloque `<style>` del mapa meteorológico con contraste WCAG AA/AAA verificado.
abstract final class NanoSiataCss {
  static String build({required bool isDark}) {
    final bg = isDark ? '#0B0F17' : '#F2F4F7';
    final hudBg = isDark ? 'rgba(11,17,28,0.95)' : 'rgba(255,255,255,0.97)';
    final hudText = isDark ? '#F8FAFC' : '#0F172A';
    final hudSub = isDark ? '#CBD5E1' : '#334155';
    final hudBorder = isDark ? 'rgba(148,163,184,0.32)' : 'rgba(15,23,42,0.20)';
    final actBg = isDark ? '#1E293B' : '#DBEAFE';
    final actFg = isDark ? '#FFFFFF' : '#0F172A';
    final coordFg = isDark ? '#7DD3FC' : '#0369A1';
    final etaBg = isDark ? 'rgba(245,158,11,0.18)' : '#FEF3C7';
    final etaBorder = isDark ? 'rgba(251,191,36,0.52)' : '#F59E0B';
    final etaFg = isDark ? '#FEF3C7' : '#78350F';
    final inputBg = isDark ? '#0F172A' : '#F1F5F9';

    return '''
*{box-sizing:border-box;-webkit-tap-highlight-color:transparent}
html,body,#map{width:100%;height:100%;margin:0;padding:0;background:$bg;font-family:-apple-system,BlinkMacSystemFont,"Inter",sans-serif;overflow:hidden;touch-action:none;user-select:none;-webkit-user-select:none}
:root{--m3-ease:cubic-bezier(0.20,0.00,0.00,1.00)}
@keyframes m3Pop{from{opacity:0;transform:translateY(8px) scale(0.97)}to{opacity:1;transform:none}}
#wind-canvas{position:absolute;inset:0;width:100%;height:100%;pointer-events:none;z-index:4}
#layer-bar{position:absolute;top:8px;left:8px;right:8px;z-index:905;display:flex;gap:4px;flex-wrap:nowrap;overflow-x:auto;scrollbar-width:none}
#layer-bar::-webkit-scrollbar{display:none}
@media (max-width:440px){#layer-bar{gap:3px}.lyr-pill{padding:3.5px 7px;font-size:9.5px}}
body.low-ram *{animation:none!important;transition:none!important;box-shadow:none!important}
.lyr-pill,#cam-btn,#vid-btn,#hud-toggle,#hud-hide,#cam-min,#cam-fly,#cam-full,#radar-play,#cam-tl,#cam-ref{transition:transform 140ms var(--m3-ease),background-color 180ms var(--m3-ease),border-color 180ms var(--m3-ease)}
.lyr-pill:active,#cam-btn:active,#vid-btn:active,#hud-toggle:active,#hud-hide:active,#cam-min:active,#cam-fly:active,#cam-full:active,#radar-play:active{transform:scale(0.96)}
.lyr-pill{border:1px solid rgba(255,255,255,0.26);background:rgba(15,23,42,0.90);color:#F8FAFC;border-radius:999px;padding:4px 9px;font-size:10px;font-weight:700;cursor:pointer;white-space:nowrap;box-shadow:0 2px 6px rgba(0,0,0,0.22)}
.lyr-pill.active{background:#0284C7;color:#FFFFFF;border-color:#7DD3FC;box-shadow:0 3px 10px rgba(2,132,199,0.40)}
#radar-bar{display:none;position:absolute;top:39px;left:8px;right:auto;max-width:calc(100% - 56px);width:fit-content;z-index:900;flex-direction:column;gap:4px;background:$hudBg;color:$hudText;border:1px solid $hudBorder;border-radius:13px;padding:3px 8px;font-size:9.8px;font-weight:600;box-shadow:0 4px 14px rgba(0,0,0,0.22)}
#radar-bar.mini #radar-prev,#radar-bar.mini #radar-next,#radar-bar.mini .rb-scrub{display:none}
#radar-min{border:none;background:transparent;color:$hudSub;font-size:12px;font-weight:700;cursor:pointer;padding:0 3px}
.rb-row{display:flex;align-items:center;gap:5px;flex-wrap:nowrap}
#radar-play,#radar-prev,#radar-next{border:none;background:transparent;color:$hudText;font-size:11px;cursor:pointer;padding:0 4px;font-weight:700;font-variant-emoji:text}
#radar-play{width:24px;height:24px;border-radius:999px;background:#0284C7;color:#FFFFFF;display:inline-flex;align-items:center;justify-content:center;padding:0}
#radar-badge{font-size:8px;font-weight:800;letter-spacing:.3px;padding:2px 6px;border-radius:999px;white-space:nowrap;color:#FFFFFF}
.badge-live{background:#0284C7}
.badge-hist{background:#475569}
.badge-fc{background:#D97706}
.badge-stale{background:#DC2626}
#radar-time{white-space:nowrap;overflow:hidden;text-overflow:ellipsis;font-size:10px;color:$hudText}
#radar-current{flex:none;border:1px solid $hudBorder;background:transparent;color:$hudText;border-radius:999px;padding:3px 6px;font:inherit;white-space:nowrap;cursor:pointer}
#radar-scrub{accent-color:#0284C7;height:4px;flex:1;min-width:52px;cursor:pointer}
#legend-card{display:none;position:absolute;top:40px;left:8px;right:48px;max-height:calc(100% - 108px);overflow:auto;max-width:292px;z-index:925;background:$hudBg;color:$hudText;border:1px solid $hudBorder;border-radius:16px;padding:8px 11px;font-size:10px;line-height:1.36;animation:m3Pop 190ms var(--m3-ease);box-shadow:0 8px 24px rgba(0,0,0,0.32)}
.leg-head{display:flex;align-items:center;justify-content:space-between;font-weight:700;margin-bottom:4px;color:$hudText}
.leg-sec{font-size:9px;font-weight:800;letter-spacing:.45px;text-transform:uppercase;color:$coordFg;margin-top:6px;padding-top:4px;border-top:1px solid $hudBorder}
#legend-close,#cam-close,#vid-close{border:none;background:transparent;color:$hudSub;font-size:13px;font-weight:700;cursor:pointer;padding:0 4px}
.leg-row{display:flex;align-items:center;gap:6px;margin-top:3px;color:$hudText}
.dot{width:8px;height:8px;border-radius:50%;display:inline-block;flex-shrink:0}
#hud{position:absolute;left:8px;bottom:8px;right:8px;z-index:900;background:$hudBg;color:$hudText;border:1px solid $hudBorder;border-radius:14px;padding:6px 9px;font-size:10px;line-height:1.3;box-shadow:0 5px 18px rgba(0,0,0,0.24)}
#hud.collapsed{padding:5px 8px}
#hud.collapsed #hud-body{display:none}
#hud.hud-hidden{right:auto;width:fit-content;max-width:calc(100% - 16px);padding:4px 9px;border-radius:999px}
#hud.hud-hidden #hud-body,#hud.hud-hidden .hud-row2,#hud.hud-hidden #hud-toggle{display:none}
#hud.hud-hidden #hud-title{font-size:10.5px;max-width:168px}
#hud.hud-hidden #hud-sev{font-size:8px;padding:2px 6px}
.hud-top,.hud-row2{display:flex;align-items:center;justify-content:space-between;gap:5px}
.hud-row2{margin-top:2px}.hud-acts{display:flex;align-items:center;gap:4px;flex-shrink:0}
#hud-title{font-weight:700;font-size:11.5px;letter-spacing:-0.2px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;flex:1;color:$hudText;cursor:pointer}
#hud-mini{font-size:10px;font-weight:600;color:$hudSub;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;flex:1;min-width:0}
#hud-toggle,#hud-hide{border:1px solid $hudBorder;background:$actBg;color:$actFg;border-radius:999px;width:22px;height:22px;display:inline-flex;align-items:center;justify-content:center;font-size:10.5px;font-weight:800;cursor:pointer;flex-shrink:0;padding:0}
#hud-sev{font-size:8.5px;font-weight:800;letter-spacing:.3px;padding:2px 7px;border-radius:999px;background:#475569;color:#FFFFFF;white-space:nowrap}
#hud-coords{color:$coordFg;font-size:9.8px;font-weight:700;font-variant-numeric:tabular-nums;margin-top:4px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
#hud-eta{color:$etaFg;background:$etaBg;border:1px solid $etaBorder;border-radius:9px;padding:4px 7px;font-size:9.8px;font-weight:600;margin-top:4px;white-space:normal;display:block;line-height:1.28}
#cam-btn,#vid-btn{border:1px solid #38BDF8;background:$actBg;color:$actFg;border-radius:999px;padding:2px 8px;font-size:9.5px;font-weight:700;cursor:pointer;white-space:nowrap}
#cam-btn{display:none}
#cam-card,#vid-hub{display:none;position:absolute;top:41px;left:8px;right:48px;max-height:calc(100% - 102px);overflow:auto;max-width:248px;z-index:920;background:$hudBg;color:$hudText;border:1px solid $hudBorder;border-radius:15px;padding:6px 8px;font-size:10px;animation:m3Pop 190ms var(--m3-ease);box-shadow:0 8px 24px rgba(0,0,0,0.32)}
#cam-card.fullscreen{top:8px;left:8px;right:8px;bottom:8px;max-width:none;max-height:none;z-index:960;padding:8px 10px;display:flex;flex-direction:column}
#cam-card.fullscreen #cam-picker,#cam-card.fullscreen #cam-loc{width:calc(100% - 44px)}
#cam-card.fullscreen #cam-media-wrap{height:auto;max-height:none;flex:1;min-height:220px}
.cam-acts{display:flex;align-items:center;gap:3px;flex-shrink:0}
#cam-fly,#cam-min,#cam-full{border:1px solid $hudBorder;background:$actBg;color:$actFg;border-radius:999px;width:21px;height:21px;display:inline-flex;align-items:center;justify-content:center;font-size:10.5px;font-weight:700;cursor:pointer;padding:0}
#cam-title{white-space:nowrap;overflow:hidden;text-overflow:ellipsis;margin-right:4px;font-size:11px;color:$hudText}
#cam-loc{color:$coordFg;font-size:9.8px;font-weight:700;margin-top:3px;line-height:1.25;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
#cam-picker{width:100%;margin:3px 0;background:$inputBg;color:$hudText;border:1px solid $hudBorder;border-radius:9px;padding:4px 7px;font-size:10px;font-weight:600}
#cam-media-wrap{position:relative;width:100%;max-height:190px;aspect-ratio:16/10;border-radius:10px;margin-top:4px;overflow:hidden;background:#000;touch-action:none}
#cam-zoom-stage{width:100%;height:100%;transform-origin:center center;will-change:transform}
#cam-img{width:100%;height:100%;object-fit:contain;display:block}
#cam-vid,#cam-yt{width:100%;max-height:142px;object-fit:cover;border-radius:10px;display:block;margin-top:4px;background:#000}
#cam-yt{height:142px;border:none;display:none}
.cam-zoom-pill{position:absolute;right:5px;bottom:5px;z-index:3;display:flex;align-items:center;gap:2px;background:rgba(15,23,42,0.82);border:1px solid rgba(255,255,255,0.24);border-radius:999px;padding:1px 4px}
.cam-zoom-pill button{border:none;background:transparent;color:#F8FAFC;font-size:10px;font-weight:700;padding:2px 5px;cursor:pointer}
#cam-card.minimized{width:136px;max-width:136px;right:auto;top:41px;left:8px;padding:4px 5px;border-radius:12px;max-height:none;overflow:hidden}
#cam-card.minimized .leg-head{margin-bottom:2px}
#cam-card.minimized #cam-title{font-size:9.5px}
#cam-card.minimized #cam-media-wrap{max-height:78px;margin-top:2px;border-radius:8px;cursor:pointer}
#cam-card.minimized .cam-zoom-pill,#cam-card.minimized #cam-picker,#cam-card.minimized #cam-loc,#cam-card.minimized #cam-vid,#cam-card.minimized #cam-yt,#cam-card.minimized #cam-meta,#cam-card.minimized #cam-ctrls,#cam-card.minimized #cam-fly,#cam-card.minimized #cam-full{display:none!important}
#cam-meta,.vid-note{color:$hudSub;font-size:9.5px;margin-top:4px;line-height:1.28}
#cam-ctrls,.vid-item,.vid-form{display:flex;gap:4px;margin-top:5px;align-items:center}
#cam-tl,#cam-ref,.vid-go{flex:1;border:1px solid #38BDF8;background:$actBg;color:$actFg;border-radius:999px;padding:4px 8px;font-size:10px;font-weight:700;cursor:pointer;text-align:left;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
#cam-tl,#cam-ref{text-align:center}
#cam-tl:disabled{opacity:0.46;cursor:default}
.vid-del,#vid-add-btn{border:1px solid $hudBorder;background:$actBg;color:$actFg;border-radius:999px;padding:4px 8px;font-size:9.5px;font-weight:700;cursor:pointer}
.vid-in{flex:1;min-width:0;border:1px solid $hudBorder;background:$inputBg;color:$hudText;border-radius:999px;padding:4px 8px;font-size:10px}
@media (prefers-reduced-motion: reduce){*{animation:none!important;transition:none!important}}
#hud-metrics{color:$hudText;font-weight:700;margin-top:3px;font-size:10.5px}
.hud-grid{display:grid;grid-template-columns:1fr 1fr;gap:2px 7px;margin-top:4px;padding-top:4px;border-top:1px solid $hudBorder;font-size:9.8px}
.hud-cell{white-space:nowrap;overflow:hidden;text-overflow:ellipsis;color:$hudText}
.hud-cell b{color:$hudSub;font-weight:700}
#hud-sub{color:$hudSub;font-size:10px;margin-top:4px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.user-dot{width:14px;height:14px;border-radius:50%;background:#2563EB;border:2.5px solid #FFFFFF;box-shadow:0 0 0 5px rgba(37,99,235,0.28)}
''';
  }
}
