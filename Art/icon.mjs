// Draws the app icon: a doorstop wedged under a door. Run with: node Art/icon.mjs
import { createRequire } from 'node:module';
const { chromium } = createRequire(import.meta.url)('playwright');
const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
<rect width="1024" height="1024" fill="#FFC52E"/>
<rect y="812" width="1024" height="212" fill="#EDA91A"/>
<path d="M0 0H452V694H0Z" fill="#12232B"/>
<path d="M390 0H452V694H390Z" fill="#2B4450"/>
<rect x="196" y="330" width="146" height="40" rx="20" fill="#FFC52E"/>
<path d="M222 812 V792 Q222 780 233 776 L836 520 Q892 498 892 556 V812Z" fill="#E8432B"/>
<path d="M738 562 L836 520 Q892 498 892 556 V812 H738Z" fill="#C2301B"/>
</svg>`;
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1024, height: 1024 } });
await page.setContent(`<body style="margin:0">${svg}</body>`);
await page.screenshot({ path: process.argv[2] });
await browser.close();
