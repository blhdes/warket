// Writes the page HyperFrames takes the pictures from, one per second.
//   node page.mjs <folder> '<style as JSON>' <locale>
import { readFileSync, writeFileSync } from "node:fs";
import { CANVAS, DEFAULTS, LOCALES, SHOTS, shot } from "./shots.js";

const [folder, json, locale = "en-US"] = process.argv.slice(2);
const style = { ...DEFAULTS, ...JSON.parse(json || "{}"), ...LOCALES[locale] };
const css = readFileSync(new URL("shots.css", import.meta.url), "utf8");
const clips = SHOTS.map((_, place) => `<div id="clip-${place}" class="clip" data-start="${place}" data-duration="1" data-track-index="0">${shot(place, style, { screens: "raw", frames: "frames", lang: locale })}</div>`).join("\n");
writeFileSync(`${folder}/index.html`, `<!doctype html><html lang="${locale}"><head><meta charset="utf-8"><style>
@font-face{font-family:"Instrument Serif";src:url("fonts/InstrumentSerif-Regular.ttf") format("truetype")}
*{margin:0;box-sizing:border-box} body{width:${CANVAS.w}px;height:${CANVAS.h}px;overflow:hidden}
#root{position:relative;width:${CANVAS.w}px;height:${CANVAS.h}px;overflow:hidden} .clip{position:absolute;inset:0}
${css}</style></head><body>
<div id="root" data-composition-id="main" data-no-timeline data-start="0" data-duration="${SHOTS.length}" data-width="${CANVAS.w}" data-height="${CANVAS.h}">
${clips}
</div></body></html>`);
console.log(SHOTS.map((_, second) => second + 0.5).join(","));
