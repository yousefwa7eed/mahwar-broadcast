(() => {
  const links = Array.from(document.querySelectorAll('.toc a[href^="#"]'));
  if (!links.length || !('IntersectionObserver' in window)) return;

  const targets = new Map();
  links.forEach((link) => {
    const id = link.getAttribute('href').slice(1);
    const el = document.getElementById(decodeURIComponent(id));
    if (el) targets.set(el, link);
  });
  if (!targets.size) return;

  const setActive = (link) => {
    links.forEach((l) => {
      l.classList.toggle('active', l === link);
      if (l === link) l.setAttribute('aria-current', 'true');
      else l.removeAttribute('aria-current');
    });
  };

  const observer = new IntersectionObserver(
    (entries) => {
      const visible = entries
        .filter((e) => e.isIntersecting)
        .sort((a, b) => a.boundingClientRect.top - b.boundingClientRect.top);
      if (visible.length) setActive(targets.get(visible[0].target));
    },
    { rootMargin: '-90px 0px -65% 0px', threshold: 0 },
  );

  targets.forEach((_, el) => observer.observe(el));
})();
