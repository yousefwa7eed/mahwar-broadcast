import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import './styles/app.css';
import { App } from './App';
import { envOk } from './lib/supabase';

if (!envOk) {
  document.getElementById('app')!.innerHTML =
    '<div class="auth-screen"><div class="auth-card"><h1>إعدادات البيئة ناقصة</h1><div class="sub">VITE_SUPABASE_URL و VITE_SUPABASE_ANON_KEY مطلوبان وقت البناء.</div></div></div>';
} else {
  createRoot(document.getElementById('app')!).render(
    <StrictMode>
      <App />
    </StrictMode>,
  );
}
