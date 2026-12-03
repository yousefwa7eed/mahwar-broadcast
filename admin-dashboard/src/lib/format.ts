const LOC = 'ar-EG-u-nu-latn';

export const fmtNum = (v: unknown): string => {
  const n = Number(v);
  if (!Number.isFinite(n)) return '—';
  return n.toLocaleString(LOC);
};

export const fmtPct = (v: unknown, digits = 1): string => {
  const n = Number(v);
  if (!Number.isFinite(n)) return '—';
  return `${n.toFixed(digits)}%`;
};

export const fmtBytes = (v: unknown): string => {
  const n = Number(v);
  if (!Number.isFinite(n) || n < 0) return '—';
  if (n < 1024) return `${Math.round(n)} بايت`;
  const units = ['ك.ب', 'م.ب', 'ج.ب', 'ت.ب'];
  let x = n / 1024;
  let i = 0;
  while (x >= 1024 && i < units.length - 1) {
    x /= 1024;
    i++;
  }
  return `${x.toFixed(x >= 100 ? 0 : 1)} ${units[i]}`;
};

export const fmtMoney = (v: unknown, currency = 'ج.م'): string => {
  if (v == null) return '—';
  const n = Number(v);
  if (!Number.isFinite(n)) return '—';
  return `${n.toLocaleString(LOC, { maximumFractionDigits: 0 })} ${currency}`;
};

const dtFmt = new Intl.DateTimeFormat(LOC, { dateStyle: 'medium', timeStyle: 'short' });
const dFmt = new Intl.DateTimeFormat(LOC, { dateStyle: 'medium' });
const tFmt = new Intl.DateTimeFormat(LOC, { hour: '2-digit', minute: '2-digit', hour12: false });

export const fmtDateTime = (v: unknown): string => {
  if (!v) return '—';
  const d = new Date(String(v));
  return Number.isNaN(d.getTime()) ? '—' : dtFmt.format(d);
};
export const fmtDate = (v: unknown): string => {
  if (!v) return '—';
  const d = new Date(String(v));
  return Number.isNaN(d.getTime()) ? '—' : dFmt.format(d);
};
export const fmtTime = (v: unknown): string => {
  if (!v) return '—';
  const d = new Date(String(v));
  return Number.isNaN(d.getTime()) ? '—' : tFmt.format(d);
};

export function fmtAgo(v: unknown): string {
  if (!v) return '—';
  const t = new Date(String(v)).getTime();
  if (Number.isNaN(t)) return '—';
  const s = Math.max(0, Math.round((Date.now() - t) / 1000));
  if (s < 45) return 'الآن';
  if (s < 3600) return `قبل ${Math.round(s / 60)} د`;
  if (s < 86400) return `قبل ${Math.round(s / 3600)} س`;
  if (s < 86400 * 30) return `قبل ${Math.round(s / 86400)} يوم`;
  return fmtDate(v);
}

export function fmtDuration(sec: unknown): string {
  const n = Math.round(Number(sec));
  if (!Number.isFinite(n) || n <= 0) return '—';
  if (n < 60) return `${n} ث`;
  const m = Math.floor(n / 60);
  if (m < 60) return `${m} د ${n % 60} ث`;
  const h = Math.floor(m / 60);
  if (h < 24) return `${h} س ${m % 60} د`;
  return `${Math.floor(h / 24)} ي ${h % 24} س`;
}

export const fmtMeters = (m: unknown): string => {
  const n = Number(m);
  if (!Number.isFinite(n) || n <= 0) return '—';
  return n >= 1000 ? `${(n / 1000).toFixed(1)} كم` : `${Math.round(n)} م`;
};

export const initials = (name: unknown): string => {
  const s = String(name ?? '').trim();
  if (!s) return '؟';
  const parts = s.split(/\s+/).slice(0, 2);
  return parts.map((p) => p[0]).join('');
};

export const shortId = (id: unknown): string => String(id ?? '').slice(0, 8);

export const yesNo = (v: unknown): string => (v ? 'نعم' : 'لا');
