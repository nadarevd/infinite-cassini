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
                    bg:        '#0E0C0C',
                    surface:   '#090707',
                    surface1:  '#0E0C0C',
                    surface2:  '#090707',
                    surface3:  '#151112',
                    hairline:  '#2B2829',
                    border:    '#2B2829',
                    green:     '#1DB954',
                    blue:      '#007AFF',
                    text:      '#F5F1F1',
                    text2:     '#AAA2A4',
                    text3:     '#736D6F',
                },
            },
            fontFamily: {
                sans: ['"Geist Mono Variable"', '"Geist Mono"', 'ui-monospace', 'SFMono-Regular', 'Menlo', 'Monaco', 'Consolas', '"Liberation Mono"', '"Courier New"', 'monospace'],
                mono: ['"Geist Mono Variable"', '"Geist Mono"', 'ui-monospace', 'SFMono-Regular', 'Menlo', 'Monaco', 'Consolas', '"Liberation Mono"', '"Courier New"', 'monospace'],
            },
            borderRadius: {
                ss: '6px',
            },
        },
    },
    plugins: [],
}
