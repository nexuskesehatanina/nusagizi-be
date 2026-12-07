// Threshold terpusat per skenario (Bagian 7.1 RANCANGAN_LOAD_TEST.md)

export const LOAD_THRESHOLDS = {
  http_req_failed: ['rate<0.01'],
  checks: ['rate>0.99'],
  dropped_iterations: ['count==0'],
  'http_req_duration{scenario:dashboard_pertumbuhan}': ['avg<300', 'p(95)<500'],
  'http_req_duration{scenario:simpan_pengukuran}': ['avg<300', 'p(95)<500'],
  'http_req_duration{scenario:menu_ai}': ['p(95)<3000', 'max<15000'],
  'http_req_duration{scenario:foto_jurnal}': ['avg<200', 'p(95)<400'],
  'http_req_duration{scenario:aktivitas_harian}': ['p(95)<500'],
};

export const DRY_THRESHOLDS = {
  http_req_failed: ['rate<0.01'],
  checks: ['rate>0.99'],
};
