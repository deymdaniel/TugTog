import type { Config } from 'tailwindcss';

const config: Config = {
  content: [
    './pages/**/*.{js,ts,jsx,tsx,mdx}',
    './components/**/*.{js,ts,jsx,tsx,mdx}',
    './app/**/*.{js,ts,jsx,tsx,mdx}',
  ],
  darkMode: 'class',
  theme: {
    extend: {
      colors: {
        brand: {
          primary: '#8B5CF6',
          secondary: '#A78BFA',
          accent: '#6D28D9',
          accentLight: '#C4B5FD',
          bgDark: '#18181B',
          surfaceDark: '#27272A',
          surfaceBorder: '#3F3F46',
          mutedText: '#A1A1AA',
        },
      },
      borderRadius: {
        'concentric-outer': '20px',
        'concentric-inner': '12px',
        'concentric-pill': '100px',
      },
      backdropBlur: {
        xs: '2px',
      },
    },
  },
  plugins: [],
};

export default config;
