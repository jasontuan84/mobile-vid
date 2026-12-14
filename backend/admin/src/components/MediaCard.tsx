import { CustomerServiceOutlined, PlayCircleFilled } from '@ant-design/icons';
import type { AdminMedia } from '@mobilevid/shared';
import { Badge, Card, Checkbox, Tag, Typography, theme } from 'antd';
import { statusMeta } from '../brand.ts';
import { formatDuration } from '../format.ts';
import { Waveform } from './Waveform.tsx';

export function MediaCard({
  item,
  selected,
  onSelect,
  onOpen,
}: {
  item: AdminMedia;
  selected: boolean;
  onSelect: (on: boolean) => void;
  onOpen: () => void;
}) {
  const { token } = theme.useToken();
  const status = statusMeta[item.status];
  return (
    <Card
      hoverable
      onClick={onOpen}
      styles={{ body: { padding: 12 } }}
      style={{
        outline: selected ? `2px solid ${token.colorPrimary}` : undefined,
        overflow: 'hidden',
      }}
      cover={
        <div
          style={{
            position: 'relative',
            aspectRatio: '16 / 9',
            background: token.colorFillSecondary,
            display: 'grid',
            placeItems: 'center',
            overflow: 'hidden',
          }}
        >
          {item.coverSmallUrl ? (
            <img
              src={item.coverSmallUrl}
              alt=""
              loading="lazy"
              style={{ width: '100%', height: '100%', objectFit: 'cover' }}
            />
          ) : item.kind === 'audio' && item.waveform ? (
            <Waveform peaks={item.waveform} height={56} />
          ) : (
            <CustomerServiceOutlined style={{ fontSize: 32, opacity: 0.4 }} />
          )}
          {/* biome-ignore lint/a11y/noStaticElementInteractions: the checkbox inside is the control */}
          {/* biome-ignore lint/a11y/useKeyWithClickEvents: the checkbox inside is the control */}
          <div
            onClick={(e) => e.stopPropagation()}
            style={{ position: 'absolute', top: 8, left: 8 }}
          >
            <Checkbox checked={selected} onChange={(e) => onSelect(e.target.checked)} />
          </div>
          <div style={{ position: 'absolute', top: 8, right: 8 }}>
            {item.kind === 'video' ? (
              <PlayCircleFilled style={{ color: '#fff', fontSize: 18, opacity: 0.85 }} />
            ) : (
              <CustomerServiceOutlined style={{ color: token.colorText, fontSize: 16 }} />
            )}
          </div>
          {item.durationMs != null && (
            <span
              style={{
                position: 'absolute',
                right: 8,
                bottom: 8,
                background: 'rgba(0,0,0,.65)',
                color: '#fff',
                fontSize: 11,
                padding: '1px 6px',
                borderRadius: 4,
                fontVariantNumeric: 'tabular-nums',
              }}
            >
              {formatDuration(item.durationMs)}
            </span>
          )}
        </div>
      }
    >
      <Typography.Text strong ellipsis style={{ display: 'block' }}>
        {item.title}
      </Typography.Text>
      <div style={{ display: 'flex', alignItems: 'center', gap: 6, marginTop: 6, minHeight: 22 }}>
        <Badge status={status.color} text={<span style={{ fontSize: 12 }}>{status.label}</span>} />
        <div style={{ flex: 1, overflow: 'hidden', whiteSpace: 'nowrap', textAlign: 'right' }}>
          {item.tags.slice(0, 2).map((t) => (
            <Tag
              key={t.id}
              color={t.color ?? undefined}
              style={{ marginInlineEnd: 0, marginLeft: 4 }}
            >
              {t.name}
            </Tag>
          ))}
          {item.tags.length > 2 && <Tag style={{ marginLeft: 4 }}>+{item.tags.length - 2}</Tag>}
        </div>
      </div>
    </Card>
  );
}
