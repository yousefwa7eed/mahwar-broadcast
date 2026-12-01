// load-test.js — capacity Phase 2 (k6), Mahwar.
//
// Run ONLY against a throwaway database (a Supabase branch or a local stack).
// Never point this at the production project.
//
//   BASE_URL=https://<ref>.supabase.co \
//   ANON_KEY=<publishable key> \
//   OWNER_JWT=<owner test account access_token> \
//   PROVIDER_JWT=<provider test account access_token> \
//   PROVIDER_ID=<providers.id of that provider> \
//   k6 run tools/capacity/k6/load-test.js
//
// Stages reproduce the agreed profile for the Free plan: 50 -> 100 -> 150 -> 200
// virtual users, mix 60 % owner discovery / 30 % idle provider / 10 % tracking.
// Thresholds encode what we accept: p95 discovery < 800 ms, failed < 1 %.
import http from 'k6/http';
import { check } from 'k6';

const BASE = __ENV.BASE_URL;
const KEY = __ENV.ANON_KEY;
const OWNER = __ENV.OWNER_JWT;
const PROVIDER = __ENV.PROVIDER_JWT;
const PROVIDER_ID = __ENV.PROVIDER_ID;

const headers = (token) => ({
  apikey: KEY,
  Authorization: `Bearer ${token}`,
  'Content-Type': 'application/json',
});

const stages = [
  { duration: '1m', target: 30 },
  { duration: '2m', target: 60 },
  { duration: '2m', target: 90 },
  { duration: '2m', target: 120 },
  { duration: '1m', target: 0 },
];

export const options = {
  scenarios: {
    owner_discovery: {
      executor: 'ramping-vus',
      exec: 'ownerDiscovery',
      startVUs: 0,
      stages,
      gracefulRampDown: '30s',
      tags: { mix: 'owner' },
    },
    provider_idle: {
      executor: 'ramping-vus',
      exec: 'providerIdle',
      startVUs: 0,
      stages: stages.map((s) => ({ ...s, target: Math.round(s.target / 2) })),
      gracefulRampDown: '30s',
      tags: { mix: 'provider' },
    },
    order_tracking: {
      executor: 'ramping-vus',
      exec: 'orderTracking',
      startVUs: 0,
      stages: stages.map((s) => ({ ...s, target: Math.max(1, Math.round(s.target / 6)) })),
      gracefulRampDown: '30s',
      tags: { mix: 'tracking' },
    },
  },
  thresholds: {
    http_req_failed: ['rate<0.01'],
    'http_req_duration{scenario:owner_discovery}': ['p(95)<800'],
    'http_req_duration{scenario:provider_idle}': ['p(95)<400'],
    'http_req_duration{scenario:order_tracking}': ['p(95)<400'],
  },
};

export function ownerDiscovery() {
  const res = http.post(
    `${BASE}/rest/v1/rpc/get_nearest_providers`,
    JSON.stringify({
      user_lat: 30.0444,
      user_lng: 31.2357,
      service_filter: null,
      max_distance_meters: 20037508,
    }),
    { headers: headers(OWNER), tags: { name: 'get_nearest_providers' } },
  );
  check(res, { 'discovery 200': (r) => r.status === 200 });
}

export function providerIdle() {
  const res = http.post(
    `${BASE}/rest/v1/rpc/provider_availability_snapshot`,
    JSON.stringify({ p_provider_id: PROVIDER_ID }),
    { headers: headers(PROVIDER), tags: { name: 'provider_availability_snapshot' } },
  );
  check(res, { 'snapshot 200': (r) => r.status === 200 });
}

export function orderTracking() {
  const res = http.get(
    `${BASE}/rest/v1/orders?select=id,status,updated_at&order=updated_at.desc&limit=5`,
    { headers: headers(OWNER), tags: { name: 'orders_poll' } },
  );
  check(res, { 'tracking 200': (r) => r.status === 200 });
}
