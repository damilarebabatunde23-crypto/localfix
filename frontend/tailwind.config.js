/** @type {import('tailwindcss').Config} */
export default {
  content: ['./index.html', './src/**/*.{js,ts,jsx,tsx}'],
  darkMode: 'class',
  theme: {
    extend: {
      colors: {
        // Brand tokens
        primary: {
          DEFAULT: '#5B13EC',
          50: '#FAF5FF',
          100: '#F3E8FF',
          200: '#E4D4FD',
          300: '#C4B5FD',
          400: '#8B5CF6',
          500: '#7C3AED',
          600: '#6D2BEA',
          700: '#5B13EC',
          800: '#4C1D95',
          900: '#2E1065',
          950: '#1E0A47',
        },
        secondary: '#7C3AED',
        'soft-violet': '#F3E8FF',
        'dark-bg': '#0E0A1A',
        'dark-surface': '#1E1636',
        'dark-card': '#1A1330',
        'light-bg': '#F4F1FA',
        'light-surface': '#FFFFFF',
        success: '#10B981',
        error: '#EF4444',
        warning: '#F59E0B',
        border: '#312654',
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
          '0%, 100%': { boxShadow: '0 0 10px rgba(109, 40, 217, 0.3)' },
          '50%': { boxShadow: '0 0 25px rgba(109, 40, 217, 0.6)' },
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
        'gradient-purple': 'linear-gradient(#5B13EC, #5B13EC)',
        'gradient-dark': 'linear-gradient(#0E0A1A, #0E0A1A)',
        'gradient-glass': 'linear-gradient(#1A1330, #1A1330)',
        'shimmer-gradient': 'linear-gradient(90deg, transparent 0%, rgba(255,255,255,0.06) 50%, transparent 100%)',
      },
    },
  },
  plugins: [],
}
