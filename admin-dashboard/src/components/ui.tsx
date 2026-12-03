import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
  type ReactNode,
  type ButtonHTMLAttributes,
  type InputHTMLAttributes,
  type SelectHTMLAttributes,
} from 'react';
import { createPortal } from 'react-dom';
import { Icon } from './Icon';
import type { BadgeTone } from '../lib/constants';

/* ───────────────────────── toasts ───────────────────────── */
type Tone = 'ok' | 'err' | 'info';
type ToastItem = { id: number; text: string; tone: Tone };
const ToastCtx = createContext<{ push: (text: string, tone?: Tone) => void }>({ push: () => {} });
export const useToast = () => useContext(ToastCtx);

let toastSeq = 1;
export function ToastHost({ children }: { children: ReactNode }) {
  const [items, setItems] = useState<ToastItem[]>([]);
  const push = useCallback((text: string, tone: Tone = 'info') => {
    const id = toastSeq++;
    setItems((xs) => [...xs, { id, text, tone }]);
    window.setTimeout(() => setItems((xs) => xs.filter((x) => x.id !== id)), 3800);
  }, []);
  const value = useMemo(() => ({ push }), [push]);
  return (
    <ToastCtx.Provider value={value}>
      {children}
      {createPortal(
        <div className="toasts" role="status" aria-live="polite">
          {items.map((t) => (
            <div key={t.id} className={`toast ${t.tone === 'ok' ? 'ok' : t.tone === 'err' ? 'err' : ''}`}>
              {t.text}
            </div>
          ))}
        </div>,
        document.body,
      )}
    </ToastCtx.Provider>
  );
}

/* ───────────────────────── buttons / inputs ───────────────────────── */
type BtnProps = ButtonHTMLAttributes<HTMLButtonElement> & {
  variant?: 'primary' | 'ghost' | 'danger' | 'soft-danger' | 'soft-ok' | 'link';
  size?: 'sm' | 'md';
  icon?: string;
  busy?: boolean;
};
export function Btn({ variant = 'primary', size = 'md', icon, busy, children, className = '', ...rest }: BtnProps) {
  const cls = [
    'btn',
    variant !== 'primary' ? variant : '',
    size === 'sm' ? 'sm' : '',
    className,
  ].filter(Boolean).join(' ');
  return (
    <button className={cls} {...rest} disabled={rest.disabled || busy}>
      {busy ? <span className="spinner" aria-hidden /> : icon ? <Icon name={icon} size={15} /> : null}
      {children}
    </button>
  );
}

export function Field({ label, children, hint }: { label: string; children: ReactNode; hint?: string }) {
  return (
    <div className="field">
      <label>{label}</label>
      {children}
      {hint ? <span className="tiny muted">{hint}</span> : null}
    </div>
  );
}

export const Input = (p: InputHTMLAttributes<HTMLInputElement>) => (
  <input className={`input ${p.className ?? ''}`} {...p} />
);
export const Select = (p: SelectHTMLAttributes<HTMLSelectElement>) => (
  <select className={`select ${p.className ?? ''}`} {...p} />
);

export function Chip({ on, children, onClick, title }: { on?: boolean; children: ReactNode; onClick?: () => void; title?: string }) {
  return (
    <button type="button" className={`chip ${on ? 'on' : ''}`} onClick={onClick} title={title}>
      {children}
    </button>
  );
}

export function Badge({ tone = '', children, title }: { tone?: BadgeTone; children: ReactNode; title?: string }) {
  return <span className={`badge ${tone}`} title={title}>{children}</span>;
}

/* ───────────────────────── layout bits ───────────────────────── */
export function Card({ children, className = '', ...rest }: { children: ReactNode; className?: string } & React.HTMLAttributes<HTMLDivElement>) {
  return <div className={`card ${className}`} {...rest}>{children}</div>;
}

export function CardHead({ icon, title, hint, right }: { icon?: string; title: string; hint?: string; right?: ReactNode }) {
  return (
    <div className="card-head">
      {icon ? <span className="ico"><Icon name={icon} size={16} /></span> : null}
      <h3>{title}</h3>
      {hint ? <span className="hint">{hint}</span> : null}
      <span className="spacer" />
      {right}
    </div>
  );
}

export function Empty({ icon = 'inbox', title, hint }: { icon?: string; title: string; hint?: string }) {
  return (
    <div className="empty">
      <span className="big"><Icon name={icon} size={22} /></span>
      <b>{title}</b>
      {hint ? <span>{hint}</span> : null}
    </div>
  );
}

export function Skel({ h = 14, w = '100%', r = 8 }: { h?: number; w?: number | string; r?: number }) {
  return <span className="skeleton" style={{ display: 'block', height: h, width: w, borderRadius: r }} />;
}

export function LoadingBlock({ rows = 4 }: { rows?: number }) {
  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 10, padding: 4 }}>
      {Array.from({ length: rows }).map((_, i) => (
        <Skel key={i} h={16} w={`${92 - i * 7}%`} />
      ))}
    </div>
  );
}

export function ErrorBlock({ text, retry }: { text: string; retry?: () => void }) {
  return (
    <div className="banner danger">
      <Icon name="alert" size={16} />
      <span className="grow">{text}</span>
      {retry ? <Btn size="sm" variant="ghost" onClick={retry}>إعادة المحاولة</Btn> : null}
    </div>
  );
}

/* ───────────────────────── charts ───────────────────────── */
export function Sparkline({ values, color = 'var(--accent)', width = 108, height = 34, fill = true }: { values: number[]; color?: string; width?: number; height?: number; fill?: boolean }) {
  const id = useMemo(() => 'sp' + Math.random().toString(36).slice(2, 8), []);
  if (!values.length) return null;
  const max = Math.max(...values, 1);
  const min = Math.min(...values, 0);
  const span = max - min || 1;
  const step = width / Math.max(1, values.length - 1);
  const pts = values.map((v, i) => [i * step, height - 3 - ((v - min) / span) * (height - 8)] as const);
  const line = pts.map(([x, y], i) => `${i ? 'L' : 'M'}${x.toFixed(1)} ${y.toFixed(1)}`).join(' ');
  const area = `${line} L${width} ${height} L0 ${height} Z`;
  return (
    <svg width={width} height={height} viewBox={`0 0 ${width} ${height}`} aria-hidden className="spark">
      <defs>
        <linearGradient id={id} x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stopColor={color} stopOpacity="0.35" />
          <stop offset="100%" stopColor={color} stopOpacity="0" />
        </linearGradient>
      </defs>
      {fill ? <path d={area} fill={`url(#${id})`} /> : null}
      <path d={line} fill="none" stroke={color} strokeWidth="1.6" strokeLinecap="round" strokeLinejoin="round" />
      <circle cx={pts[pts.length - 1][0]} cy={pts[pts.length - 1][1]} r="2" fill={color} />
    </svg>
  );
}

export function BarList({ rows, color = 'var(--accent)', onClick }: { rows: { label: string; value: number; hint?: string }[]; color?: string; onClick?: (label: string) => void }) {
  const max = Math.max(...rows.map((r) => r.value), 1);
  return (
    <div className="bars">
      {rows.map((r, i) => (
        <div className="bar-row" key={r.label + i} onClick={() => onClick?.(r.label)} style={onClick ? { cursor: 'pointer' } : undefined} title={r.hint}>
          <span className="lbl" title={r.label}>{r.label}</span>
          <span className="bar-track">
            <span className="bar-fill" style={{ width: `${Math.max(2, (r.value / max) * 100)}%`, background: color }} />
          </span>
          <span className="val">{r.value.toLocaleString('ar-EG-u-nu-latn')}</span>
        </div>
      ))}
    </div>
  );
}

export function FunnelView({ steps }: { steps: { label: string; count: number; ofFirst: number; ofPrev: number; droppedFromPrev: number }[] }) {
  const max = Math.max(...steps.map((s) => s.count), 1);
  return (
    <div className="funnel">
      {steps.map((s, i) => (
        <div className="funnel-step" key={s.label}>
          <span className="lbl">
            {s.label}
            {i > 0 ? <span className="drop" style={{ display: 'block' }}>−{s.droppedFromPrev.toLocaleString('ar-EG-u-nu-latn')} توقفوا</span> : null}
          </span>
          <span className="track">
            <span className="fill" style={{ width: `${Math.max(1.5, (s.count / max) * 100)}%` }} />
          </span>
          <span className="meta">
            <b>{s.count.toLocaleString('ar-EG-u-nu-latn')}</b>
            <span style={{ display: 'block', fontSize: 10.5 }}>
              {s.ofFirst}% من البداية{i > 0 ? ` · ${s.ofPrev}% استمرار` : ''}
            </span>
          </span>
        </div>
      ))}
    </div>
  );
}

/* ───────────────────────── drawer / dialog ───────────────────────── */
export function Drawer({ open, onClose, head, tabs, body }: { open: boolean; onClose: () => void; head: ReactNode; tabs?: ReactNode; body: ReactNode }) {
  useEffect(() => {
    if (!open) return;
    const h = (e: KeyboardEvent) => { if (e.key === 'Escape') onClose(); };
    window.addEventListener('keydown', h);
    const prev = document.body.style.overflow;
    document.body.style.overflow = 'hidden';
    return () => { window.removeEventListener('keydown', h); document.body.style.overflow = prev; };
  }, [open, onClose]);
  if (!open) return null;
  return createPortal(
    <div className="overlay" onMouseDown={(e) => { if (e.target === e.currentTarget) onClose(); }}>
      <aside className="drawer" role="dialog" aria-modal="true">
        <div className="drawer-head">
          <div className="titles">{head}</div>
          <Btn variant="ghost" size="sm" icon="x" onClick={onClose} aria-label="إغلاق" />
        </div>
        {tabs ? <div className="drawer-tabs">{tabs}</div> : null}
        <div className="drawer-body">{body}</div>
      </aside>
    </div>,
    document.body,
  );
}

export function ConfirmDialog({ open, title, text, confirmLabel = 'تأكيد', danger, onConfirm, onClose, children }: {
  open: boolean; title: string; text?: string; confirmLabel?: string; danger?: boolean;
  onConfirm: () => void | Promise<void>; onClose: () => void; children?: ReactNode;
}) {
  const [busy, setBusy] = useState(false);
  useEffect(() => { if (open) setBusy(false); }, [open]);
  if (!open) return null;
  return createPortal(
    <div className="overlay" style={{ justifyContent: 'center', alignItems: 'center' }} onMouseDown={(e) => { if (e.target === e.currentTarget) onClose(); }}>
      <div className="confirm-box" role="alertdialog" aria-modal="true">
        <h3>{title}</h3>
        {text ? <p>{text}</p> : null}
        {children}
        <div className="actions" style={{ marginTop: 16 }}>
          <Btn variant="ghost" onClick={onClose}>إلغاء</Btn>
          <Btn variant={danger ? 'danger' : 'primary'} busy={busy} onClick={async () => {
            setBusy(true);
            try { await onConfirm(); } finally { setBusy(false); }
          }}>{confirmLabel}</Btn>
        </div>
      </div>
    </div>,
    document.body,
  );
}

/* ───────────────────────── misc ───────────────────────── */
export function Pager({ page, pages, total, onPrev, onNext }: { page: number; pages: number; total?: number; onPrev: () => void; onNext: () => void }) {
  return (
    <div className="pager">
      <span>صفحة {page} من {pages}{total != null ? ` · ${total.toLocaleString('ar-EG-u-nu-latn')} صف` : ''}</span>
      <span className="spacer" />
      <Btn size="sm" variant="ghost" icon="chevronR" onClick={onPrev} disabled={page <= 1} aria-label="السابق" />
      <Btn size="sm" variant="ghost" icon="chevronL" onClick={onNext} disabled={page >= pages} aria-label="التالي" />
    </div>
  );
}

export function Tabs<T extends string>({ value, options, onChange }: { value: T; options: { value: T; label: string }[]; onChange: (v: T) => void }) {
  return (
    <div className="tabs">
      {options.map((o) => (
        <button key={o.value} type="button" className={value === o.value ? 'on' : ''} onClick={() => onChange(o.value)}>
          {o.label}
        </button>
      ))}
    </div>
  );
}
