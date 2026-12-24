import { QuickCommandPage } from './pages/QuickCommand';
import { SettingPage } from './pages/Setting';
import { ThemeEditorPage } from './pages/ThemeEditor';
import { restoreAppTheme } from './app-theme';
import './App.css';

const page = new URLSearchParams(window.location.search).get('page');
document.body.dataset.page = page || 'home';
if (page === 'setting' || page === 'theme-editor') restoreAppTheme();

export default function App() {
  if (page === 'setting') {
    return <SettingPage />;
  }
  if (page === 'theme-editor') {
    return <ThemeEditorPage />;
  }
  if (page === 'quick-command') {
    return <QuickCommandPage />;
  }
  return <div>App</div>;
}
