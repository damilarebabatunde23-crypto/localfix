/** @type {import('tailwindcss').Config} */
export default {
  content: ['./index.html', './src/**/*.{js,ts,jsx,tsx}'],
  darkMode: 'class',
  theme: {
    extend: {
      colors: {
        // Brand tokens — LocalFix Trade Blue + Tool Orange + Industrial Charcoal
        primary: {
          DEFAULT: '#1580D8',
          50: '#EFF6FF',
          100: '#DBEAFE',
          200: '#BFDBFE',
          300: '#93C5FD',
          400: '#38BDF8',
          500: '#2196F3',
          600: '#1580D8',
          700: '#0D5FA8',
          800: '#0D47A1',
          900: '#0A2E66',
          950: '#071B3D',
        },
        secondary: '#F58220',
        'tool-orange': '#F58220',
        'soft-violet': '#EBF3FA',
        'dark-bg': '#12161F',
        'dark-surface': '#242B3A',
        'dark-card': '#1B212E',
        'light-bg': '#F2F5F9',
        'light-surface': '#FFFFFF',
        success: '#10B981',
        error: '#EF4444',
        warning: '#F58220',
        border: '#2D3648',
      },
      fontFamily: {
        sans: ['Inter', 'system-ui', '-apple-system', 'sans-serif'],
      },
      backdropBlur: {
        xs: '2px',
      },
      boxShadow: {
        'glass': '0 6px 18px rgba(14, 10, 26, 0.28)',
        'glass-sm': '0 2px 8px rgba(14, 10, 26, 0.2)',
        'clay': '0 6px 18px rgba(14, 10, 26, 0.28)',
        'clay-inset': 'inset 0 1px 3px rgba(0,0,0,0.25)',
        'glow': '0 2px 6px rgba(14, 10, 26, 0.25)',
        'glow-sm': '0 1px 3px rgba(14, 10, 26, 0.2)',
        'purple-lg': '0 8px 24px rgba(14, 10, 26, 0.3)',
        'purple-sm': '0 2px 8px rgba(14, 10, 26, 0.2)',
      },
      borderRadius: {
        '2xl': '1rem',
        '3xl': '1.5rem',
        '4xl': '2rem',
      },
      animation: {
        'slide-up': 'slideUp 0.3s ease-out',
        'slide-down': 'slideDown 0.3s ease-out',
        'fade-in': 'fadeIn 0.2s ease-out',
                        'shimmer': 'shimmer 1.5s ease-in-out infinite',
        'spin-slow': 'spin 3s linear infinite',
      },
      keyframes: {
        slideUp: {
          '0%': { opacity: '0', transform: 'translateY(20px)' },
          '100%': { opacity: '1', transform: 'translateY(0)' },
        },
        slideDown: {
          '0%': { opacity: '0', transform: 'translateY(-20px)' },
          '100%': { opacity: '1', transform: 'translateY(0)' },
        },
        fadeIn: {
          '0%': { opacity: '0' },
          '100%': { opacity: '1' },
        },
        pulseGlow: {
          '0%, 100%': { boxShadow: '0 0 10px rgba(21, 128, 216, 0.3)' },
          '50%': { boxShadow: '0 0 25px rgba(21, 128, 216, 0.6)' },
        },
        float: {
          '0%, 100%': { transform: 'translateY(0px)' },
          '50%': { transform: 'translateY(-6px)' },
        },
        shimmer: {
          '0%': { backgroundPosition: '-200% 0' },
          '100%': { backgroundPosition: '200% 0' },
        },
      },
      backgroundImage: {
        'gradient-purple': 'linear-gradient(135deg, #1580D8, #2196F3)',
        'gradient-dark': 'linear-gradient(#12161F, #12161F)',
        'gradient-glass': 'linear-gradient(#1B212E, #1B212E)',
        'shimmer-gradient': 'linear-gradient(90deg, transparent 0%, rgba(255,255,255,0.06) 50%, transparent 100%)',
      },
    },
  },
  plugins: [],
}
