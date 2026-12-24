// Lightweight loader for Balay Rust Core WebAssembly module (v13.0.0)
// Runs directly on shared hosting with application/wasm streaming compile.
const WASM_URL = '/wasm/balay_core.wasm?v=13.0.0';

async function loadBalayWasm() {
  if (typeof WebAssembly === 'undefined') return null;
  try {
    let instance;
    if (WebAssembly.instantiateStreaming) {
      try {
        const res = await fetch(WASM_URL, { cache: 'default' });
        if (!res.ok) return null;
        instance = (await WebAssembly.instantiateStreaming(res, {})).instance;
      } catch (_) {
        const res = await fetch(WASM_URL, { cache: 'default' });
        if (!res.ok) return null;
        instance = (await WebAssembly.instantiate(await res.arrayBuffer(), {})).instance;
      }
    } else {
      const res = await fetch(WASM_URL, { cache: 'default' });
      if (!res.ok) return null;
      instance = (await WebAssembly.instantiate(await res.arrayBuffer(), {})).instance;
    }

    const ex = instance.exports;
    const enc = new TextEncoder();

    const api = {
      ready: true,
      apiLevel: () => (ex.balay_core_api_level ? ex.balay_core_api_level() : 13),
      haversineMeters: (lat1, lon1, lat2, lon2) =>
        ex.balay_haversine_m(lat1, lon1, lat2, lon2),
      gpsStepDeltaM: (pLat, pLng, pMs, lat, lng, cMs, accM, isWalk = false) =>
        ex.balay_gps_step_delta_m(pLat, pLng, BigInt(Math.round(pMs)), lat, lng, BigInt(Math.round(cMs)), accM, isWalk ? 1 : 0),
      sugarTeaspoons: (sugarG) =>
        ex.balay_sugar_teaspoons_x10(Math.round(sugarG)) / 10,
      sugarStatus: (sugarG, targetG = 25) => {
        const code = ex.balay_sugar_status_code(Math.round(sugarG), Math.round(targetG));
        return code === 2 ? 'berlebih' : code === 1 ? 'waspada' : 'aman';
      },
      estimateCalories: (distanceM, isWalk = false) =>
        ex.balay_estimate_calories(distanceM, isWalk ? 1 : 0),
      estimateSteps: (distanceM, isWalk = false) =>
        ex.balay_estimate_steps(distanceM, isWalk ? 1 : 0),
      paceSecPerKm: (elapsedSec, distanceM, speedMs) =>
        ex.balay_pace_sec_per_km(elapsedSec, distanceM, speedMs),
      analyzeNutrition: (text) => {
        const bytes = enc.encode(String(text || ''));
        if (!bytes.length) return null;
        const sp = ex.balay_alloc(bytes.length);
        const op = ex.balay_alloc(40);
        try {
          new Uint8Array(ex.memory.buffer, sp, bytes.length).set(bytes);
          if (ex.balay_analyze_nutrition_packed(sp, bytes.length, op) !== 1) return null;
          const v = new Int32Array(ex.memory.buffer, op, 10);
          return {
            calories: v[0], carbsG: v[1], sugarG: v[2], proteinG: v[3],
            fatG: v[4], fiberG: v[5], sodiumMg: v[6], healthScore: v[7],
            glycemicLevel: v[8] === 2 ? 'tinggi' : v[8] === 1 ? 'sedang' : 'rendah',
            mealType: ['sarapan', 'siang', 'camilan', 'malam'][v[9]] || 'siang',
          };
        } finally {
          ex.balay_free(sp, bytes.length);
          ex.balay_free(op, 40);
        }
      },
    };
    window.BalayWasm = api;
    return api;
  } catch (_) {
    return null;
  }
}

window.balayWasmReady = loadBalayWasm();
export { loadBalayWasm };
