import type { MediaInfo, MediaKind } from '@mobilevid/shared';
import { config } from '../config.ts';
import { run, safeMediaInput } from './run.ts';

export type Probe = MediaInfo & { kind: MediaKind | null };

type Stream = {
  codec_type?: string;
  codec_name?: string;
  width?: number;
  height?: number;
  avg_frame_rate?: string;
  r_frame_rate?: string;
  sample_rate?: string;
  channels?: number;
  disposition?: { attached_pic?: number };
  tags?: { rotate?: string };
  side_data_list?: { rotation?: number }[];
};

type ProbeJson = {
  streams?: Stream[];
  format?: { duration?: string; bit_rate?: string };
};

/** What FFprobe says of the file at [path]. */
export async function probe(path: string): Promise<Probe> {
  const out = await run(config.ffprobe, [
    '-v',
    'error',
    '-print_format',
    'json',
    '-show_format',
    '-show_streams',
    ...safeMediaInput,
    path,
  ]);
  return parseProbe(JSON.parse(out.toString('utf8')) as ProbeJson);
}

const int = (v: string | number | undefined) => {
  const n = typeof v === 'number' ? v : Number.parseFloat(v ?? '');
  return Number.isFinite(n) ? Math.round(n) : null;
};

function rate(r: string | undefined): number | null {
  if (!r) return null;
  const [a, b] = r.split('/').map(Number);
  if (!a || !b) return null;
  return Math.round((a / b) * 100) / 100;
}

function rotation(s: Stream): number {
  const fromTag = Number(s.tags?.rotate);
  if (Number.isFinite(fromTag) && s.tags?.rotate) return fromTag;
  return s.side_data_list?.find((d) => d.rotation != null)?.rotation ?? 0;
}

/**
 * Reads FFprobe's JSON. A video stream that is cover art (an attached
 * picture in a song) does not make the file a video.
 */
export function parseProbe(json: ProbeJson): Probe {
  const streams = json.streams ?? [];
  const video = streams.find((s) => s.codec_type === 'video' && !s.disposition?.attached_pic);
  const audio = streams.find((s) => s.codec_type === 'audio');
  const durationS = Number.parseFloat(json.format?.duration ?? '');
  let width = video?.width ?? null;
  let height = video?.height ?? null;
  if (video && Math.abs(rotation(video)) % 180 === 90) [width, height] = [height, width];
  return {
    kind: video ? 'video' : audio ? 'audio' : null,
    durationMs: Number.isFinite(durationS) ? Math.round(durationS * 1000) : null,
    width,
    height,
    fps: video ? (rate(video.avg_frame_rate) ?? rate(video.r_frame_rate)) : null,
    videoCodec: video?.codec_name ?? null,
    audioCodec: audio?.codec_name ?? null,
    bitrate: int(json.format?.bit_rate),
    sampleRate: int(audio?.sample_rate),
    channels: audio?.channels ?? null,
  };
}
