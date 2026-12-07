import exec from 'k6/execution';
import { CONFIG } from '../config/env.js';

const PORTIONS = [0.33, 0.66, 1, 0];

function pad2(n) {
  return n < 10 ? `0${n}` : `${n}`;
}

// Variasikan tanggal ukur (today - offset hari) agar S2 tidak ditolak karena duplikasi tanggal.
export function variedMeasuredAtDMY() {
  const offsetDays = exec.scenario.iterationInTest % 180;
  const msPerDay = 24 * 60 * 60 * 1000;
  const wibDate = new Date(Date.now() + 7 * 60 * 60 * 1000 - offsetDays * msPerDay);
  const dd = pad2(wibDate.getUTCDate());
  const mm = pad2(wibDate.getUTCMonth() + 1);
  const yyyy = wibDate.getUTCFullYear();
  return `${dd}-${mm}-${yyyy}`;
}

export function buildGrowthReportPayload() {
  const delta = (exec.scenario.iterationInTest % 5) * 0.1;
  return {
    measured_at: variedMeasuredAtDMY(),
    weight_kg: Number((10.2 + delta).toFixed(2)),
    height_cm: Number((78.5 + delta).toFixed(2)),
    head_circumference_cm: Number((45.0 + delta * 0.5).toFixed(2)),
  };
}

export function buildGenerateMenuPayload(startDate = CONFIG.MEASURED_AT) {
  return {
    start_date: startDate,
  };
}

export function buildPresignUploadPayload(category = 'social', childId = null) {
  const payload = {
    category,
    content_type: 'image/webp',
  };
  if (childId) {
    payload.child_id = childId;
  }
  return payload;
}

export function buildConfirmUploadPayload(category, objectKey) {
  return {
    category,
    object_key: objectKey,
  };
}

export function buildRecipeCompletePayload(reportDate = CONFIG.REPORT_DATE) {
  const portion = PORTIONS[exec.scenario.iterationInTest % PORTIONS.length];
  return {
    portions_consumed: portion,
    report_date: reportDate,
  };
}

export function buildRecipeBookmarkPayload() {
  return {
    is_bookmarked: exec.scenario.iterationInTest % 2 === 0,
  };
}
