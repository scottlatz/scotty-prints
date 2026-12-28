'use strict';

const $ = (id) => document.getElementById(id);

const ICONS = {
  grid: 'M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z',
  photo: 'M3 5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2zM3 16l5-5 4 4 3-3 6 6M15.5 8.5h.01',
  share: 'M12 15V3m-4 4 4-4 4 4M5 13v6a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2v-6',
  download: 'M12 3v12m-5-5 5 5 5-5M4 17v2a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-2',
  plus: 'M12 5v14M5 12h14',
  rotate: 'M21 12a9 9 0 1 1-2.64-6.36M21 3v6h-6',
  eye: 'M2 12s3.8-7 10-7 10 7 10 7-3.8 7-10 7S2 12 2 12zM12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6z',
  trash: 'M4 6h16M9 6V4a1 1 0 0 1 1-1h4a1 1 0 0 1 1 1v2M6 6l1 13a2 2 0 0 0 2 2h6a2 2 0 0 0 2-2l1-13',
};

function iconMarkup(name) {
  return `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="${ICONS[name]}"/></svg>`;
}

document.querySelectorAll('[data-icon]').forEach((el) => {
  el.innerHTML = iconMarkup(el.dataset.icon);
});

const PROCESSES = [
  { id: 'natural', name: 'Natural', short: 'NAT', note: 'True color' },
  { id: 'silver', name: 'Tri-X B&W', short: 'TX4', note: 'Silver gelatin' },
  { id: 'warmtone', name: 'Warmtone', short: 'WTN', note: 'Fiber B&W' },
  { id: 'portra', name: 'Portra', short: 'P400', note: 'Warm pastel' },
  { id: 'cinestill', name: '800T', short: '800T', note: 'Tungsten teal' },
  { id: 'sepia', name: 'Sepia', short: 'SEP', note: 'Sulfide bath' },
  { id: 'cyanotype', name: 'Cyanotype', short: 'CYN', note: 'Prussian sun' },
  { id: 'eink', name: 'E-Ink 4C', short: 'EINK', note: '4-color dither' },
];

const FRAMES = [
  { id: 'instant', name: 'Instant', note: '1200×1380' },
  { id: 'film', name: '35mm Film', note: 'Rebate edge' },
  { id: 'mat', name: 'Gallery Mat', note: 'Bevel plate' },
  { id: 'borderless', name: 'Borderless', note: 'Full bleed' },
];

const DEFAULT_RECIPE = {
  process: 'natural',
  exposure: 0,
  contrast: 2.5,
  highlights: 0,
  shadows: 0,
  warmth: 0,
  grain: 12,
  vignette: 10,
};

const EINK_PALETTES = {
  bw: [
    [30, 32, 30],     // Black
    [248, 244, 226],  // Warm white
  ],
  bwr: [
    [30, 32, 30],
    [248, 244, 226],
    [199, 46, 31],    // Oxide red
  ],
  bwry: [
    [30, 32, 30],
    [248, 244, 226],
    [250, 198, 48],   // Mustard yellow
    [199, 46, 31],    // Oxide red
  ],
  spectra6: [
    [25, 25, 25],
    [244, 242, 236],
    [242, 202, 42],
    [196, 42, 30],
    [36, 78, 168],
    [46, 128, 68],
  ],
};

const PALETTE_LABELS = {
  bw: 'Mono (B&W)',
  bwr: '3-Color (BWR)',
  bwry: '4-Color (BWRY)',
  spectra6: '6-Color (Spectra 6)',
};

const RFID_FRAMES = [
  { id: 'vidabay-400', label: 'VidaBay Snap (400×400 BWRY)', width: 400, height: 400, palette: 'bwry' },
  { id: 'vidabay-240', label: 'VidaBay Legacy (240×240 BWRY)', width: 240, height: 240, palette: 'bwry' },
  { id: 'gooddisplay-154-bwry', label: 'Good Display / Hipoink 1.54" (200×200 BWRY)', width: 200, height: 200, palette: 'bwry' },
  { id: 'xteink-253-bwry', label: 'Xteink / Hipoink 2.53" (428×428 BWRY)', width: 428, height: 428, palette: 'bwry' },
  { id: 'reink-370-bwry', label: 'Reink Case C1 3.7" (240×416 BWRY)', width: 240, height: 416, palette: 'bwry' },
  { id: 'ezsign-213-bwry', label: 'EZ Sign 2.13" (250×122 BWRY)', width: 250, height: 122, palette: 'bwry' },
  { id: 'ezsign-290-bwry', label: 'EZ Sign 2.9" (296×128 BWRY)', width: 296, height: 128, palette: 'bwry' },
  { id: 'ezsign-420-bwry', label: 'EZ Sign 4.2" (400×300 BWRY)', width: 400, height: 300, palette: 'bwry' },
  { id: 'gooddisplay-360-s6', label: 'Good Display 3.6" Spectra 6 (400×600 6-Color)', width: 400, height: 600, palette: 'spectra6' },
  { id: 'waveshare-154-bwry', label: 'Waveshare 1.54" Keychain (200×200 BWRY)', width: 200, height: 200, palette: 'bwry' },
  { id: 'waveshare-270', label: 'Waveshare 2.7" (176×264 B&W)', width: 176, height: 264, palette: 'bw' },
  { id: 'waveshare-420', label: 'Waveshare 4.2" (400×300 B&W)', width: 400, height: 300, palette: 'bw' },
];

function clampByte(v) {
  return v < 0 ? 0 : v > 255 ? 255 : v;
}

/**
 * Clamped serpentine Floyd-Steinberg dithering for BW, BWR, BWRY, or Spectra 6 e-ink palettes.
 * Accepts boolean `mono` or palette ID string ('bw', 'bwr', 'bwry', 'spectra6').
 */
function ditherEInk(data, width, height, paletteOrMono) {
  const paletteKey = typeof paletteOrMono === 'string'
    ? (EINK_PALETTES[paletteOrMono] ? paletteOrMono : 'bwry')
    : (paletteOrMono ? 'bw' : 'bwry');
  const palette = EINK_PALETTES[paletteKey];
  const work = Float32Array.from(data);
  const damping = 0.85;

  for (let y = 0; y < height; y++) {
    const leftToRight = (y & 1) === 0;
    const xStart = leftToRight ? 0 : width - 1;
    const xEnd = leftToRight ? width : -1;
    const step = leftToRight ? 1 : -1;

    for (let x = xStart; x !== xEnd; x += step) {
      const idx = (y * width + x) * 4;
      const r = clampByte(work[idx]);
      const g = clampByte(work[idx + 1]);
      const b = clampByte(work[idx + 2]);

      let best = palette[0];
      let bestDist = Infinity;
      for (let p = 0; p < palette.length; p++) {
        const c = palette[p];
        const dr = r - c[0];
        const dg = g - c[1];
        const db = b - c[2];
        const dist = dr * dr * 0.3 + dg * dg * 0.55 + db * db * 0.15;
        if (dist < bestDist) {
          bestDist = dist;
          best = c;
        }
      }

      data[idx] = best[0];
      data[idx + 1] = best[1];
      data[idx + 2] = best[2];
      data[idx + 3] = 255;

      const er = ((r - best[0]) * damping) / 16;
      const eg = ((g - best[1]) * damping) / 16;
      const eb = ((b - best[2]) * damping) / 16;

      const distribute = (nx, ny, weight) => {
        if (nx < 0 || nx >= width || ny >= height) return;
        const nIdx = (ny * width + nx) * 4;
        work[nIdx] = clampByte(work[nIdx] + er * weight);
        work[nIdx + 1] = clampByte(work[nIdx + 1] + eg * weight);
        work[nIdx + 2] = clampByte(work[nIdx + 2] + eb * weight);
      };

      distribute(x + step, y, 7);
      distribute(x - step, y + 1, 3);
      distribute(x, y + 1, 5);
      distribute(x + step, y + 1, 1);
    }
  }
}

// Deterministic noise table so adjusting exposure/contrast never causes grain flicker
const GRAIN_SIZE = 256;
const GRAIN_LUT = (() => {
  const arr = new Float32Array(GRAIN_SIZE * GRAIN_SIZE);
  let seed = 0x51a9d7;
  for (let i = 0; i < arr.length; i++) {
    seed = (seed * 1664525 + 1013904223) >>> 0;
    const u1 = ((seed & 0xffff) / 65535) - 0.5;
    seed = (seed * 1664525 + 1013904223) >>> 0;
    const u2 = ((seed & 0xffff) / 65535) - 0.5;
    arr[i] = (u1 + u2) * 1.15;
  }
  return arr;
})();

function mix3(a, b, t) {
  return [
    a[0] + (b[0] - a[0]) * t,
    a[1] + (b[1] - a[1]) * t,
    a[2] + (b[2] - a[2]) * t,
  ];
}

function applyDarkroomPixels(imageData, recipe, compareOriginal) {
  const { data, width, height } = imageData;
  if (compareOriginal) return;

  const isEink = recipe.process === 'eink';
  const evGain = Math.pow(2, recipe.exposure);
  // Multigrade contrast: G2.5 is neutral (1.0); G0 softer, G5 punchier
  const contrastFactor = Math.max(0.45, 1 + (recipe.contrast - 2.5) * 0.24);
  const hlAmt = recipe.highlights / 100;
  const shAmt = recipe.shadows / 100;
  const warmth = recipe.warmth / 100;
  const grainAmp = (recipe.process === 'silver' ? recipe.grain + 12 : recipe.grain) * 0.58;
  const vigAmt = recipe.vignette / 100;

  const proc = recipe.process;
  const halfW = width * 0.5;
  const halfH = height * 0.5;
  const maxR2 = halfW * halfW + halfH * halfH;

  for (let y = 0; y < height; y++) {
    const dy = y - halfH;
    const dy2 = dy * dy;
    const grainRow = (y % GRAIN_SIZE) * GRAIN_SIZE;

    for (let x = 0; x < width; x++) {
      const i = (y * width + x) * 4;
      let r = data[i] / 255;
      let g = data[i + 1] / 255;
      let b = data[i + 2] / 255;

      // 1. Exposure EV
      r *= evGain;
      g *= evGain;
      b *= evGain;

      // 2. Shadows & highlights recovery / boost
      const lumPre = 0.299 * r + 0.587 * g + 0.114 * b;
      const shMask = Math.pow(Math.max(0, 1 - Math.min(1, lumPre)), 1.7);
      const hlMask = Math.pow(Math.max(0, Math.min(1, lumPre)), 1.7);
      const toneShift = shAmt * 0.28 * shMask + hlAmt * 0.26 * hlMask;
      r += toneShift;
      g += toneShift;
      b += toneShift;

      // 3. White balance warmth
      if (warmth !== 0) {
        r += warmth * 0.11;
        g += warmth * 0.02;
        b -= warmth * 0.12;
      }

      // 4. Multigrade contrast curve around mid-gray
      r = (r - 0.5) * contrastFactor + 0.5;
      g = (g - 0.5) * contrastFactor + 0.5;
      b = (b - 0.5) * contrastFactor + 0.5;

      // Clamp gently before chemical stock mapping
      r = r < 0 ? 0 : r > 1 ? 1 : r;
      g = g < 0 ? 0 : g > 1 ? 1 : g;
      b = b < 0 ? 0 : b > 1 ? 1 : b;

      // 5. Film stock / chemical bath mapping
      if (proc === 'natural') {
        // Subtle film roll-off at top and bottom
        r = r * 0.96 + 0.02;
        g = g * 0.96 + 0.02;
        b = b * 0.96 + 0.02;
      } else if (proc === 'silver') {
        const yMono = 0.26 * r + 0.62 * g + 0.12 * b;
        // Classic Tri-X S-curve
        const curved = yMono * yMono * (3 - 2 * yMono);
        const m = 0.025 + curved * 0.95;
        r = m;
        g = m;
        b = m * 0.99;
      } else if (proc === 'warmtone') {
        const yMono = 0.30 * r + 0.59 * g + 0.11 * b;
        const curved = Math.min(1, Math.max(0, yMono * 0.94 + 0.035));
        const rgb = mix3([0.085, 0.072, 0.062], [0.97, 0.935, 0.87], curved);
        r = rgb[0];
        g = rgb[1];
        b = rgb[2];
      } else if (proc === 'portra') {
        const l = 0.299 * r + 0.587 * g + 0.114 * b;
        // Soft pastel saturation, warm highlights, gently lifted shadows
        r = l + (r - l) * 0.88 + 0.035 + 0.03 * l;
        g = l + (g - l) * 0.9 + 0.022;
        b = l + (b - l) * 0.82 + 0.025 - 0.02 * l;
      } else if (proc === 'cinestill') {
        const l = 0.299 * r + 0.587 * g + 0.114 * b;
        const sh = Math.max(0, 1 - l * 1.4);
        const hl = Math.max(0, l * 1.3 - 0.3);
        r = r * 0.95 - sh * 0.07 + hl * 0.11;
        g = g * 0.97 + sh * 0.035 + hl * 0.02;
        b = b * 0.98 + sh * 0.12 - hl * 0.075;
      } else if (proc === 'sepia') {
        const yMono = 0.3 * r + 0.59 * g + 0.11 * b;
        const rgb = mix3([0.11, 0.07, 0.04], [0.95, 0.86, 0.72], yMono);
        r = rgb[0];
        g = rgb[1];
        b = rgb[2];
      } else if (proc === 'cyanotype') {
        const yMono = 0.28 * r + 0.6 * g + 0.12 * b;
        const curved = Math.pow(yMono, 0.92);
        const rgb = mix3([0.059, 0.173, 0.298], [0.957, 0.941, 0.894], curved);
        r = rgb[0];
        g = rgb[1];
        b = rgb[2];
      }

      // 6. Enlarger lens vignette
      if (vigAmt > 0) {
        const dx = x - halfW;
        const dist2 = (dx * dx + dy2) / maxR2;
        const falloff = 1 - vigAmt * 0.62 * Math.pow(dist2, 1.35);
        r *= falloff;
        g *= falloff;
        b *= falloff;
      }

      // 7. Film grain
      let gr = 0;
      if (!isEink && grainAmp > 0) {
        gr = (GRAIN_LUT[grainRow + (x % GRAIN_SIZE)] * grainAmp) / 255;
      }

      data[i] = clampByte(Math.round((r + gr) * 255));
      data[i + 1] = clampByte(Math.round((g + gr) * 255));
      data[i + 2] = clampByte(Math.round((b + gr) * 255));
      data[i + 3] = 255;
    }
  }

  if (isEink) {
    // Process on a low-resolution grid inside the canvas, then crisp-upscale for tactile e-ink look
    const grid = 240;
    const temp = document.createElement('canvas');
    temp.width = grid;
    temp.height = grid;
    const tctx = temp.getContext('2d');
    const src = document.createElement('canvas');
    src.width = width;
    src.height = height;
    src.getContext('2d').putImageData(imageData, 0, 0);
    tctx.drawImage(src, 0, 0, grid, grid);
    const tiny = tctx.getImageData(0, 0, grid, grid);
    ditherEInk(tiny.data, grid, grid, false);
    tctx.putImageData(tiny, 0, 0);

    const out = document.createElement('canvas');
    out.width = width;
    out.height = height;
    const octx = out.getContext('2d');
    octx.imageSmoothingEnabled = false;
    octx.drawImage(temp, 0, 0, width, height);
    const result = octx.getImageData(0, 0, width, height);
    data.set(result.data);
  }
}

/* Application State */

const canvas = $('frame');
const ctx = canvas.getContext('2d');
const captionInput = $('caption');
const previewCanvas = document.createElement('canvas');
const previewCtx = previewCanvas.getContext('2d', { willReadFrequently: true });
const workCanvas = document.createElement('canvas');
const workCtx = workCanvas.getContext('2d');

const state = {
  mode: 'start',
  source: null,
  sourceThumb: null,
  x: 0,
  y: 0,
  zoom: 1,
  rotation: 0,
  fit: false,
  frame: 'instant',
  recipe: { ...DEFAULT_RECIPE },
  compareOriginal: false,
  output: null,
  outputMeta: null,
  canEditSource: false,
  proofMono: false,
  proofFrameId: 'vidabay-400',
  serial: 0,
  rafId: 0,
  toastTimer: 0,
  bathTimers: [],
  activeObjectUrls: [],
  readyBlobUrl: null,
  lastContactCount: 0,
};

let pointers = new Map();
let panAnchor = null;
let pinchAnchor = null;

function notify(msg) {
  const el = $('toast');
  el.textContent = msg;
  el.hidden = false;
  clearTimeout(state.toastTimer);
  state.toastTimer = setTimeout(() => {
    el.hidden = true;
  }, 2600);
}

function getProcess(id) {
  return PROCESSES.find((p) => p.id === id) || PROCESSES[0];
}

function getFrame(id) {
  return FRAMES.find((f) => f.id === id) || FRAMES[0];
}

function formatEV(v) {
  return `${v >= 0 ? '+' : ''}${Number(v).toFixed(1)} EV`;
}

function formatContrast(v) {
  return `G${Number(v).toFixed(1).replace(/\.0$/, '')}`;
}

function updateReadout() {
  const proc = getProcess(state.recipe.process);
  const parts = [
    proc.short,
    formatEV(state.recipe.exposure),
    formatContrast(state.recipe.contrast),
    `${state.zoom.toFixed(1)}×`,
  ];
  if (state.rotation) parts.push(`${state.rotation}°`);
  $('recipeReadout').textContent = parts.join(' · ');
  $('plateMeta').textContent = `${proc.name} · ${formatEV(state.recipe.exposure)}`;
}

function updateCaptionSize() {
  const len = Math.max(1, Array.from(captionInput.value).length);
  if (state.frame === 'film') {
    captionInput.style.fontSize = `max(16px, ${Math.min(4.1, 108 / len).toFixed(2)}cqw)`;
  } else if (state.frame === 'mat') {
    captionInput.style.fontSize = `max(16px, ${Math.min(5.2, 118 / len).toFixed(2)}cqw)`;
  } else {
    captionInput.style.fontSize = `max(16px, ${Math.min(6.8, 142 / len).toFixed(2)}cqw)`;
  }
}

function syncControlsUI() {
  $('dialExposure').value = state.recipe.exposure;
  $('valExposure').textContent = formatEV(state.recipe.exposure);
  $('dialContrast').value = state.recipe.contrast;
  $('valContrast').textContent = formatContrast(state.recipe.contrast);
  $('dialHighlights').value = state.recipe.highlights;
  $('valHighlights').textContent = state.recipe.highlights > 0 ? `+${state.recipe.highlights}` : `${state.recipe.highlights}`;
  $('dialShadows').value = state.recipe.shadows;
  $('valShadows').textContent = state.recipe.shadows > 0 ? `+${state.recipe.shadows}` : `${state.recipe.shadows}`;
  $('dialWarmth').value = state.recipe.warmth;
  $('valWarmth').textContent = state.recipe.warmth > 0 ? `+${state.recipe.warmth}` : `${state.recipe.warmth}`;
  $('dialGrain').value = state.recipe.grain;
  $('valGrain').textContent = `${state.recipe.grain}`;
  $('dialVignette').value = state.recipe.vignette;
  $('valVignette').textContent = `${state.recipe.vignette}`;

  $('dialZoom').value = state.zoom;
  $('valZoom').textContent = `${state.zoom.toFixed(1)}×`;
  $('fit').textContent = state.fit ? 'Fill frame' : 'Fit whole photo';
  $('captionHint').textContent = state.fit ? 'Zoom or rotate crop' : 'Drag photo to frame';

  $('card').dataset.frame = state.frame;
  captionInput.readOnly = state.mode !== 'edit' || state.frame === 'borderless';
  captionInput.placeholder = state.mode === 'edit' ? 'Add a caption' : '';

  document.querySelectorAll('.process-card').forEach((btn) => {
    btn.setAttribute('aria-checked', String(btn.dataset.process === state.recipe.process));
  });
  document.querySelectorAll('.frame-option').forEach((btn) => {
    btn.setAttribute('aria-checked', String(btn.dataset.frame === state.frame));
  });

  updateCaptionSize();
  updateReadout();
}

function showPage(name) {
  const isSaved = name === 'saved';
  $('studio').hidden = isSaved;
  $('saved').hidden = !isSaved;
  window.scrollTo(0, 0);
}

function setMode(mode) {
  state.mode = mode;
  showPage('studio');
  const studio = $('studio');
  studio.className = `mode-${mode}`;

  $('card').hidden = mode === 'ready';
  $('readyCard').hidden = mode !== 'ready';
  $('startControls').hidden = mode !== 'start';
  $('console').hidden = mode !== 'edit';
  $('readoutBar').hidden = mode !== 'edit';
  $('readyControls').hidden = mode !== 'ready';
  $('compareBadge').hidden = true;
  state.compareOriginal = false;
  $('compare').setAttribute('aria-pressed', 'false');

  canvas.tabIndex = mode === 'edit' ? 0 : -1;
  syncControlsUI();
}

function buildStaticChoices() {
  const pGrid = $('processGrid');
  PROCESSES.forEach((proc) => {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'process-card';
    btn.setAttribute('role', 'radio');
    btn.setAttribute('aria-checked', String(proc.id === state.recipe.process));
    btn.dataset.process = proc.id;

    const swatch = document.createElement('canvas');
    swatch.className = 'process-swatch';
    swatch.width = 48;
    swatch.height = 48;

    const meta = document.createElement('span');
    meta.className = 'process-meta';
    meta.innerHTML = `<span class="process-name">${proc.name}</span><span class="process-note">${proc.note}</span>`;

    btn.append(swatch, meta);
    btn.onclick = () => {
      state.recipe.process = proc.id;
      syncControlsUI();
      scheduleDraw();
    };
    pGrid.append(btn);
  });

  const fGrid = $('frameGrid');
  FRAMES.forEach((fr) => {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'frame-option';
    btn.setAttribute('role', 'radio');
    btn.setAttribute('aria-checked', String(fr.id === state.frame));
    btn.dataset.frame = fr.id;
    btn.innerHTML = `<span class="frame-glyph glyph-${fr.id}" aria-hidden="true"></span><span><span class="frame-option-label">${fr.name}</span><span class="frame-option-sub">${fr.note}</span></span>`;
    btn.onclick = () => {
      state.frame = fr.id;
      syncControlsUI();
      scheduleDraw();
    };
    fGrid.append(btn);
  });
}

function updateProcessSwatches() {
  if (!state.source) return;
  const thumb = document.createElement('canvas');
  thumb.width = 48;
  thumb.height = 48;
  const tctx = thumb.getContext('2d', { willReadFrequently: true });
  const w = state.source.width;
  const h = state.source.height;
  const scale = 48 / Math.min(w, h);
  tctx.drawImage(state.source, (48 - w * scale) / 2, (48 - h * scale) / 2, w * scale, h * scale);
  const baseData = tctx.getImageData(0, 0, 48, 48);

  document.querySelectorAll('.process-card').forEach((btn) => {
    const swatch = btn.querySelector('.process-swatch');
    const sctx = swatch.getContext('2d');
    const copy = new ImageData(new Uint8ClampedArray(baseData.data), 48, 48);
    applyDarkroomPixels(copy, { ...DEFAULT_RECIPE, process: btn.dataset.process, grain: 0, vignette: 0 }, false);
    sctx.putImageData(copy, 0, 0);
  });
}

function buildWorkCanvas(img) {
  const maxDim = 720;
  const scale = Math.min(1, maxDim / Math.max(img.width, img.height));
  workCanvas.width = Math.max(1, Math.round(img.width * scale));
  workCanvas.height = Math.max(1, Math.round(img.height * scale));
  workCtx.imageSmoothingQuality = 'high';
  workCtx.drawImage(img, 0, 0, workCanvas.width, workCanvas.height);
}

function drawCroppedInto(targetCtx, img, size, opts) {
  const rot = ((opts.rotation % 360) + 360) % 360;
  const swapped = rot === 90 || rot === 270;
  const effW = swapped ? img.height : img.width;
  const effH = swapped ? img.width : img.height;
  const baseScale = size / (opts.fit ? Math.max(effW, effH) : Math.min(effW, effH));
  const scale = baseScale * opts.zoom;

  const drawW = effW * scale;
  const drawH = effH * scale;
  const maxShiftX = Math.max(0, (drawW - size) / (2 * size));
  const maxShiftY = Math.max(0, (drawH - size) / (2 * size));
  const clampedX = Math.max(-maxShiftX, Math.min(maxShiftX, opts.x));
  const clampedY = Math.max(-maxShiftY, Math.min(maxShiftY, opts.y));

  targetCtx.fillStyle = '#0e0d0c';
  targetCtx.fillRect(0, 0, size, size);
  targetCtx.save();
  targetCtx.imageSmoothingEnabled = true;
  targetCtx.imageSmoothingQuality = 'high';
  targetCtx.translate(size / 2 + clampedX * size, size / 2 + clampedY * size);
  targetCtx.rotate((rot * Math.PI) / 180);
  targetCtx.drawImage(img, (-img.width * scale) / 2, (-img.height * scale) / 2, img.width * scale, img.height * scale);
  targetCtx.restore();

  return { x: clampedX, y: clampedY };
}

function drawPreview() {
  state.rafId = 0;
  if (!state.source) return;

  const previewSize = state.mode === 'start' ? 720 : 600;
  if (previewCanvas.width !== previewSize || previewCanvas.height !== previewSize) {
    previewCanvas.width = previewSize;
    previewCanvas.height = previewSize;
  }

  const clamped = drawCroppedInto(previewCtx, workCanvas, previewSize, state);
  state.x = clamped.x;
  state.y = clamped.y;

  const imData = previewCtx.getImageData(0, 0, previewSize, previewSize);
  applyDarkroomPixels(imData, state.recipe, state.compareOriginal);
  previewCtx.putImageData(imData, 0, 0);

  ctx.imageSmoothingEnabled = state.recipe.process !== 'eink' || state.compareOriginal;
  ctx.drawImage(previewCanvas, 0, 0, canvas.width, canvas.height);
}

function scheduleDraw() {
  if (state.rafId) return;
  state.rafId = requestAnimationFrame(drawPreview);
}

function setSourceImage(img, mode, initialCaption = '', resetRecipe = true) {
  state.source = img;
  buildWorkCanvas(img);
  state.x = 0;
  state.y = 0;
  state.zoom = 1;
  state.rotation = 0;
  state.fit = false;
  state.output = null;
  state.outputMeta = null;
  state.canEditSource = true;
  if (resetRecipe) {
    state.recipe = { ...DEFAULT_RECIPE };
    state.frame = 'instant';
  }
  captionInput.value = initialCaption;
  updateProcessSwatches();
  setMode(mode);
  drawPreview();
}

function setReadyBlob(blob) {
  if (state.readyBlobUrl) {
    URL.revokeObjectURL(state.readyBlobUrl);
    state.readyBlobUrl = null;
  }
  const url = URL.createObjectURL(blob);
  state.readyBlobUrl = url;
  $('developedImg').src = url;
}

function clearBathAnimation() {
  state.bathTimers.forEach((t) => clearTimeout(t));
  state.bathTimers = [];
  $('readyCard').classList.remove('is-developing');
  document.querySelectorAll('#bathProgress [data-stage]').forEach((el) => {
    el.classList.remove('stage-active', 'stage-done');
  });
}

function playBathAnimation() {
  clearBathAnimation();
  const card = $('readyCard');
  // Force reflow so repeat develops replay cleanly
  void card.offsetWidth;
  card.classList.add('is-developing');
  const stages = Array.from(document.querySelectorAll('#bathProgress [data-stage]'));
  const schedule = [0, 420, 860, 1320];
  schedule.forEach((delay, idx) => {
    const id = setTimeout(() => {
      stages.forEach((el, s) => {
        el.classList.toggle('stage-done', s < idx || (idx === stages.length - 1 && s === idx));
        el.classList.toggle('stage-active', s === idx && idx < stages.length - 1);
      });
    }, delay);
    state.bathTimers.push(id);
  });
}

function showReadyMeta(frameId, processId, captionText, isLegacy) {
  if (isLegacy) {
    $('readyStamp').textContent = 'Archived print';
    return;
  }
  const fName = getFrame(frameId).name;
  const pName = getProcess(processId).name;
  const parts = [pName, fName];
  if (captionText) parts.push(`“${captionText}”`);
  $('readyStamp').textContent = parts.join(' · ');
}

async function loadImageUrl(url, kind = 'edit', record = null) {
  const id = ++state.serial;
  try {
    const img = new Image();
    img.src = url;
    await img.decode();
    if (id !== state.serial) return;

    if (kind === 'ready' && record) {
      clearBathAnimation();
      const blob = record instanceof Blob ? record : record.blob;
      const isLegacy = record instanceof Blob || !record.process;
      state.output = blob;
      state.outputMeta = {
        frame: record?.frame || 'instant',
        process: record?.process || 'natural',
        caption: record?.caption || '',
      };
      state.canEditSource = false;
      $('editAgain').hidden = true;
      setReadyBlob(blob);
      showReadyMeta(state.outputMeta.frame, state.outputMeta.process, state.outputMeta.caption, isLegacy);
      document.querySelectorAll('#bathProgress [data-stage]').forEach((el) => el.classList.add('stage-done'));
      setMode('ready');
    } else if (kind === 'start') {
      setSourceImage(img, 'start', 'Pacific Coast', true);
    } else {
      setSourceImage(img, 'edit', '', false);
      updateProcessSwatches();
      scheduleDraw();
    }
  } catch {
    notify('Couldn’t open photo. Try a JPEG or PNG.');
  } finally {
    if (url.startsWith('blob:')) URL.revokeObjectURL(url);
  }
}

/* Full-Resolution Print Renderer */

function drawFittedText(g, text, x, y, maxW, maxSize, minSize, fontBuilder) {
  if (!text) return;
  let size = maxSize;
  do {
    g.font = fontBuilder(size);
    if (g.measureText(text).width <= maxW || size <= minSize) break;
    size -= 1;
  } while (size > minSize);
  g.fillText(text, x, y);
}

function drawRoundedRect(g, x, y, w, h, r) {
  g.beginPath();
  g.moveTo(x + r, y);
  g.arcTo(x + w, y, x + w, y + h, r);
  g.arcTo(x + w, y + h, x, y + h, r);
  g.arcTo(x, y + h, x, y, r);
  g.arcTo(x, y, x + w, y, r);
  g.closePath();
}

function renderFullPrint() {
  const sqSize = 1080;
  const sqCanvas = document.createElement('canvas');
  sqCanvas.width = sqSize;
  sqCanvas.height = sqSize;
  const sqCtx = sqCanvas.getContext('2d');
  drawCroppedInto(sqCtx, state.source, sqSize, state);
  const fullData = sqCtx.getImageData(0, 0, sqSize, sqSize);
  applyDarkroomPixels(fullData, state.recipe, false);
  sqCtx.putImageData(fullData, 0, 0);

  const caption = captionInput.value.trim();
  const proc = getProcess(state.recipe.process);
  const out = document.createElement('canvas');

  if (state.frame === 'borderless') {
    out.width = 1080;
    out.height = 1080;
    out.getContext('2d').drawImage(sqCanvas, 0, 0);
  } else if (state.frame === 'film') {
    out.width = 1200;
    out.height = 1380;
    const g = out.getContext('2d');
    const bg = g.createLinearGradient(0, 0, 1200, 1380);
    bg.addColorStop(0, '#191715');
    bg.addColorStop(1, '#100f0e');
    g.fillStyle = bg;
    g.fillRect(0, 0, 1200, 1380);

    // Sprocket perforations top & bottom
    const drawStrip = (yPos, leftCode, rightCode) => {
      g.fillStyle = '#cf9c4c';
      g.font = '600 22px ui-monospace, "SF Mono", Menlo, Consolas, monospace';
      g.textBaseline = 'middle';
      g.textAlign = 'left';
      g.fillText(leftCode, 60, yPos + 22);
      g.textAlign = 'right';
      g.fillText(rightCode, 1140, yPos + 22);

      g.fillStyle = 'rgba(244, 236, 224, 0.85)';
      for (let sx = 248; sx < 960; sx += 92) {
        drawRoundedRect(g, sx, yPos + 2, 52, 40, 8);
        g.fill();
      }
    };
    drawStrip(34, 'SCOTTY 400', '24A');
    drawStrip(1300, 'SAFETY FILM', '▶ 25');

    // Inner gate and image
    g.strokeStyle = 'rgba(239, 193, 118, 0.34)';
    g.lineWidth = 2;
    g.strokeRect(59, 109, 1082, 1082);
    g.drawImage(sqCanvas, 60, 110, 1080, 1080);

    // Edge caption
    if (caption) {
      g.fillStyle = '#e6c68a';
      g.textAlign = 'center';
      g.textBaseline = 'middle';
      drawFittedText(
        g,
        caption.toUpperCase(),
        600,
        1246,
        1060,
        46,
        20,
        (s) => `600 ${s}px ui-monospace, "SF Mono", Menlo, Consolas, monospace`
      );
    }
  } else if (state.frame === 'mat') {
    out.width = 1200;
    out.height = 1380;
    const g = out.getContext('2d');
    const bg = g.createLinearGradient(0, 0, 1200, 1380);
    bg.addColorStop(0, '#f6f1e7');
    bg.addColorStop(1, '#e9e1d2');
    g.fillStyle = bg;
    g.fillRect(0, 0, 1200, 1380);

    // Beveled gallery mat window
    g.fillStyle = '#f9f6f0';
    g.fillRect(108, 88, 984, 984);
    g.strokeStyle = 'rgba(58, 46, 32, 0.22)';
    g.lineWidth = 2;
    g.strokeRect(108, 88, 984, 984);
    g.strokeStyle = 'rgba(58, 46, 32, 0.28)';
    g.strokeRect(119, 99, 962, 962);
    g.drawImage(sqCanvas, 120, 100, 960, 960);

    g.textAlign = 'center';
    g.textBaseline = 'middle';
    if (caption) {
      g.fillStyle = '#2f2a24';
      drawFittedText(
        g,
        caption,
        600,
        1198,
        940,
        60,
        22,
        (s) => `italic ${s}px "Iowan Old Style", "Palatino Linotype", Georgia, serif`
      );
      g.fillStyle = '#7c756c';
      g.font = '500 22px ui-monospace, "SF Mono", Menlo, Consolas, monospace';
      g.fillText(`${proc.name.toUpperCase()} · ${formatEV(state.recipe.exposure)}`, 600, 1266);
    } else {
      g.fillStyle = '#7c756c';
      g.font = '500 24px ui-monospace, "SF Mono", Menlo, Consolas, monospace';
      g.fillText(`${proc.name.toUpperCase()} · ${formatEV(state.recipe.exposure)}`, 600, 1228);
    }
  } else {
    // Classic Polaroid instant border (1200×1380)
    out.width = 1200;
    out.height = 1380;
    const g = out.getContext('2d');
    const bg = g.createLinearGradient(0, 0, 1200, 1380);
    bg.addColorStop(0, '#fdfcf9');
    bg.addColorStop(1, '#f4f0e7');
    g.fillStyle = bg;
    g.fillRect(0, 0, 1200, 1380);
    g.drawImage(sqCanvas, 60, 60, 1080, 1080);

    if (caption) {
      g.fillStyle = '#292a2d';
      g.textAlign = 'center';
      g.textBaseline = 'middle';
      drawFittedText(
        g,
        caption,
        600,
        1260,
        1060,
        82,
        24,
        (s) => `italic ${s}px "Bradley Hand", "Segoe Print", "Chalkboard SE", Georgia, serif`
      );
    }
  }

  return new Promise((resolve, reject) => {
    out.toBlob((blob) => (blob ? resolve(blob) : reject(new Error('Export failed'))), 'image/png');
  });
}

/* E-Ink Proof Modal */

function getProofFrame(id) {
  return RFID_FRAMES.find((f) => f.id === id) || RFID_FRAMES[0];
}

function renderEinkProof() {
  const sim = $('sim');
  const target = getProofFrame(state.proofFrameId);
  const w = target.width;
  const h = target.height;
  sim.width = w;
  sim.height = h;
  const sctx = sim.getContext('2d');
  const img = $('developedImg');
  const frameId = state.outputMeta?.frame || state.frame;

  sctx.fillStyle = '#f8f4e2';
  sctx.fillRect(0, 0, w, h);

  let sx = 0;
  let sy = 0;
  let sw = 0;
  let sh = 0;
  let srcEl = canvas;

  if (state.mode === 'ready' && img.naturalWidth > 0) {
    srcEl = img;
    if (frameId === 'mat') {
      sx = 120; sy = 100; sw = 960; sh = 960;
    } else if (frameId === 'film') {
      sx = 60; sy = 110; sw = 1080; sh = 1080;
    } else if (frameId === 'borderless') {
      sx = 0; sy = 0; sw = img.naturalWidth; sh = img.naturalHeight;
    } else if (img.naturalWidth >= 1200 && img.naturalHeight >= 1380) {
      sx = 60; sy = 60; sw = 1080; sh = 1080;
    } else {
      sx = 0; sy = 0; sw = img.naturalWidth; sh = img.naturalHeight;
    }
  } else {
    sx = 0; sy = 0; sw = canvas.width; sh = canvas.height;
  }

  // Aspect-fill source square into target panel dimensions (no stretching)
  const srcAspect = sw / Math.max(1, sh);
  const dstAspect = w / Math.max(1, h);
  let cx = sx;
  let cy = sy;
  let cw = sw;
  let ch = sh;
  if (srcAspect > dstAspect) {
    cw = sh * dstAspect;
    cx = sx + (sw - cw) / 2;
  } else if (srcAspect < dstAspect) {
    ch = sw / dstAspect;
    cy = sy + (sh - ch) / 2;
  }
  sctx.drawImage(srcEl, cx, cy, cw, ch, 0, 0, w, h);

  const activePalette = state.proofMono ? 'bw' : target.palette;
  const imData = sctx.getImageData(0, 0, w, h);
  ditherEInk(imData.data, w, h, activePalette);
  sctx.putImageData(imData, 0, 0);

  const colorBtnLabel = target.palette === 'spectra6'
    ? '6-Color'
    : target.palette === 'bwr'
      ? '3-Color'
      : target.palette === 'bw'
        ? 'Native B&W'
        : '4-Color';
  $('proofColor').textContent = colorBtnLabel;
  $('proofColor').classList.toggle('active', !state.proofMono);
  $('proofColor').setAttribute('aria-pressed', String(!state.proofMono));
  $('proofMono').classList.toggle('active', state.proofMono);
  $('proofMono').setAttribute('aria-pressed', String(state.proofMono));

  const proofModeNote = target.id === 'gooddisplay-360-s6'
    ? 'Proof-only until extended color plane write is verified on device.'
    : 'Direct NFC transfer supported in the iOS app.';
  $('proofMeta').textContent = `${w} × ${h} · ${PALETTE_LABELS[activePalette]} · ${proofModeNote}`;
}

/* IndexedDB Archive (backward compatible with LittlePrintV2 & legacy localStorage) */

function storePrint(method, value) {
  return new Promise((resolve, reject) => {
    const req = indexedDB.open('LittlePrintV2', 1);
    req.onupgradeneeded = () => req.result.createObjectStore('prints', { autoIncrement: true });
    req.onerror = () => reject(req.error);
    req.onsuccess = () => {
      const db = req.result;
      const mode = method === 'all' ? 'readonly' : 'readwrite';
      const tx = db.transaction('prints', mode);
      const table = tx.objectStore('prints');
      const cmd = method === 'all' ? table.getAll() : table[method](value);
      const keys = method === 'all' ? table.getAllKeys() : null;
      tx.oncomplete = () => {
        db.close();
        if (method === 'all') {
          resolve(cmd.result.map((v, i) => [keys.result[i], v]));
        } else {
          resolve(cmd.result);
        }
      };
      tx.onabort = () => {
        db.close();
        reject(tx.error);
      };
    };
  });
}

function readLegacyPrints() {
  try {
    const raw = JSON.parse(localStorage.getItem('prints') || '[]');
    const valid = [];
    for (let i = 0; i < raw.length; i++) {
      const uri = raw[i]?.src;
      if (typeof uri !== 'string' || !/^data:image\/(png|jpeg);base64,/.test(uri)) continue;
      const mime = uri.split(';')[0].slice(5);
      const bytes = Uint8Array.from(atob(uri.split(',')[1]), (c) => c.charCodeAt(0));
      valid.push({ index: i, blob: new Blob([bytes], { type: mime }) });
    }
    return { raw, valid };
  } catch {
    return { raw: [], valid: [] };
  }
}

async function refreshContactCount() {
  try {
    const idbRows = await storePrint('all');
    const { valid } = readLegacyPrints();
    const total = idbRows.length + valid.length;
    state.lastContactCount = total;
    const badge = $('historyCount');
    badge.textContent = String(total);
    badge.hidden = total === 0;
  } catch {
    // Keep silent if storage unavailable
  }
}

async function openContactSheet() {
  try {
    const idbRows = (await storePrint('all')).reverse();
    const { raw: legacyRaw, valid: legacyValid } = readLegacyPrints();
    const rows = [
      ...idbRows,
      ...legacyValid.map((item) => [`old:${item.index}`, item.blob]),
    ];

    state.activeObjectUrls.forEach((u) => URL.revokeObjectURL(u));
    state.activeObjectUrls = [];

    const grid = $('grid');
    grid.replaceChildren();
    $('empty').hidden = rows.length > 0;
    $('sheetMeta').textContent = rows.length === 1 ? '1 print in this browser' : `${rows.length} prints in this browser`;

    const total = rows.length;
    rows.forEach(([id, record], idx) => {
      const blob = record instanceof Blob ? record : record.blob;
      const objUrl = URL.createObjectURL(blob);
      state.activeObjectUrls.push(objUrl);

      const cell = document.createElement('article');
      cell.className = 'sheet-cell';

      const thumbWrap = document.createElement('div');
      thumbWrap.className = 'sheet-thumb-wrap';

      const openBtn = document.createElement('button');
      openBtn.type = 'button';
      openBtn.className = 'sheet-open-btn';
      openBtn.setAttribute('aria-label', `Open print ${total - idx}`);
      const img = new Image();
      img.src = objUrl;
      img.alt = record?.caption || `Saved darkroom print ${total - idx}`;
      openBtn.append(img);
      openBtn.onclick = () => loadImageUrl(URL.createObjectURL(blob), 'ready', record);

      const delBtn = document.createElement('button');
      delBtn.type = 'button';
      delBtn.className = 'sheet-del-btn';
      delBtn.setAttribute('aria-label', `Delete print ${total - idx}`);
      delBtn.innerHTML = iconMarkup('trash');
      delBtn.onclick = () => {
        $('remove').showModal();
        $('confirmDelete').onclick = async () => {
          $('remove').close();
          try {
            if (typeof id === 'string' && id.startsWith('old:')) {
              legacyRaw.splice(Number(id.slice(4)), 1);
              localStorage.setItem('prints', JSON.stringify(legacyRaw));
            } else {
              await storePrint('delete', id);
            }
            await refreshContactCount();
            await openContactSheet();
          } catch {
            notify('Couldn’t delete this print.');
          }
        };
      };

      thumbWrap.append(openBtn, delBtn);

      const meta = document.createElement('div');
      meta.className = 'sheet-caption';
      const frameNum = String(total - idx).padStart(2, '0');
      const procLabel = record?.process ? getProcess(record.process).short : 'ARC';
      const numSpan = document.createElement('span');
      numSpan.className = 'sheet-frame-num';
      numSpan.textContent = frameNum;
      const labelSpan = document.createElement('span');
      labelSpan.textContent = record?.caption || procLabel;
      meta.append(numSpan, labelSpan);

      cell.append(thumbWrap, meta);
      grid.append(cell);
    });

    state.lastContactCount = rows.length;
    const badge = $('historyCount');
    badge.textContent = String(rows.length);
    badge.hidden = rows.length === 0;
    showPage('saved');
  } catch {
    notify('Local storage unavailable.');
  }
}

/* Develop & Share */

async function developPrint() {
  if (!state.source) return;
  captionInput.blur();
  $('make').disabled = true;
  $('history').disabled = true;
  const currentSerial = state.serial;
  try {
    const captionText = captionInput.value.trim();
    const blob = await renderFullPrint();
    if (state.serial !== currentSerial) return;

    state.output = blob;
    state.outputMeta = {
      frame: state.frame,
      process: state.recipe.process,
      caption: captionText,
    };
    state.canEditSource = true;
    $('editAgain').hidden = false;
    setReadyBlob(blob);
    showReadyMeta(state.frame, state.recipe.process, captionText, false);
    setMode('ready');
    playBathAnimation();

    try {
      await storePrint('add', {
        framed: true,
        frame: state.frame,
        process: state.recipe.process,
        caption: captionText,
        createdAt: Date.now(),
        blob,
      });
      await refreshContactCount();
      notify('Developed & saved to Contact sheet');
    } catch {
      notify('Storage unavailable. Download your print instead.');
    }
  } catch {
    notify('Couldn’t develop the print. Try again.');
  } finally {
    $('make').disabled = false;
    $('history').disabled = false;
  }
}

async function sendOutput(wantShare) {
  try {
    const blob = state.output || (await renderFullPrint());
    const file = new File([blob], 'Scotty-Print.png', { type: 'image/png' });
    if (wantShare && navigator.canShare?.({ files: [file] })) {
      await navigator.share({ files: [file] });
      return;
    }
    const a = document.createElement('a');
    a.href = URL.createObjectURL(file);
    a.download = file.name;
    a.click();
    setTimeout(() => URL.revokeObjectURL(a.href), 30000);
    if (wantShare) notify('Sharing unavailable here. Downloaded PNG instead.');
  } catch (err) {
    if (err.name !== 'AbortError') notify('Couldn’t share. Try the download button.');
  }
}

/* Wire Events */

buildStaticChoices();

$('home').onclick = () => loadImageUrl('coast.jpg', 'start');
$('history').onclick = openContactSheet;
$('return').onclick = () => showPage('studio');

$('safelight').onclick = () => {
  const isOn = document.documentElement.dataset.safelight === 'on';
  const next = isOn ? 'off' : 'on';
  document.documentElement.dataset.safelight = next;
  $('safelight').setAttribute('aria-pressed', String(!isOn));
  try {
    localStorage.setItem('scottySafelight', next);
  } catch {}
};

try {
  if (localStorage.getItem('scottySafelight') === 'on') {
    document.documentElement.dataset.safelight = 'on';
    $('safelight').setAttribute('aria-pressed', 'true');
  }
} catch {}

$('choose').onclick = $('replace').onclick = $('again').onclick = $('add').onclick = () => $('file').click();
$('demo').onclick = () => {
  if (state.source) setSourceImage(state.source, 'edit', 'Pacific Coast', true);
};

$('file').onchange = (e) => {
  const file = e.target.files?.[0];
  if (file) loadImageUrl(URL.createObjectURL(file), 'edit');
  e.target.value = '';
};

// Console tabs
document.querySelectorAll('.console-tab').forEach((tabBtn) => {
  tabBtn.onclick = () => {
    const target = tabBtn.dataset.tab;
    document.querySelectorAll('.console-tab').forEach((b) => {
      b.setAttribute('aria-selected', String(b === tabBtn));
    });
    $('panelChemistry').hidden = target !== 'chemistry';
    $('panelEnlarger').hidden = target !== 'enlarger';
    $('panelEasel').hidden = target !== 'easel';
  };
});

// Enlarger dials
const DIAL_BINDINGS = [
  ['dialExposure', 'exposure'],
  ['dialContrast', 'contrast'],
  ['dialHighlights', 'highlights'],
  ['dialShadows', 'shadows'],
  ['dialWarmth', 'warmth'],
  ['dialGrain', 'grain'],
  ['dialVignette', 'vignette'],
];

DIAL_BINDINGS.forEach(([elId, key]) => {
  $(elId).oninput = (e) => {
    state.recipe[key] = Number(e.target.value);
    syncControlsUI();
    scheduleDraw();
  };
});

$('resetEnlarger').onclick = () => {
  const keepProcess = state.recipe.process;
  state.recipe = { ...DEFAULT_RECIPE, process: keepProcess };
  syncControlsUI();
  scheduleDraw();
  notify('Enlarger dials reset');
};

// Easel controls
$('dialZoom').oninput = (e) => {
  state.zoom = Number(e.target.value);
  syncControlsUI();
  scheduleDraw();
};

$('fit').onclick = () => {
  state.fit = !state.fit;
  state.x = 0;
  state.y = 0;
  state.zoom = 1;
  syncControlsUI();
  scheduleDraw();
};

$('rotate').onclick = () => {
  state.rotation = (state.rotation + 90) % 360;
  state.x = 0;
  state.y = 0;
  syncControlsUI();
  scheduleDraw();
};

// Caption input
captionInput.oninput = updateCaptionSize;
captionInput.onkeydown = (e) => {
  if (e.key === 'Enter') {
    e.preventDefault();
    if (e.metaKey || e.ctrlKey) developPrint();
    else captionInput.blur();
  }
};

// Keyboard shortcuts
document.addEventListener('keydown', (e) => {
  if (state.mode === 'edit' && (e.metaKey || e.ctrlKey) && e.key === 'Enter') {
    e.preventDefault();
    developPrint();
  }
});

// Pointer pan + pinch zoom on canvas
function clearPointer(e) {
  pointers.delete(e.pointerId);
  if (pointers.size < 2) pinchAnchor = null;
  if (pointers.size === 0) {
    panAnchor = null;
    canvas.classList.remove('is-dragging');
  } else if (pointers.size === 1) {
    const [only] = pointers.values();
    panAnchor = { cx: only.clientX, cy: only.clientY, ox: state.x, oy: state.y };
  }
}

canvas.onpointerdown = (e) => {
  if (state.mode !== 'edit') return;
  canvas.setPointerCapture(e.pointerId);
  pointers.set(e.pointerId, { clientX: e.clientX, clientY: e.clientY });

  if (pointers.size === 1) {
    panAnchor = { cx: e.clientX, cy: e.clientY, ox: state.x, oy: state.y };
    canvas.classList.add('is-dragging');
  } else if (pointers.size === 2) {
    const [a, b] = Array.from(pointers.values());
    const dist = Math.hypot(b.clientX - a.clientX, b.clientY - a.clientY);
    pinchAnchor = { dist: Math.max(1, dist), zoom: state.zoom };
    panAnchor = null;
  }
};

canvas.onpointermove = (e) => {
  if (state.mode !== 'edit' || !pointers.has(e.pointerId)) return;
  pointers.set(e.pointerId, { clientX: e.clientX, clientY: e.clientY });

  if (pointers.size === 2 && pinchAnchor) {
    const [a, b] = Array.from(pointers.values());
    const dist = Math.hypot(b.clientX - a.clientX, b.clientY - a.clientY);
    state.zoom = Math.max(1, Math.min(3, pinchAnchor.zoom * (dist / pinchAnchor.dist)));
    syncControlsUI();
    scheduleDraw();
  } else if (pointers.size === 1 && panAnchor) {
    const size = Math.max(1, canvas.clientWidth);
    state.x = panAnchor.ox + (e.clientX - panAnchor.cx) / size;
    state.y = panAnchor.oy + (e.clientY - panAnchor.cy) / size;
    scheduleDraw();
  }
};

canvas.onpointerup = clearPointer;
canvas.onpointercancel = clearPointer;

canvas.onwheel = (e) => {
  if (state.mode !== 'edit') return;
  e.preventDefault();
  const delta = -e.deltaY * 0.002;
  state.zoom = Math.max(1, Math.min(3, state.zoom + delta));
  syncControlsUI();
  scheduleDraw();
};

canvas.onkeydown = (e) => {
  if (state.mode !== 'edit') return;
  const moves = {
    ArrowLeft: [-1, 0],
    ArrowRight: [1, 0],
    ArrowUp: [0, -1],
    ArrowDown: [0, 1],
  }[e.key];
  if (moves) {
    e.preventDefault();
    state.x += moves[0] * 0.03;
    state.y += moves[1] * 0.03;
    scheduleDraw();
  }
};

// Hold to compare (pointer + keyboard)
function setCompare(active) {
  if (state.mode !== 'edit') return;
  state.compareOriginal = active;
  $('compare').setAttribute('aria-pressed', String(active));
  $('compareBadge').hidden = !active;
  scheduleDraw();
}

const compareBtn = $('compare');
compareBtn.onpointerdown = (e) => {
  e.preventDefault();
  compareBtn.setPointerCapture(e.pointerId);
  setCompare(true);
};
compareBtn.onpointerup = () => setCompare(false);
compareBtn.onpointercancel = () => setCompare(false);
compareBtn.onpointerleave = () => {
  if (state.compareOriginal) setCompare(false);
};
compareBtn.onkeydown = (e) => {
  if (e.key === ' ' || e.key === 'Enter') {
    e.preventDefault();
    setCompare(true);
  }
};
compareBtn.onkeyup = () => setCompare(false);

// Develop & Ready actions
$('make').onclick = developPrint;
$('share').onclick = () => sendOutput(true);
$('download').onclick = () => sendOutput(false);

$('editAgain').onclick = () => {
  if (!state.canEditSource || !state.source) return;
  clearBathAnimation();
  setMode('edit');
  drawPreview();
};

// Dialogs
const proofDeviceSelect = $('proofDevice');
RFID_FRAMES.forEach((fr) => {
  const opt = document.createElement('option');
  opt.value = fr.id;
  opt.textContent = fr.label;
  proofDeviceSelect.append(opt);
});
proofDeviceSelect.value = state.proofFrameId;
proofDeviceSelect.onchange = (e) => {
  state.proofFrameId = e.target.value;
  state.proofMono = false;
  renderEinkProof();
};

$('ink').onclick = () => {
  proofDeviceSelect.value = state.proofFrameId;
  renderEinkProof();
  $('proof').showModal();
};
$('proofColor').onclick = () => {
  state.proofMono = false;
  renderEinkProof();
};
$('proofMono').onclick = () => {
  state.proofMono = true;
  renderEinkProof();
};
$('closeProof').onclick = () => $('proof').close();

$('details').onclick = () => $('info').showModal();
$('closeInfo').onclick = () => $('info').close();
$('cancel').onclick = () => $('remove').close();

// Boot
setMode('start');
loadImageUrl('coast.jpg', 'start');
refreshContactCount();
