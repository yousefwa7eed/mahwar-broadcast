import { useEffect, useMemo, useRef, useState } from 'react';
import { createPortal } from 'react-dom';
import { Icon } from './Icon';
import { NAV } from '../lib/constants';
import { rpcOptional } from '../lib/rpc';

type Pick = { kind: 'nav' | 'user' | 'action'; key: string; label: string; hint?: string; icon: string; run: () => void };

export function CommandPalette({ open, onClose, go }: { open: boolean; onClose: () => void; go: (path: string) => void }) {
  const [q, setQ] = useState('');
  const [users, setUsers] = useState<{ user_id: string; full_name: string; phone_number: string; role: string }[]>([]);
  const [idx, setIdx] = useState(0);
  const inputRef = useRef<HTMLInputElement>(null);

  useEffect(() => {
    if (open) {
      setQ('');
      setUsers([]);
      setIdx(0);
      setTimeout(() => inputRef.current?.focus(), 20);
    }
  }, [open]);

  useEffect(() => {
    if (!open || q.trim().length < 2) { setUsers([]); return; }
    const t = window.setTimeout(async () => {
      const rows = await rpcOptional<{ user_id: string; full_name: string; phone_number: string; role: string }[]>(
        'admin_list_users',
        { p_search: q.trim(), p_page: 1, p_page_size: 6 },
      );
      setUsers(rows ?? []);
    }, 220);
    return () => window.clearTimeout(t);
  }, [q, open]);

  const picks = useMemo<Pick[]>(() => {
    const s = q.trim().toLowerCase();
    const navPicks: Pick[] = NAV.filter((n) => !s || n.label.toLowerCase().includes(s) || n.key.includes(s)).map((n) => ({
      kind: 'nav', key: n.key, label: n.label, hint: 'انتقال', icon: n.icon, run: () => go(n.key),
    }));
    const userPicks: Pick[] = users.map((u) => ({
      kind: 'user',
      key: u.user_id,
      label: u.full_name || u.phone_number,
      hint: `${u.phone_number} · ${u.user_id.slice(0, 8)}`,
      icon: 'users',
      run: () => go(`users?search=${encodeURIComponent(u.phone_number || u.full_name)}`),
    }));
    const actions: Pick[] = [];
    if (!s) actions.push({ kind: 'action', key: 'copy', label: 'نسخ ملخص التشغيل', hint: 'للاستخدام خارج اللوحة', icon: 'copy', run: () => { onClose(); document.getElementById('ai-open')?.click(); } });
    return [...navPicks, ...userPicks, ...actions];
  }, [q, users, go, onClose]);

  useEffect(() => setIdx(0), [q]);

  if (!open) return null;

  const onKey = (e: React.KeyboardEvent) => {
    if (e.key === 'ArrowDown') { e.preventDefault(); setIdx((i) => Math.min(picks.length - 1, i + 1)); }
    if (e.key === 'ArrowUp') { e.preventDefault(); setIdx((i) => Math.max(0, i - 1)); }
    if (e.key === 'Enter') {
      e.preventDefault();
      const p = picks[idx];
      if (p) { p.run(); onClose(); }
    }
    if (e.key === 'Escape') onClose();
  };

  return createPortal(
    <div className="palette-overlay" onMouseDown={(e) => { if (e.target === e.currentTarget) onClose(); }}>
      <div className="palette" role="dialog" aria-label="لوحة الأوامر">
        <input
          ref={inputRef}
          value={q}
          onChange={(e) => setQ(e.target.value)}
          onKeyDown={onKey}
          placeholder="ابحث عن صفحة، أو اكتب اسم/رقم مستخدم…"
        />
        <div className="results">
          {picks.length === 0 ? <div className="empty">لا نتائج</div> : null}
          {picks.map((p, i) => (
            <div
              key={p.kind + p.key}
              className={`p-item ${i === idx ? 'on' : ''}`}
              onMouseEnter={() => setIdx(i)}
              onClick={() => { p.run(); onClose(); }}
            >
              <span className="ico"><Icon name={p.icon} size={15} /></span>
              <span>{p.label}</span>
              {p.hint ? <span className="hint">{p.hint}</span> : null}
            </div>
          ))}
        </div>
        <div className="foot">
          <span>↑↓ تنقّل</span>
          <span>Enter فتح</span>
          <span>Esc إغلاق</span>
          <span className="spacer" />
          <span>بحث في المستخدمين مباشر</span>
        </div>
      </div>
    </div>,
    document.body,
  );
}
