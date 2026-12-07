import http from 'k6/http';
import { check, sleep } from 'k6';
import { CONFIG } from '../config/env.js';
import { authHeaders } from './auth.js';

function buildParams(token, routeName, timeout) {
  return {
    headers: authHeaders(token),
    timeout: timeout || CONFIG.HTTP_TIMEOUT,
    tags: {
      name: routeName,
    },
  };
}

function validateResponse(res, expectedStatuses, routeName) {
  const statuses = Array.isArray(expectedStatuses) ? expectedStatuses : [expectedStatuses];
  const ok = check(res, {
    [`${routeName} status in [${statuses.join(',')}]`]: (r) => statuses.includes(r.status),
  });

  if (!ok && (__ENV.DEBUG_ERRORS || 'false') === 'true') {
    console.warn(`[ERR] ${routeName} -> status=${res.status} body=${String(res.body).slice(0, 300)}`);
  }

  return ok;
}

export function apiGet(path, token, opts) {
  const { name = path, expectedStatus = [200], timeout } = opts || {};
  const res = http.get(`${CONFIG.BASE_URL}${path}`, buildParams(token, name, timeout));
  validateResponse(res, expectedStatus, name);
  return res;
}

export function apiPost(path, payload, token, opts) {
  const { name = path, expectedStatus = [200, 201], timeout } = opts || {};
  const body = payload === null || payload === undefined ? null : JSON.stringify(payload);
  const res = http.post(`${CONFIG.BASE_URL}${path}`, body, buildParams(token, name, timeout));
  validateResponse(res, expectedStatus, name);
  return res;
}

export function apiPatch(path, payload, token, opts) {
  const { name = path, expectedStatus = [200], timeout } = opts || {};
  const body = payload === null || payload === undefined ? null : JSON.stringify(payload);
  const res = http.patch(`${CONFIG.BASE_URL}${path}`, body, buildParams(token, name, timeout));
  validateResponse(res, expectedStatus, name);
  return res;
}

// Think time acak 1-3 detik antar request (Bagian 3 RANCANGAN_LOAD_TEST.md)
export function thinkTime(minSec = CONFIG.THINK_TIME_MIN, maxSec = CONFIG.THINK_TIME_MAX) {
  if (maxSec <= 0) return;
  const duration = minSec + Math.random() * Math.max(0, maxSec - minSec);
  sleep(duration);
}
