import { supabase } from './supabase';

type Args = Record<string, unknown>;

type CacheEntry = { at: number; data: unknown };
const cache = new Map<string, CacheEntry>();
const inflight = new Map<string, Promise<unknown>>();

/** RPCs the live project does not expose yet (missing migration). */
export const missingFns = new Set<string>();
const missingListeners = new Set<() => void>();

export function onMissingChange(fn: () => void) {
  missingListeners.add(fn);
  return () => missingListeners.delete(fn);
}

const keyOf = (name: string, args: Args) => name + '|' + stableStringify(args);

function stableStringify(v: unknown): string {
  if (v === null || typeof v !== 'object') return JSON.stringify(v);
  if (Array.isArray(v)) return '[' + v.map(stableStringify).join(',') + ']';
  const o = v as Record<string, unknown>;
  return '{' + Object.keys(o).sort().map((k) => JSON.stringify(k) + ':' + stableStringify(o[k])).join(',') + '}';
}

export function isMissingFunctionError(err: unknown): boolean {
  const e = err as { code?: string; message?: string; details?: string } | null;
  if (!e) return false;
  return (
    e.code === 'PGRST202' ||
    /could not find the function|schema cache/i.test(e.message ?? '') ||
    /does not exist/i.test(e.details ?? '')
  );
}

/** Compact, human error text for banners. Never hides the server code. */
export function rpcErrorText(err: unknown): string {
  const e = err as { code?: string; message?: string } | null;
  if (!e) return 'خطأ غير معروف';
  if (isMissingFunctionError(err)) return 'الدالة غير مثبّتة على الخادم بعد';
  const msg = (e.message ?? '').replace(/^.*?:\s*/, '');
  return e.code ? `${e.code}: ${msg}` : msg;
}

export type RpcOptions = { fresh?: boolean; ttlMs?: number };

/**
 * One RPC call, de-duplicated and cached briefly.
 * Views that need many sources call this in parallel; identical calls that
 * happen in the same render share a single network round trip.
 */
export async function rpc<T = unknown>(name: string, args: Args = {}, opts: RpcOptions = {}): Promise<T> {
  const ttl = opts.ttlMs ?? 30_000;
  const k = keyOf(name, args);
  const hit = cache.get(k);
  if (!opts.fresh && hit && Date.now() - hit.at < ttl) return hit.data as T;

  const running = inflight.get(k);
  if (running) return running as Promise<T>;

  const p = (async () => {
    const { data, error } = await supabase.rpc(name as never, args as never);
    if (error) {
      if (isMissingFunctionError(error)) {
        if (!missingFns.has(name)) {
          missingFns.add(name);
          missingListeners.forEach((fn) => fn());
        }
        throw error;
      }
      throw error;
    }
    cache.set(k, { at: Date.now(), data });
    return data;
  })();

  inflight.set(k, p);
  try {
    return (await p) as T;
  } finally {
    inflight.delete(k);
  }
}

/** Same as rpc() but returns null instead of throwing — for optional sources. */
export async function rpcOptional<T = unknown>(name: string, args: Args = {}, opts: RpcOptions = {}): Promise<T | null> {
  try {
    return await rpc<T>(name, args, opts);
  } catch {
    return null;
  }
}

export function invalidate(prefix?: string) {
  if (!prefix) {
    cache.clear();
    return;
  }
  for (const k of cache.keys()) if (k.startsWith(prefix)) cache.delete(k);
}
