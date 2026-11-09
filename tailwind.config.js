/** @type {import('tailwindcss').Config} */
export default {
  content: [
    "./index.html",
    "./src/**/*.{js,ts,jsx,tsx}",
  ],
  theme: {
    extend: {
      colors: {
        brand: {
          navy: '#0B1F4E',
          royal: '#2563EB',
          lightBlue: '#EFF6FF',
          orange: '#F97316',
          green: '#16A34A',
          bg: '#F8FAFC',
        }
      }
    },
  },
  plugins: [],
}
