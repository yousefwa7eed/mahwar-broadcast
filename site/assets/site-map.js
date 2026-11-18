/*
  Public coverage map + aggregate counters for mahwar.app.

  Basemap: OpenStreetMap raster tiles rendered by Leaflet (both bundled
  locally under /assets/vendor/leaflet). Keyless and free; OSM's tile usage
  policy allows light interactive viewing, requires visible attribution and
  forbids bulk downloading — so we never preload or cache tiles.

  Data: two anon-executable RPCs:
    public_site_stats()   -> aggregate counters only
    public_provider_map() -> workshop-level listing (no phone, no full name,
                             no live heartbeat position; coordinates are
                             already rounded to ~1 km server-side).

  If either call fails the static values already present in the HTML stay
  untouched, so the section degrades to a readable block instead of breaking.
*/
(() => {
  const SUPABASE_URL = 'https://trgesfzojaoirutkkfcs.supabase.co';
  const SUPABASE_ANON_KEY =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InRyZ2VzZnpvamFvaXJ1dGtrZmNzIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODYwNTIwMTMsImV4cCI6MjEwMTYyODAxM30.FtFVE8KilYJqU9hATPT1ylrVTjkmVx6UbQMIb_QvcXI';

  const root = document.querySelector('[data-coverage]');
  if (!root) return;

  const isEn = document.documentElement.lang === 'en';
  const T = isEn
    ? {
        loading: 'Loading provider locations…',
        empty: 'No provider has set a workshop location yet.',
        failed: 'The live map could not load right now.',
        unrated: 'No ratings yet',
      }
    : {
        loading: 'جارٍ تحميل مواقع المزوّدين…',
        empty: 'لم يحدّد أي مزوّد موقع ورشة بعد.',
        failed: 'تعذّر تحميل الخريطة الآن.',
        unrated: 'بلا تقييمات بعد',
      };

  const SERVICES = {
    crane: { ar: 'ونش وسحب', en: 'Towing' },
    battery: { ar: 'بطاريات', en: 'Battery' },
    tire: { ar: 'إطارات', en: 'Tires' },
    fuel: { ar: 'وقود', en: 'Fuel' },
    mechanical: { ar: 'ميكانيكا', en: 'Mechanical' },
  };

  const EGYPT_VIEW = { center: [26.9, 30.8], zoom: 6 };

  const canvasEl = root.querySelector('[data-map-canvas]');
  const statusEl = root.querySelector('[data-map-status]');
  const listEl = root.querySelector('[data-provider-list]');
  const statEls = root.querySelectorAll('[data-stat]');

  const L = window.L;
  let map = null;

  function initMap() {
    if (!L || !canvasEl) return null;
    const instance = L.map(canvasEl, {
      center: EGYPT_VIEW.center,
      zoom: EGYPT_VIEW.zoom,
      scrollWheelZoom: false,
      zoomControl: true,
    });
    instance.attributionControl.setPrefix(false);
    L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
      subdomains: 'abc',
      maxZoom: 19,
      attribution: isEn
        ? '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors'
        : '&copy; مساهمو <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>',
    }).addTo(instance);
    return instance;
  }

  async function rpc(fn) {
    const res = await fetch(`${SUPABASE_URL}/rest/v1/rpc/${fn}`, {
      method: 'POST',
      headers: {
        apikey: SUPABASE_ANON_KEY,
        Authorization: `Bearer ${SUPABASE_ANON_KEY}`,
        'Content-Type': 'application/json',
      },
      body: '{}',
    });
    if (!res.ok) throw new Error(`${fn} responded ${res.status}`);
    return res.json();
  }

  const fmt = (n) => (typeof n === 'number' ? n.toLocaleString('en-US') : '—');
  const providerName = (p) => p.workshop_name || (isEn ? 'Service provider' : 'مزوّد خدمة');

  function renderStats(stats) {
    if (!stats) return;
    const values = {
      total_orders: stats.total_orders,
      completed_orders: stats.completed_orders,
      ratings_count: stats.ratings_count,
      services_count: stats.services_count,
    };
    statEls.forEach((el) => {
      const key = el.getAttribute('data-stat');
      if (key in values && values[key] !== null && values[key] !== undefined) {
        el.textContent = fmt(Number(values[key]));
      }
    });
  }

  function serviceNames(ids) {
    if (!Array.isArray(ids)) return '';
    return ids
      .map((id) => (SERVICES[id] ? SERVICES[id][isEn ? 'en' : 'ar'] : id))
      .slice(0, 2)
      .join(isEn ? ', ' : '، ');
  }

  function ratingLabel(p) {
    const count = Number(p.rating_count) || 0;
    const avg = Number(p.avg_rating) || 0;
    if (!count) return T.unrated;
    if (count < 3) return `★ ${avg.toFixed(1)} (${count})`;
    return `★ ${avg.toFixed(1)} · ${count}`;
  }

  /* QR target matches the app's provider deep link (lib/features/provider_profile/
     provider_deep_link.dart): `mahwar://provider?id=<uuid>`. Read-only profile. */
  const providerLink = (id) => `mahwar://provider?id=${encodeURIComponent(id)}`;

  let qrLoading = null;
  function loadQrLib() {
    if (window.qrcode) return Promise.resolve();
    if (!qrLoading) {
      qrLoading = new Promise((resolve, reject) => {
        const script = document.createElement('script');
        script.src = '/assets/vendor/qrcode/qrcode.js?v=20261118b';
        script.onload = () => resolve();
        script.onerror = () => {
          qrLoading = null;
          reject(new Error('qrcode failed to load'));
        };
        document.head.appendChild(script);
      });
    }
    return qrLoading;
  }

  function drawQr(host, providerId) {
    loadQrLib()
      .then(() => {
        const qr = window.qrcode(0, 'M');
        qr.addData(providerLink(providerId));
        qr.make();
        host.innerHTML = qr.createSvgTag({ cellSize: 3, margin: 2, scalable: true });
      })
      .catch(() => {
        host.remove();
      });
  }

  function popupNode(p) {
    const box = document.createElement('div');
    box.className = 'pin-popup';
    const name = document.createElement('strong');
    name.textContent = providerName(p);
    const meta = document.createElement('span');
    meta.textContent = [serviceNames(p.services), ratingLabel(p)].filter(Boolean).join(' · ');
    box.append(name, meta);

    if (p.provider_id) {
      const qrHost = document.createElement('div');
      qrHost.className = 'pin-qr';
      const hint = document.createElement('span');
      hint.className = 'pin-qr-hint';
      hint.textContent = isEn ? 'Scan to open in the app' : 'امسح الكود لفتح الملف في التطبيق';
      box.append(qrHost, hint);
      box._qr = qrHost;
    }
    return box;
  }

  function renderPins(providers) {
    if (!map || !L) return;
    const points = [];

    providers.forEach((p) => {
      const lat = Number(p.lat);
      const lng = Number(p.lng);
      if (!Number.isFinite(lat) || !Number.isFinite(lng)) return;

      const icon = L.divIcon({
        className: 'provider-pin',
        html: '<span class="provider-pin-dot"></span>',
        iconSize: [22, 22],
        iconAnchor: [11, 11],
        popupAnchor: [0, -14],
      });

      const popup = popupNode(p);
      const marker = L.marker([lat, lng], {
        icon,
        title: providerName(p),
        alt: providerName(p),
      })
        .bindPopup(popup, { closeButton: false })
        .addTo(map);

      marker.on('popupopen', () => {
        if (popup._qr && !popup._qr.childElementCount) drawQr(popup._qr, p.provider_id);
      });

      points.push([lat, lng]);
    });

    if (points.length) {
      map.fitBounds(L.latLngBounds(points), { padding: [46, 46], maxZoom: 11 });
    }
  }

  function renderList(providers) {
    listEl.replaceChildren();
    providers.forEach((p) => {
      const li = document.createElement('li');

      const name = document.createElement('span');
      name.className = 'p-name';
      name.textContent = providerName(p);

      const meta = document.createElement('span');
      meta.className = 'p-meta';
      meta.textContent = [serviceNames(p.services), ratingLabel(p)].filter(Boolean).join(' · ');

      li.append(name, meta);
      listEl.appendChild(li);
    });
    listEl.hidden = providers.length === 0;
  }

  function setStatus(text) {
    if (!statusEl) return;
    if (!text) {
      statusEl.hidden = true;
      statusEl.textContent = '';
      return;
    }
    statusEl.hidden = false;
    statusEl.textContent = text;
  }

  async function boot() {
    setStatus(T.loading);
    map = initMap();

    const [stats, mapData] = await Promise.all([
      rpc('public_site_stats').catch(() => null),
      rpc('public_provider_map').catch(() => null),
    ]);

    renderStats(stats);

    if (!Array.isArray(mapData)) {
      setStatus(T.failed);
      return;
    }

    renderPins(mapData);
    renderList(mapData);
    setStatus(mapData.length ? '' : T.empty);
  }

  boot().catch(() => {
    setStatus(T.failed);
    if (listEl) listEl.hidden = true;
  });

  window.addEventListener('resize', () => {
    if (map) map.invalidateSize();
  });
})();
