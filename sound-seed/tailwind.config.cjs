const meadow = {
    bg:         '#0A0A0A',
    canvas:     '#0E0E0E',
    panel:      '#121212',
    panel2:     '#161616',
    panel3:     '#1C1C1C',
    line:       '#242424',
    lineStrong: '#323232',
    text:       '#F3EFE8',
    text2:      '#C6BFB5',
    text3:      '#7A746D',
    lush:       '#2E8B57',
    lushBright: '#00C996',
    moss:       '#7FA876',
    teal:       '#08C5C3',
    blue:       '#5DA9FF',
    ember:      '#FF7A00',
    danger:     '#E15B64',
};

/** @type {import('tailwindcss').Config} */
module.exports = {
    content: [
        "./index.html",
        "./src/**/*.{vue,js,ts,jsx,tsx}",
    ],
    theme: {
        extend: {
            colors: {
                meadow,
                ss: {
                    bg:          meadow.bg,
                    surface:     meadow.canvas,
                    surface1:    meadow.panel,
                    surface2:    meadow.panel2,
                    surface3:    meadow.panel3,
                    hairline:    meadow.line,
                    border:      meadow.line,
                    green:       meadow.lush,
                    greenBright: meadow.lushBright,
                    moss:        meadow.moss,
                    teal:        meadow.teal,
                    blue:        meadow.blue,
                    text:        meadow.text,
                    text2:       meadow.text2,
                    text3:       meadow.text3,
                },
            },
            fontFamily: {
                sans: ['"SF Pro Text"', '"SF Pro Display"', '-apple-system', 'BlinkMacSystemFont', 'Inter', '"Helvetica Neue"', 'sans-serif'],
                mono: ['"Geist Mono Variable"', '"Geist Mono"', 'ui-monospace', 'SFMono-Regular', 'Menlo', 'Monaco', 'Consolas', '"Liberation Mono"', '"Courier New"', 'monospace'],
            },
            borderRadius: {
                ss: '2px',
            },
        },
    },
    plugins: [],
}
