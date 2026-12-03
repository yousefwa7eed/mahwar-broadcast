import { useMemo, useState, type ReactNode } from 'react';
import { Icon } from './Icon';

export type Column<T> = {
  key: string;
  label: string;
  render: (row: T) => ReactNode;
  sort?: (a: T, b: T) => number;
  align?: 'start' | 'end';
  width?: number | string;
  title?: string;
};

export function DataTable<T>({
  rows,
  cols,
  rowKey,
  onRow,
  empty,
  defaultSort,
  rowClass,
  footer,
}: {
  rows: T[];
  cols: Column<T>[];
  rowKey: (r: T, i: number) => string;
  onRow?: (r: T) => void;
  empty?: ReactNode;
  defaultSort?: string;
  rowClass?: (r: T) => string;
  footer?: ReactNode;
}) {
  const [sortKey, setSortKey] = useState<string | null>(defaultSort ?? null);
  const [asc, setAsc] = useState(true);

  const sorted = useMemo(() => {
    if (!sortKey) return rows;
    const col = cols.find((c) => c.key === sortKey);
    if (!col?.sort) return rows;
    const out = [...rows].sort(col.sort);
    return asc ? out : out.reverse();
  }, [rows, sortKey, asc, cols]);

  return (
    <div className="table-wrap">
      <table className="data">
        <thead>
          <tr>
            {cols.map((c) => (
              <th
                key={c.key}
                style={{ width: c.width, textAlign: c.align === 'end' ? 'end' : undefined }}
                title={c.title}
                className={c.sort ? 'sortable' : undefined}
                onClick={
                  c.sort
                    ? () => {
                        if (sortKey === c.key) setAsc((v) => !v);
                        else {
                          setSortKey(c.key);
                          setAsc(true);
                        }
                      }
                    : undefined
                }
              >
                {c.label}
                {sortKey === c.key ? (
                  <span style={{ marginInlineStart: 4, opacity: 0.8 }}>
                    <Icon name={asc ? 'chevronU' : 'chevronD'} size={11} />
                  </span>
                ) : null}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {sorted.length === 0 ? (
            <tr>
              <td colSpan={cols.length}>{empty ?? <div className="empty">لا بيانات</div>}</td>
            </tr>
          ) : (
            sorted.map((r, i) => (
              <tr
                key={rowKey(r, i)}
                className={[onRow ? 'clickable' : '', rowClass?.(r) ?? ''].filter(Boolean).join(' ')}
                onClick={onRow ? () => onRow(r) : undefined}
              >
                {cols.map((c) => (
                  <td key={c.key} style={{ textAlign: c.align === 'end' ? 'end' : undefined }}>
                    {c.render(r)}
                  </td>
                ))}
              </tr>
            ))
          )}
        </tbody>
        {footer}
      </table>
    </div>
  );
}
