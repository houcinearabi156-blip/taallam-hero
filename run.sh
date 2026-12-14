#!/usr/bin/env bash
set -e

node << 'EOF'
const fs = require('fs');

function patchFile(filePath, updater) {
  if (!fs.existsSync(filePath)) {
    console.log('Skip (not found):', filePath);
    return;
  }
  const src = fs.readFileSync(filePath, 'utf8');
  const next = updater(src);
  if (next !== src) {
    fs.writeFileSync(filePath, next, 'utf8');
    console.log('Updated:', filePath);
  } else {
    console.log('No matching pattern in:', filePath);
  }
}

// 1. رفع حدود الدقة (4K) ومعدل الإطارات (60fps) في src/App.tsx
patchFile('src/App.tsx', (src) => {
  let out = src;
  // السماح برفع pixelRatio حتى 3 أو 4 حسب دعم المتصفح
  out = out.replace(/Math\.min\(window\.devicePixelRatio\s*\|\|\s*1,\s*[0-9.]+\)/g, 'Math.min(window.devicePixelRatio || 1, 4)');
  out = out.replace(/setPixelRatio\([^)]*\)/g, 'setPixelRatio(Math.min(window.devicePixelRatio || 1, 4))');
  // رفع سقف الدقة / الـ cap إن وُجد
  out = out.replace(/(max(?:Dpr|PixelRatio|Scale|Width|Height)\s*[:=]\s*)(?:1\.5|2|1280|1920)/g, (_, p1) => {
    if (/Width/i.test(p1)) return p1 + '3840';
    if (/Height/i.test(p1)) return p1 + '2160';
    return p1 + '4';
  });
  // رفع معدل الإطارات المستهدف إلى 60fps إن كان مقيداً بـ 24 أو 30
  out = out.replace(/(targetFps|maxFps|fps)\s*[:=]\s*(?:24|30)\b/gi, '$1: 60');
  return out;
});

// 2. تحديث أي إعدادات للجودة أو الإطارات في public/js إن وُجدت
if (fs.existsSync('public/js')) {
  for (const name of fs.readdirSync('public/js')) {
    if (!name.endsWith('.js')) continue;
    patchFile('public/js/' + name, (src) => {
      let out = src;
      out = out.replace(/Math\.min\(window\.devicePixelRatio\s*\|\|\s*1,\s*[0-9.]+\)/g, 'Math.min(window.devicePixelRatio || 1, 4)');
      out = out.replace(/(targetFps|maxFps|fps)\s*[:=]\s*(?:24|30)\b/gi, '$1: 60');
      return out;
    });
  }
}

// 3. حقن ضبط 4K و 60fps مباشرة في index.html كضمان إضافي للـ renderer والـ loop
patchFile('index.html', (src) => {
  if (src.includes('__TAALLAM_4K_60FPS__')) return src;
  const snippet = `
  <script id="__TAALLAM_4K_60FPS__">
    (function () {
      const MAX_W = 3840, MAX_H = 2160;
      const origRAF = window.requestAnimationFrame.bind(window);
      let lastTime = 0;
      const frameInterval = 1000 / 60;

      // تعزيز دقة أي canvas ثلاثي الأبعاد حتى حد 4K مع الحفاظ على الأبعاد المنطقية
      const origGetContext = HTMLCanvasElement.prototype.getContext;
      HTMLCanvasElement.prototype.getContext = function (type, attrs) {
        if (type === 'webgl' || type === 'webgl2' || type === 'experimental-webgl') {
          attrs = Object.assign({}, attrs, { powerPreference: 'high-performance', antialias: true });
          const rect = this.getBoundingClientRect ? this.getBoundingClientRect() : null;
          if (rect && rect.width > 0 && rect.height > 0) {
            const dpr = Math.min(window.devicePixelRatio || 1, 4);
            const targetW = Math.min(Math.round(rect.width * dpr), MAX_W);
            const targetH = Math.min(Math.round(rect.height * dpr), MAX_H);
            if (targetW > this.width) this.width = targetW;
            if (targetH > this.height) this.height = targetH;
          }
        }
        return origGetContext.call(this, type, attrs);
      };

      // ضبط إيقاع الإطارات عند 60fps
      window.requestAnimationFrame = function (cb) {
        return origRAF(function (now) {
          if (!lastTime || now - lastTime >= frameInterval * 0.85) {
            lastTime = now;
            cb(now);
          } else {
            origRAF(function (nextNow) {
              lastTime = nextNow;
              cb(nextNow);
            });
          }
        });
      };
    })();
  </script>`;
  return src.includes('</head>') ? src.replace('</head>', snippet + '\n</head>') : src + snippet;
});

console.log('4K & 60fps settings applied.');
EOF
