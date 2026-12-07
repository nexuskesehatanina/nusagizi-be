// Konfigurasi terpusat untuk Grafana k6 sesuai RANCANGAN_LOAD_TEST.md.
// Override via CLI: k6 run -e BASE_URL=https://stag-api.nusagizi.cloud -e DAU=1000 -e MODE=dry ...

function pad2(n) {
  return n < 10 ? `0${n}` : `${n}`;
}

function getTodayWIB() {
  const wibDate = new Date(Date.now() + 7 * 60 * 60 * 1000);
  const yyyy = wibDate.getUTCFullYear();
  const mm = pad2(wibDate.getUTCMonth() + 1);
  const dd = pad2(wibDate.getUTCDate());
  return {
    iso: `${yyyy}-${mm}-${dd}`, // YYYY-MM-DD (query date, report_date)
    dmy: `${dd}-${mm}-${yyyy}`, // DD-MM-YYYY (measured_at, start_date)
  };
}

const today = getTodayWIB();

export const CONFIG = {
  BASE_URL: (__ENV.BASE_URL || 'https://stag-api.nusagizi.cloud').replace(/\/+$/, ''),
  DAU: Number(__ENV.DAU || 1000),
  MODE: (__ENV.MODE || 'load').toLowerCase(), // 'load' | 'dry'
  TEST_DATA_PATH: __ENV.TEST_DATA_PATH || '../data/test-tokens.json',
  REPORT_DATE: __ENV.REPORT_DATE || today.iso,
  MEASURED_AT: __ENV.MEASURED_AT || today.dmy,
  HTTP_TIMEOUT: __ENV.HTTP_TIMEOUT || '15s',
  AI_HTTP_TIMEOUT: __ENV.AI_HTTP_TIMEOUT || '20s',
  THINK_TIME_MIN: Number(__ENV.THINK_TIME_MIN || 1.0),
  THINK_TIME_MAX: Number(__ENV.THINK_TIME_MAX || 3.0),
};
