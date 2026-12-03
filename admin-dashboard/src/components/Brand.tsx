import brandUrl from '../assets/brand.png';

export function Brand({ compact }: { compact?: boolean }) {
  return (
    <div className="brand">
      <span className="brand-mark" aria-hidden>
        <img src={brandUrl} alt="" draggable={false} />
      </span>
      {!compact ? (
        <span className="brand-text">
          <b>محور</b>
          <span>Control Tower</span>
        </span>
      ) : null}
    </div>
  );
}
