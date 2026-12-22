// Draws the six goal pictures into Resources/. Run with: node Art/draw.mjs (needs Playwright).
// Each is 390 x 640 points. The top 150 stay pale and quiet, because the goal's name sits there.
import { createRequire } from "module";
import { fileURLToPath } from "url";
const { chromium } = createRequire("/")("playwright");
const grad = (id, a, b) => `<linearGradient id="${id}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${a}"/><stop offset="1" stop-color="${b}"/></linearGradient>`;
const range = (n, f) => Array.from({ length: n }, (_, i) => f(i)).join("");

const weekend = `<defs>${grad("sky", "#62b3e0", "#d6eef2")}${grad("sea", "#1c7fa8", "#4cc0c4")}${grad("sand", "#f4d79a", "#e3b569")}</defs>
<rect width="390" height="640" fill="url(#sky)"/><circle cx="300" cy="196" r="38" fill="#fff3c4"/>
<g fill="#fff" opacity=".9"><path d="M30 246q8-26 36-22 14-24 42-10 26-8 32 18 18 0 18 14z"/><path d="M196 268q6-18 26-15 12-16 32-6 20-4 24 12 12 0 12 9z"/></g>
<path d="M0 352C40 322 78 316 120 334S190 348 236 382H0Z" fill="#7fa9a0"/><path d="M390 280C340 268 304 286 280 316S236 366 210 384H390Z" fill="#5d9a62"/><path d="M390 322C356 322 330 342 316 362L300 384H390Z" fill="#e6ece6"/><path d="M390 350C368 350 350 364 342 384H390Z" fill="#b9c8c2"/>
<path d="M318 284h26v-22h-26z" fill="#fff"/><path d="M313 263l18-15 18 15z" fill="#c9472f"/><path d="M327 284v-11h8v11z" fill="#2f5d73"/>
<rect y="382" width="390" height="200" fill="url(#sea)"/><g stroke="#ffffffaa" stroke-width="3" stroke-linecap="round"><path d="M40 426h46M246 442h60M66 474h36M322 420h34M22 512h58M270 508h34"/></g>
<path d="M112 452h100l-17 27h-66z" fill="#c9472f"/><path d="M112 452h100l-5 9h-90z" fill="#fff"/><path d="M162 447V326l54 106z" fill="#fff"/><path d="M155 447V344l-39 88z" fill="#ffe08a"/><path d="M158.500 452V320" stroke="#5b3a22" stroke-width="5"/>
<path d="M0 556C70 534 130 550 200 562S330 586 390 558V640H0Z" fill="#fff"/><path d="M0 568C70 546 130 562 200 574S330 598 390 570V640H0Z" fill="url(#sand)"/>`;

const concert = `<defs>${grad("dusk", "#fbd3c1", "#f58f7c")}${grad("beam", "#fff6c2", "#ffd34d")}</defs>
<rect width="390" height="640" fill="url(#dusk)"/>
<g opacity=".55" fill="url(#beam)"><path d="M88 222L-90 640H30Z"/><path d="M150 222L62 640H200Z"/><path d="M240 222L190 640H328Z"/><path d="M302 222L360 640H480Z"/></g>
<path d="M40 210Q195 140 350 210V232H40Z" fill="#5b2a6e"/><path d="M40 210Q195 140 350 210V217Q195 148 40 217Z" fill="#8a4aa0"/>
<path d="M50 232h14v230H50zM326 232h14v230h-14z" fill="#43205a"/><g stroke="#8a4aa0" stroke-width="2.500">${range(8, (i) => `<path d="M50 ${236 + i * 28}l14 26M326 ${262 + i * 28}l14 -26"/>`)}</g>
<g fill="#ffd34d">${[88, 150, 240, 302].map((x) => `<circle cx="${x}" cy="230" r="9"/>`).join("")}</g>
<rect x="30" y="440" width="330" height="60" fill="#43205a"/><rect x="30" y="440" width="330" height="9" fill="#8a4aa0"/>
<g fill="#2b1440"><rect x="74" y="374" width="38" height="66" rx="4"/><rect x="278" y="374" width="38" height="66" rx="4"/></g><g fill="#5b2a6e">${[93, 297].map((x) => `<circle cx="${x}" cy="391" r="9"/><circle cx="${x}" cy="419" r="13"/>`).join("")}</g>
<g><path d="M181 440l5-62h20l5 62h-11l-4-40-4 40z" fill="#22509a"/><path d="M180 332q15-9 31 0l4 50h-39z" fill="#e8442f"/><path d="M183 334l-28-32 8-7 28 28z" fill="#e8442f"/><path d="M155 302l-7-9 7-6 8 8z" fill="#c98058"/><path d="M208 336l16 22-17 6-5-14z" fill="#e8442f"/><circle cx="196" cy="312" r="14" fill="#c98058"/><path d="M181 313q-3-22 16-21 18 1 14 21-6-10-15-10t-15 10z" fill="#2b1440"/><path d="M207 322l11 7" stroke="#2b1440" stroke-width="6" stroke-linecap="round"/><path d="M203 350l14-19" stroke="#c98058" stroke-width="7" stroke-linecap="round"/></g>
<g fill="#6d2f6b">${range(11, (i) => `<circle cx="${8 + i * 38}" cy="${520 + (i % 3) * 7}" r="17"/><path d="M${-16 + i * 38} 640v-88q24-24 48 0v88z"/>`)}</g>
<g fill="#33154a">${range(8, (i) => `<circle cx="${22 + i * 50}" cy="${566 + (i % 2) * 12}" r="22"/><path d="M${-10 + i * 50} 640v-42q32-26 64 0v42z"/>`)}</g>
<g stroke="#33154a" stroke-width="13" stroke-linecap="round" fill="none"><path d="M54 610L38 514M140 612l14-100M262 612l-12-104M338 612l16-96"/></g>`;

const headphones = `<defs>${grad("wall", "#fbe3a2", "#f6c75f")}</defs>
<rect width="390" height="640" fill="url(#wall)"/><rect y="500" width="390" height="140" fill="#1f6b75"/><rect y="500" width="390" height="9" fill="#3f929b"/>
<ellipse cx="212" cy="532" rx="140" ry="15" fill="#13505a"/>
<path d="M181 210h28v300h-28z" fill="#b9793a"/><path d="M181 210h9v300h-9z" fill="#d79a58"/><path d="M128 508h134q12 0 12 14v6H116v-6q0-14 12-14z" fill="#9b6029"/><path d="M128 508h134q9 0 11 8H117q2-8 11-8z" fill="#c98946"/><path d="M160 224q35-26 70 0l-6 18q-29-18-58 0z" fill="#9b6029"/>
<path d="M88 382V330C88 170 302 170 302 330V382" fill="none" stroke="#d8361f" stroke-width="30" stroke-linecap="round"/><path d="M80 370V328C82 238 134 200 196 200" fill="none" stroke="#f4664b" stroke-width="6" stroke-linecap="round"/>
<path d="M128 262Q195 196 262 262" fill="none" stroke="#7c1a10" stroke-width="13" stroke-linecap="round"/>
<path d="M76 344h24v52H76zM290 344h24v52h-24z" fill="#cfd6d8"/>
<g><rect x="54" y="366" width="60" height="112" rx="29" fill="#d8361f"/><path d="M62 392q3-20 18-23v106q-15-4-18-24z" fill="#f4664b"/><rect x="102" y="372" width="32" height="100" rx="15" fill="#33211c"/><rect x="104" y="380" width="8" height="84" rx="4" fill="#5b4038"/></g>
<g><rect x="276" y="366" width="60" height="112" rx="29" fill="#b92a16"/><path d="M282 392q2-18 12-22v102q-10-4-12-22z" fill="#d8361f"/><rect x="256" y="372" width="32" height="100" rx="15" fill="#33211c"/><rect x="258" y="380" width="8" height="84" rx="4" fill="#5b4038"/></g>`;

const shoes = `<defs>${grad("wall", "#cfe9e4", "#8ccfc3")}</defs>
<rect width="390" height="640" fill="url(#wall)"/><rect y="520" width="390" height="120" fill="#f0a13a"/><rect y="520" width="390" height="8" fill="#f8bf6d"/>
<path d="M56 560h290l-14-10H78z" fill="#c97d1f"/>
<rect x="62" y="430" width="268" height="122" fill="#274b8f"/><rect x="62" y="430" width="268" height="34" fill="#3b67b8"/><rect x="62" y="462" width="268" height="5" fill="#1b3568"/><rect x="150" y="488" width="92" height="36" rx="18" fill="#fff"/><path d="M170 512l18-12 14 7 20-10" fill="none" stroke="#274b8f" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/>
<g transform="translate(0 6)"><path d="M70 412Q64 396 74 392H334Q346 394 342 410Q338 426 318 426H92Q74 426 70 412Z" fill="#fff"/><path d="M70 412Q74 426 92 426H318Q338 426 342 410Q330 416 310 416H92Q78 416 70 412Z" fill="#d5dbe0"/>
<path d="M76 394Q66 340 82 284Q88 268 104 276Q124 290 150 278Q160 272 168 282L222 338Q248 354 292 358Q338 364 340 394Z" fill="#f04e37"/>
<path d="M76 394Q66 340 82 284Q86 272 97 273Q88 330 100 394Z" fill="#c93520"/><path d="M340 394Q338 364 292 358Q276 370 272 394Z" fill="#fff"/><path d="M340 394Q338 374 318 364Q306 376 304 394Z" fill="#e4e8ea"/>
<path d="M104 276Q124 290 150 278Q160 272 168 282L176 290Q142 312 100 294Q98 282 104 276Z" fill="#7c1a10"/>
<path d="M126 388Q150 332 196 372Q222 392 256 372Q222 410 184 390Q152 374 126 388Z" fill="#fff"/>
<g stroke="#fff" stroke-width="7" stroke-linecap="round"><path d="M168 304l22-13M184 320l22-13M200 335l22-13M218 347l21-13"/></g></g>`;

const coat = `<defs>${grad("wall", "#f7d9dc", "#eeb0b6")}</defs>
<rect width="390" height="640" fill="url(#wall)"/><rect y="560" width="390" height="80" fill="#8c4a3c"/><rect y="560" width="390" height="8" fill="#b06a58"/>
<rect x="0" y="172" width="390" height="13" rx="0" fill="#5a3a2e"/><rect x="0" y="172" width="390" height="4" fill="#86604f"/>
<path d="M195 214V198q0-9 8-12 9-4 7-14t-14-9-13 12" fill="none" stroke="#4b5258" stroke-width="6" stroke-linecap="round"/>
<path d="M195 210L108 252q-6 8 4 8H278q10 0 4-8Z" fill="#c98946"/>
<path d="M104 262Q88 268 80 296L54 468Q52 480 64 482L92 486Q102 486 104 476L116 372L104 548Q104 556 112 556H278Q286 556 286 548L274 372L286 476Q288 486 298 486L326 482Q338 480 336 468L310 296Q302 268 286 262L228 238H162Z" fill="#e0a02a"/>
<path d="M104 262Q88 268 80 296L54 468Q52 480 64 482L78 484L106 300Z" fill="#f3bd4e"/><path d="M286 262Q302 268 310 296L336 468Q338 480 326 482L312 484L284 300Z" fill="#bd8118"/>
<path d="M195 300L188 556H278Q286 556 286 548L274 372V262L240 244Z" fill="#cf9020"/>
<path d="M162 238L195 304L228 238Q195 226 162 238Z" fill="#7a2436"/><path d="M162 238L195 304L172 330L138 262L146 246Z" fill="#f7cb68"/><path d="M228 238L195 304L218 330L252 262L244 246Z" fill="#e8ad3a"/>
<path d="M194 306L189 556" stroke="#9c6810" stroke-width="3"/><g fill="#6b3d17">${range(4, (i) => `<circle cx="174" cy="${352 + i * 48}" r="7"/><circle cx="214" cy="${352 + i * 48}" r="7"/>`)}</g>
<path d="M118 440h42v11h-42zM230 440h42v11h-42z" fill="#a8720f"/><path d="M64 452l36 6-2 12-36-6zM326 452l-36 6 2 12 36-6z" fill="#a8720f"/>`;

const bag = `<defs>${grad("wall", "#dcebd0", "#a9cf95")}${grad("hide", "#c4622d", "#a54a1c")}</defs>
<rect width="390" height="640" fill="url(#wall)"/><rect y="516" width="390" height="124" fill="#2f5d73"/><rect y="516" width="390" height="8" fill="#5488a0"/>
<ellipse cx="204" cy="548" rx="156" ry="15" fill="#214658"/>
<path d="M136 318C130 176 260 176 254 318" fill="none" stroke="#7d3412" stroke-width="15" stroke-linecap="round"/><path d="M136 318C130 176 260 176 254 318" transform="translate(-3 -2)" fill="none" stroke="#b5622f" stroke-width="4" stroke-dasharray="150 900"/>
<path d="M82 316Q84 302 98 302H292Q306 302 308 316L334 526Q336 546 316 546H74Q54 546 56 526Z" fill="url(#hide)"/><path d="M82 316Q84 302 98 302H112L88 546H74Q54 546 56 526Z" fill="#dc8049"/>
<path d="M78 344L82 316Q84 302 98 302H292Q306 302 308 316L312 344Q306 432 240 438H150Q84 432 78 344Z" fill="#8f3d15"/><path d="M80 332L82 316Q84 302 98 302H292Q306 302 308 316L310 332Q302 420 238 426H152Q88 420 80 332Z" fill="#d06d36"/>
<path d="M92 340Q102 408 156 414H234Q288 408 298 340" fill="none" stroke="#f3c199" stroke-width="2.500" stroke-dasharray="8 6"/><path d="M72 526H318" stroke="#e39c6b" stroke-width="2.500" stroke-dasharray="8 6"/>
<rect x="172" y="402" width="46" height="50" rx="8" fill="#f2c24a"/><path d="M172 410q0-8 8-8h30q8 0 8 8z" fill="#ffe08a"/><rect x="190" y="420" width="10" height="20" rx="5" fill="#7d3412"/>
<g fill="#f2c24a"><circle cx="136" cy="318" r="9"/><circle cx="254" cy="318" r="9"/></g>
<path d="M254 322l22 40" stroke="#7d3412" stroke-width="4"/><path d="M268 356l22-8 20 48-26 10z" fill="#e8442f"/><circle cx="281" cy="361" r="3.500" fill="#fff"/>`;

const art = { weekend, concert, headphones, shoes, coat, bag };
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 390, height: 640 }, deviceScaleFactor: 3 });
for (const [name, svg] of Object.entries(art)) {
  await page.setContent(`<body style="margin:0"><svg width="390" height="640" viewBox="0 0 390 640" style="display:block">${svg}</svg>`);
  await page.screenshot({ path: fileURLToPath(new URL(`../Resources/goal-${name}.png`, import.meta.url)) });
}
await browser.close();
