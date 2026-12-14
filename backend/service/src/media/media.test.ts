import { foldText, slugify } from '@mobilevid/shared';
import { describe, expect, it } from 'vitest';
import { decodeCursor, encodeCursor } from './catalog.ts';
import { evenTimes, peaks } from './ffmpeg.ts';
import { parseProbe } from './probe.ts';

describe('parseProbe', () => {
  it('reads a phone video, turning its size by the rotation', () => {
    const p = parseProbe({
      format: { duration: '12.345', bit_rate: '8000000' },
      streams: [
        {
          codec_type: 'video',
          codec_name: 'h264',
          width: 1920,
          height: 1080,
          avg_frame_rate: '30000/1001',
          side_data_list: [{ rotation: -90 }],
        },
        { codec_type: 'audio', codec_name: 'aac', sample_rate: '48000', channels: 2 },
      ],
    });
    expect(p).toMatchObject({
      kind: 'video',
      durationMs: 12345,
      width: 1080,
      height: 1920,
      fps: 29.97,
      videoCodec: 'h264',
      audioCodec: 'aac',
      sampleRate: 48000,
      channels: 2,
      bitrate: 8000000,
    });
  });

  it('a song with cover art is audio', () => {
    const p = parseProbe({
      format: { duration: '200' },
      streams: [
        { codec_type: 'audio', codec_name: 'mp3' },
        { codec_type: 'video', codec_name: 'mjpeg', disposition: { attached_pic: 1 } },
      ],
    });
    expect(p.kind).toBe('audio');
    expect(p.width).toBeNull();
  });

  it('nothing playable has no kind', () => {
    expect(parseProbe({ streams: [] }).kind).toBeNull();
  });
});

describe('frames and peaks', () => {
  it('spreads frames evenly, at most one a second', () => {
    expect(evenTimes(10_000, 4)).toEqual([1250, 3750, 6250, 8750]);
    expect(evenTimes(2_500, 12)).toHaveLength(3);
  });

  it('takes the loudest sample of each span', () => {
    expect(peaks(new Int16Array([0, 100, -32768, 5, 16384, 0]), 3)).toEqual([1, 255, 128]);
  });
});

describe('search text', () => {
  it('folds Vietnamese for search and slugs', () => {
    expect(foldText('  Lạc Nhau Có Phải  Muôn Đời ')).toBe('lac nhau co phai muon doi');
    expect(slugify('Nhạc nền / Chill!')).toBe('nhac-nen-chill');
  });

  it('round-trips the page cursor', () => {
    expect(decodeCursor(encodeCursor(60))).toBe(60);
    expect(decodeCursor('garbage')).toBe(0);
    expect(decodeCursor(undefined)).toBe(0);
  });
});

describe('storage paths', async () => {
  const { abs, removeItem } = await import('../storage.ts');

  it('refuses paths that leave the media folder', () => {
    expect(() => abs('../secrets')).toThrow();
    expect(() => abs('/etc/passwd')).toThrow();
    expect(() => abs('')).toThrow();
    expect(abs('abc/original.mp4')).toMatch(/media\/abc\/original\.mp4$/);
  });

  it('refuses ids that are not plain names', async () => {
    await expect(removeItem('..')).rejects.toThrow();
    await expect(removeItem('a/../../b')).rejects.toThrow();
  });
});

describe('sign-in keys', async () => {
  const { addressKey } = await import('../auth.ts');

  it('groups IPv6 by its /64 and leaves IPv4 alone', () => {
    expect(addressKey('203.0.113.9')).toBe('203.0.113.9');
    expect(addressKey('::ffff:203.0.113.9')).toBe('203.0.113.9');
    expect(addressKey('2001:db8:1:2:aaaa::1')).toBe('2001:db8:1:2::/64');
    expect(addressKey('2001:db8:1:2:ffff:ffff:ffff:ffff')).toBe('2001:db8:1:2::/64');
    expect(addressKey('2001:db8::1')).toBe('2001:db8:0:0::/64');
  });
});
