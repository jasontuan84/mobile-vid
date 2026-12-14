import { theme } from 'antd';

/** Bars of a sound's peaks, 0-255 each. */
export function Waveform({ peaks, height = 64 }: { peaks: number[]; height?: number }) {
  const { token } = theme.useToken();
  const w = 2;
  const gap = 1;
  return (
    <svg
      viewBox={`0 0 ${peaks.length * (w + gap)} 100`}
      preserveAspectRatio="none"
      style={{ width: '90%', height }}
      aria-hidden
    >
      {peaks.map((p, i) => {
        const h = Math.max(3, (p / 255) * 100);
        return (
          <rect
            // biome-ignore lint/suspicious/noArrayIndexKey: bars never move
            key={i}
            x={i * (w + gap)}
            y={(100 - h) / 2}
            width={w}
            height={h}
            rx={1}
            fill={token.colorPrimary}
            opacity={0.75}
          />
        );
      })}
    </svg>
  );
}
