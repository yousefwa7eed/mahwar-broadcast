const LS_KEY = 'mahwar.control.settings.v1';

export type AppSettings = {
  aiBaseUrl: string;
  aiModel: string;
  aiTemperature: number;
  refreshSeconds: number;
  compactTables: boolean;
  soundOnError: boolean;
};

const DEFAULTS: AppSettings = {
  aiBaseUrl: 'https://api.openai.com/v1',
  aiModel: 'gpt-4o-mini',
  aiTemperature: 0.2,
  refreshSeconds: 60,
  compactTables: false,
  soundOnError: false,
};

let cache: AppSettings | null = null;
const listeners = new Set<() => void>();

export function getSettings(): AppSettings {
  if (cache) return cache;
  try {
    cache = { ...DEFAULTS, ...(JSON.parse(localStorage.getItem(LS_KEY) ?? '{}') as Partial<AppSettings>) };
  } catch {
    cache = { ...DEFAULTS };
  }
  return cache;
}

export function setSettings(patch: Partial<AppSettings>) {
  cache = { ...getSettings(), ...patch };
  localStorage.setItem(LS_KEY, JSON.stringify(cache));
  listeners.forEach((fn) => fn());
}

export function onSettings(fn: () => void) {
  listeners.add(fn);
  return () => listeners.delete(fn);
}

/* ── AI key: Electron safeStorage when available, else localStorage ── */
type SecureBridge = {
  secureGet?: () => Promise<string | null>;
  secureSet?: (v: string) => Promise<boolean>;
};

const bridge = (window as unknown as { mahwar?: SecureBridge }).mahwar;

export async function getAiKey(): Promise<string> {
  if (bridge?.secureGet) {
    try {
      const v = await bridge.secureGet();
      if (v != null) return v;
    } catch {
      /* fall through */
    }
  }
  return localStorage.getItem('mahwar.ai.key') ?? '';
}

export async function setAiKey(key: string): Promise<void> {
  if (bridge?.secureSet) {
    try {
      await bridge.secureSet(key);
      return;
    } catch {
      /* fall through */
    }
  }
  localStorage.setItem('mahwar.ai.key', key);
}

export const hasElectron = Boolean(bridge);
