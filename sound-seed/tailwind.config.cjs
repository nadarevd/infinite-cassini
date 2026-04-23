/** @type {import('tailwindcss').Config} */
module.exports = {
    content: [
        "./index.html",
        "./src/**/*.{vue,js,ts,jsx,tsx}",
    ],
    theme: {
        extend: {
            colors: {
                ss: {
                    bg:        '#0A0A0A',
                    surface1:  '#141414',
                    surface2:  '#1C1C1C',
                    surface3:  '#242424',
                    border:    '#2A2A2A',
                    green:     '#1DB954',
                    blue:      '#007AFF',
                    text:      '#FFFFFF',
                    text2:     '#8D8D8D',
                    text3:     '#555555',
                },
            },
            borderRadius: {
                ss: '6px',
            },
        },
    },
    plugins: [],
}
