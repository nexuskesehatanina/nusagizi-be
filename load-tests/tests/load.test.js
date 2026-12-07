import exec from 'k6/execution';
import { CONFIG } from '../config/env.js';
import { LOAD_THRESHOLDS, DRY_THRESHOLDS } from '../config/thresholds.js';
import { getMotherAccount, getCaregiverAccount, pickChild, pickRecipe } from '../lib/auth.js';
import { apiGet, apiPost, apiPatch, thinkTime } from '../lib/client.js';
import {
  buildGrowthReportPayload,
  buildGenerateMenuPayload,
  buildPresignUploadPayload,
  buildConfirmUploadPayload,
  buildRecipeCompletePayload,
  buildRecipeBookmarkPayload,
} from '../lib/payloads.js';

const scale = CONFIG.DAU / 1000;

function scaledRate(basePerMin) {
  return Math.max(1, Math.round(basePerMin * scale));
}

function makeArrivalScenario(execFn, baseRatePerMin, preAllocatedVUs, maxVUs) {
  const rate = scaledRate(baseRatePerMin);
  return {
    executor: 'ramping-arrival-rate',
    exec: execFn,
    startRate: 0,
    timeUnit: '1m',
    preAllocatedVUs,
    maxVUs,
    stages: [
      { target: rate, duration: '2m' }, // ramp-up (warm-up)
      { target: rate, duration: '10m' }, // hold (analysis window utama)
      { target: 0, duration: '1m' }, // ramp-down
    ],
  };
}

function makeDryScenario(execFn) {
  return {
    executor: 'per-vu-iterations',
    exec: execFn,
    vus: 1,
    iterations: 1,
  };
}

const isDry = CONFIG.MODE === 'dry';

export const options = {
  scenarios: isDry
    ? {
        dashboard_pertumbuhan: makeDryScenario('dashboardPertumbuhan'),
        simpan_pengukuran: makeDryScenario('simpanPengukuran'),
        menu_ai: makeDryScenario('menuAI'),
        foto_jurnal: makeDryScenario('fotoJurnal'),
        aktivitas_harian: makeDryScenario('aktivitasHarian'),
      }
    : {
        dashboard_pertumbuhan: makeArrivalScenario('dashboardPertumbuhan', 16, 16, 40),
        simpan_pengukuran: makeArrivalScenario('simpanPengukuran', 4, 4, 15),
        menu_ai: makeArrivalScenario('menuAI', 2, 4, 15),
        foto_jurnal: makeArrivalScenario('fotoJurnal', 2, 4, 15),
        aktivitas_harian: makeArrivalScenario('aktivitasHarian', 16, 16, 40),
      },
  thresholds: isDry ? DRY_THRESHOLDS : LOAD_THRESHOLDS,
  summaryTrendStats: ['avg', 'min', 'med', 'max', 'p(90)', 'p(95)', 'p(99)'],
};

// S1: Memuat dashboard pertumbuhan (40% / 16 iterations/min)
export function dashboardPertumbuhan() {
  const mother = getMotherAccount();
  const child = pickChild(mother);

  apiGet('/user', mother.token, { name: 'GET /user' });
  thinkTime();

  apiGet('/dashboard/children', mother.token, { name: 'GET /dashboard/children' });
  thinkTime();

  if (!child) return;

  apiGet(`/children/${child.id}/growth-reports/latest`, mother.token, {
    name: 'GET /children/:child_id/growth-reports/latest',
  });
  thinkTime();

  apiGet(
    `/children/${child.id}/growth-analyses?analysis_type=weight_for_age&age_range=0-24`,
    mother.token,
    { name: 'GET /children/:child_id/growth-analyses' }
  );
}

// S2: Menyimpan pengukuran baru (10% / 4 iterations/min)
export function simpanPengukuran() {
  const mother = getMotherAccount();
  const child = pickChild(mother);
  if (!child) return;

  apiPost(`/children/${child.id}/growth-reports`, buildGrowthReportPayload(), mother.token, {
    name: 'POST /children/:child_id/growth-reports',
    expectedStatus: [201],
  });
  thinkTime();

  apiGet(`/children/${child.id}/growth-reports/latest`, mother.token, {
    name: 'GET /children/:child_id/growth-reports/latest',
  });
}

// S3: Membuat menu AI (FastAPI asli staging) (5% / 2 iterations/min)
export function menuAI() {
  const mother = getMotherAccount();

  apiPost('/menu/generate/from-child', buildGenerateMenuPayload(CONFIG.MEASURED_AT), mother.token, {
    name: 'POST /menu/generate/from-child',
    expectedStatus: [200, 201],
    timeout: CONFIG.AI_HTTP_TIMEOUT,
  });
}

// S4: Mengunggah foto jurnal (presign & confirm backend saja) (5% / 2 iterations/min)
export function fotoJurnal() {
  const mother = getMotherAccount();
  const child = pickChild(mother);

  const presignRes = apiPost(
    '/images/presign-upload',
    buildPresignUploadPayload('social', child ? child.id : null),
    mother.token,
    {
      name: 'POST /images/presign-upload',
      expectedStatus: [200],
    }
  );
  thinkTime();

  let objectKey = `social/loadtest/dummy-${exec.scenario.iterationInTest}.webp`;
  if (presignRes.status === 200) {
    try {
      const parsed = presignRes.json();
      if (parsed && parsed.object_key) {
        objectKey = parsed.object_key;
      }
    } catch (_) {
      // Gunakan fallback objectKey jika response bukan JSON valid
    }
  }

  apiPost('/images/confirm', buildConfirmUploadPayload('social', objectKey), mother.token, {
    name: 'POST /images/confirm',
    expectedStatus: [200],
  });
}

// L: Aktivitas harian (background load) (40% / 16 iterations/min)
// Sekitar 25% iteration memakai token pengasuh.
export function aktivitasHarian() {
  const isCaregiver = exec.scenario.iterationInTest % 4 === 0;
  const account = isCaregiver ? getCaregiverAccount() : getMotherAccount();
  const child = pickChild(account);

  apiGet('/children', account.token, { name: 'GET /children' });
  thinkTime();

  if (!child) return;

  apiGet(`/children/${child.id}/nutrition/today?date=${CONFIG.REPORT_DATE}`, account.token, {
    name: 'GET /children/:child_id/nutrition/today',
  });
  thinkTime();

  const recipeId = pickRecipe(child);
  if (recipeId) {
    apiGet(`/recipes/${recipeId}`, account.token, { name: 'GET /recipes/:recipe_id' });
    thinkTime();

    apiPatch(
      `/recipes/${recipeId}/complete`,
      buildRecipeCompletePayload(CONFIG.REPORT_DATE),
      account.token,
      {
        name: 'PATCH /recipes/:recipe_id/complete',
        expectedStatus: [200],
      }
    );
    thinkTime();

    apiPatch(`/recipes/${recipeId}/bookmark`, buildRecipeBookmarkPayload(), account.token, {
      name: 'PATCH /recipes/:recipe_id/bookmark',
      expectedStatus: [200],
    });
    thinkTime();
  }

  apiGet('/notifications/latest', account.token, { name: 'GET /notifications/latest' });

  // GET /profile/alarms khusus untuk akun mother (caregiver tidak punya mother_profile)
  if (!isCaregiver) {
    thinkTime();
    apiGet('/profile/alarms', account.token, { name: 'GET /profile/alarms' });
  }
}
