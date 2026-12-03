import { supabase } from './supabase';
import { isMissingFunctionError } from './rpc';

/**
 * Some capabilities ship as SQL the owner applies manually. Instead of
 * assuming, each one is probed once with a non-existent uuid: the function
 * validates the target and raises USER_NOT_FOUND — which proves it exists.
 * PGRST202 proves it does not.
 */
const cache = new Map<string, boolean>();
const inflight = new Map<string, Promise<boolean>>();

const MISSING_UUID = '00000000-0000-0000-0000-000000000000';

/**
 * Each RPC needs probe arguments that pass PostgREST's signature resolution.
 * Write RPCs get a non-existent uuid and answer USER_NOT_FOUND; read RPCs get
 * a tiny valid argument set. Either way a non-PGRST202 error proves existence.
 */
const PROBE_ARGS: Record<string, Record<string, unknown>> = {
  admin_user_search: { p_search: 'probe-zx9' },
  admin_user_timeline: { p_user_id: MISSING_UUID, p_limit: 5 },
  admin_force_logout: { p_user_id: MISSING_UUID, p_reason: 'probe' },
  admin_set_role: { p_user_id: MISSING_UUID, p_role: 'car_owner', p_reason: 'probe' },
  admin_add_user_note: { p_user_id: MISSING_UUID, p_note: 'probe' },
  admin_funnel: { p_days: 7 },
  admin_cohorts: { p_weeks: 6 },
  admin_lifecycle: {},
  admin_screen_funnel: { p_days: 7 },
  admin_error_groups: { p_days: 7 },
  admin_audit_feed: { p_limit: 5 },
  admin_system_health: {},
  admin_live_orders: {},
  admin_order_detail: { p_order_id: MISSING_UUID },
  admin_force_cancel_order: { p_order_id: MISSING_UUID, p_reason: 'probe' },
  admin_delete_rating: { p_rating_id: MISSING_UUID },
  admin_delete_warning: { p_warning_id: MISSING_UUID, p_note: 'probe' },
  admin_issue_warning: { p_user_id: MISSING_UUID, p_category: 'other', p_message: 'probe' },
  // الفلتر p_provider_id وصل مع آخر ملف SQL المعلّق — غيابه يعني PGRST202.
  admin_list_rating_reviews: { p_status: 'all', p_page: 1, p_page_size: 1, p_provider_id: MISSING_UUID },
};

async function probeOne(name: string): Promise<boolean> {
  try {
    const { error } = await supabase.rpc(name as never, (PROBE_ARGS[name] ?? { p_user_id: MISSING_UUID }) as never);
    return !(error && isMissingFunctionError(error));
  } catch {
    return false;
  }
}

export function capability(name: string): boolean | undefined {
  return cache.get(name);
}

export async function ensureCapability(name: string): Promise<boolean> {
  const c = cache.get(name);
  if (c !== undefined) return c;
  const running = inflight.get(name);
  if (running) return running;
  const p = probeOne(name).then((ok) => {
    cache.set(name, ok);
    inflight.delete(name);
    return ok;
  });
  inflight.set(name, p);
  return p;
}

export async function ensureAll(names: string[]): Promise<Record<string, boolean>> {
  const vals = await Promise.all(names.map((n) => ensureCapability(n)));
  return Object.fromEntries(names.map((n, i) => [n, vals[i]]));
}

/** RPCs that arrive with supabase/pending/admin_control_center.sql (and admin_fixes_2026-11-30.sql). */
export const PENDING_RPCS = [
  'admin_user_search',
  'admin_user_timeline',
  'admin_force_logout',
  'admin_set_role',
  'admin_add_user_note',
  'admin_funnel',
  'admin_cohorts',
  'admin_lifecycle',
  'admin_screen_funnel',
  'admin_error_groups',
  'admin_audit_feed',
  'admin_system_health',
  'admin_live_orders',
  'admin_order_detail',
  'admin_force_cancel_order',
  'admin_delete_rating',
  'admin_list_rating_reviews',
  'admin_delete_warning',
  'admin_issue_warning',
];
