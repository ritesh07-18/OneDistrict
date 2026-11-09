/** @type {import('tailwindcss').Config} */
export default {
  content: [
    "./index.html",
    "./src/**/*.{js,ts,jsx,tsx}",
  ],
  theme: {
    extend: {
      colors: {
        dark: {
          root: '#080E1B',
          sidebar: '#0B1730',
          card: '#111C30',
          panel: '#17243A',
          border: '#26354B',
        },
        brand: {
          navy: '#0B2463',
          blue: '#245BDB',
          active: '#3478F6',
          orange: '#FF7900',
          green: '#10B981',
        }
      }
    },
  },
  plugins: [],
}
