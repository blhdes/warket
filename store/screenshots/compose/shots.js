// What goes around each screen in the App Store pictures. The workshop and the pictures
// themselves are drawn with this same file, so what's chosen there is what comes out.

const SCREEN = { w: 1170, h: 2532 };         // an iPhone 13's
export const CANVAS = { w: 1206, h: 2622 };  // what the App Store asks for

// What goes around the screen: the whole piece, and where the screen is in it, in its own pixels.
// Apple's own frame has to be shown whole and as it is: not cut, tilted, with a shadow or drawn
// over. The plain one has nothing that's only the iPhone's (no notch, no buttons): Apple asks for
// that too when the frame isn't theirs.
export const FRAMES = {
  // «iPhone 17 - Black - Portrait.png»: its screen is the canvas's size, 1206 × 2622.
  iphone: { file: "iphone-17-black.png", w: 1350, h: 2760, x: 72, y: 69, sw: 1206, sh: 2622, round: 0.13 },
  plain: { w: 1242, h: 2604, x: 36, y: 36, sw: 1170, sh: 2532, round: 0.13 },
};

// In the order of the captions. Where there's a choice of screen, the style says which.
export const SHOTS = ["why", "one", "months", "sources", "words", "writing", "glance"];
export const ORDERS = {
  logos: ["one", "why", "sources", "months", "words", "writing", "glance"],
  why: ["why", "one", "months", "sources", "words", "writing", "glance"],
  lists: ["months", "why", "one", "sources", "words", "writing", "glance"],
};
const screenOf = (shot, style) =>
  ({ why: style.gold, one: "core", months: style.lists, sources: style.links, words: "words", writing: "writing", glance: "grid" })[shot];

// Two short lines each: «/» is where the second one starts. 14 letters a line fit at any size.
export const CAPTIONS = {
  hook: ["remember why / you picked it", "one watchlist / for everything", "your research, / in order", "every source, / one tap away", "no account, / just 12 words", "write it while / it’s fresh", "your market / at a glance"],
  plain: ["and why / you follow it", "stocks, funds, / gold, crypto", "everything / you follow", "every link / in its place", "no account, / just 12 words", "write it / your way", "all of it / at a glance"],
  search: ["notes on every / investment", "your private / watchlist", "your market / research", "reports, data / and articles", "private, with / no account", "an investing / journal", "stock ideas / at a glance"],
};

// The other languages of the listing. The app is only in English, so its screens are the same
// everywhere: only what's written over them changes. In the order of SHOTS too.
const spanish = ["recuerda por qué / lo elegiste", "una sola lista / para todo", "tus ideas, / en orden", "cada fuente, / a un toque", "sin cuenta, / solo 12 palabras", "apúntalo / en caliente", "tu mercado, / de un vistazo"];
export const LOCALES = {
  "en-US": {},
  "es-ES": { captions: spanish },
  "es-MX": { captions: spanish.with(5, "apúntalo / al momento") },
};

// Letter spacing that suits each typeface at this size, in em.
export const FONTS = { Outfit: -0.02, Inter: -0.035, "Instrument Serif": -0.015 };

export const DEFAULTS = {
  order: "logos", gold: "gold", lists: "lists", links: "links",
  font: "Outfit", weight: 600, size: 4.8, align: "center", lower: true, ground: "first", frame: "iphone",
  captions: CAPTIONS.hook,
};

const safe = (text) => text.replace(/[&<>"]/g, (one) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[one]);
const part = (value) => `${(value * 100).toFixed(4)}%`;

export const names = (style) => ORDERS[style.order].map((shot, place) => `${place + 1}-${shot}`);
export const files = (style) => ORDERS[style.order].map((shot) => screenOf(shot, style));

// In parts of the canvas: over the caption, between it and the iPhone, and under the iPhone.
const SPACE = { top: 0.042, middle: 0.03, bottom: 0.036 };

// One picture, by its place. `screens` is the folder with the captures.
export function shot(place, style, { screens, frames = "frames", ext = "png", lang = "en" }) {
  const key = ORDERS[style.order][place], file = screenOf(key, style), frame = FRAMES[style.frame];
  const { w: W, h: H } = CANVAS;
  // Always room for two lines, so the iPhone is in the same place in the seven.
  const caption = (style.size * 2.1) / 100;
  const tall = 1 - SPACE.top - caption - SPACE.middle - SPACE.bottom;
  const wide = (tall * H * frame.w) / frame.h / W;
  const words = style.captions[SHOTS.indexOf(key)];
  const said = style.lower ? words.toLocaleLowerCase(lang) : words.charAt(0).toUpperCase() + words.slice(1);
  const ground = style.ground === "first" ? (place === 0 ? "teal" : "white") : style.ground;
  // An iPhone 13's screen is a touch shorter than the 17's: it stands on the bottom, unstretched,
  // and what's missing over it (4 points, plain ground) is its own first row, by a second copy.
  const screen = `left:${part(frame.x / frame.w)};top:${part(frame.y / frame.h)};width:${part(frame.sw / frame.w)};height:${part(frame.sh / frame.h)};border-radius:${part(frame.round)} / ${part((frame.round * frame.sw) / frame.sh)}`;
  return `<section class="shot" data-ground="${ground}" data-align="${style.align}"` +
    ` style="--size:${style.size};--weight:${style.weight};--font:'${style.font}';--spacing:${FONTS[style.font]}em">` +
    `<h1 lang="${lang}" style="top:${part(SPACE.top)};height:${part(caption)};--side:${part(Math.max(0.055, (1 - wide) / 2 + 0.01))}"><span>${said.split("/").map((line) => safe(line.trim())).join("<br>")}</span></h1>` +
    `<div class="phone" data-frame="${style.frame}" style="top:${part(1 - SPACE.bottom - tall)};height:${part(tall)};width:${part(wide)}">` +
    `<div class="screen" style="${screen}"><img src="${screens}/${file}.${ext}" alt="" class="under"><img src="${screens}/${file}.${ext}" alt=""></div>` +
    (frame.file ? `<img class="frame" src="${frames}/${frame.file}" alt="">` : "") + `</div></section>`;
}

// The line that's copied from the workshop. compose.sh takes it as it is.
export const line = (style) => `StoreShots(${JSON.stringify(Object.fromEntries(Object.keys(DEFAULTS).map((key) => [key, style[key]])))})`;
