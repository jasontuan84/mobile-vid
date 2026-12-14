import {
  CheckOutlined,
  DeleteOutlined,
  EyeInvisibleOutlined,
  ReloadOutlined,
  SendOutlined,
  UploadOutlined,
} from '@ant-design/icons';
import type { AdminMedia, MediaUpdate } from '@mobilevid/shared';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import {
  Alert,
  App,
  Badge,
  Button,
  Descriptions,
  Drawer,
  Flex,
  Form,
  Input,
  Popconfirm,
  Skeleton,
  Space,
  Typography,
  theme,
  Upload,
} from 'antd';
import { useEffect } from 'react';
import { api } from '../api.ts';
import { statusMeta } from '../brand.ts';
import { formatBytes, formatDate, formatDuration } from '../format.ts';
import { TagSelect } from './TagSelect.tsx';
import { Waveform } from './Waveform.tsx';

type FormValues = { title: string; description: string; tags: string[] };

/** Everything about one item: preview, details, tags, cover and status. */
export function MediaDrawer({ id, onClose }: { id: string | null; onClose: () => void }) {
  const qc = useQueryClient();
  const { message } = App.useApp();
  const [form] = Form.useForm<FormValues>();
  const item = useQuery({
    queryKey: ['media', id],
    queryFn: () => api.item(id as string),
    enabled: id != null,
    // Keep asking while FFmpeg works on it.
    refetchInterval: (q) => (q.state.data?.status === 'processing' ? 1500 : false),
  });
  const data = item.data;

  useEffect(() => {
    if (data) {
      form.setFieldsValue({
        title: data.title,
        description: data.description,
        tags: data.tags.map((t) => t.name),
      });
    }
  }, [data, form]);

  const fresh = (m: AdminMedia) => {
    qc.setQueryData(['media', m.id], m);
    qc.invalidateQueries({ queryKey: ['library'] });
    qc.invalidateQueries({ queryKey: ['tags'] });
  };

  const save = useMutation({
    mutationFn: (body: MediaUpdate) => api.update(id as string, body),
    onSuccess: (m, body) => {
      fresh(m);
      message.success(
        body.status === 'published'
          ? 'Đã publish, app đã thấy item này'
          : body.status === 'draft'
            ? 'Đã ẩn khỏi app'
            : 'Đã lưu',
      );
    },
    onError: (e) => message.error(e.message),
  });
  const cover = useMutation({
    mutationFn: (frameId: number) => api.coverFromFrame(id as string, frameId),
    onSuccess: fresh,
    onError: (e) => message.error(e.message),
  });
  const coverFile = useMutation({
    mutationFn: (file: File) => api.coverFromFile(id as string, file),
    onSuccess: (m) => {
      fresh(m);
      message.success('Đã đổi cover');
    },
    onError: (e) => message.error(e.message),
  });

  const submit = async (status?: 'draft' | 'published') => {
    const v = await form.validateFields();
    save.mutate({ ...v, status });
  };

  const ready = data && (data.status === 'draft' || data.status === 'published');

  return (
    <Drawer
      open={id != null}
      onClose={onClose}
      size={720}
      destroyOnHidden
      title={
        data ? (
          <Space>
            <Typography.Text ellipsis style={{ maxWidth: 420 }}>
              {data.title}
            </Typography.Text>
            <Badge status={statusMeta[data.status].color} text={statusMeta[data.status].label} />
          </Space>
        ) : (
          'Đang tải…'
        )
      }
      extra={
        data && (
          <Popconfirm
            title="Xóa item này?"
            description="File và cover sẽ bị xóa vĩnh viễn."
            okText="Xóa"
            okButtonProps={{ danger: true }}
            cancelText="Hủy"
            onConfirm={async () => {
              await api.remove(data.id);
              qc.invalidateQueries({ queryKey: ['library'] });
              message.success('Đã xóa');
              onClose();
            }}
          >
            <Button danger type="text" icon={<DeleteOutlined />}>
              Xóa
            </Button>
          </Popconfirm>
        )
      }
      footer={
        ready && (
          <Flex justify="flex-end" gap={8}>
            <Button onClick={() => submit()} loading={save.isPending && !save.variables?.status}>
              Lưu
            </Button>
            {data.status === 'published' ? (
              <Button icon={<EyeInvisibleOutlined />} onClick={() => submit('draft')}>
                Ẩn khỏi app
              </Button>
            ) : (
              <Button type="primary" icon={<SendOutlined />} onClick={() => submit('published')}>
                Lưu và publish
              </Button>
            )}
          </Flex>
        )
      }
    >
      {!data ? (
        <Skeleton active />
      ) : (
        <Flex vertical gap={20}>
          <Preview item={data} />
          {data.status === 'processing' && (
            <Alert
              type="info"
              showIcon
              title="Đang đọc thông tin và tạo khung hình…"
              description="Thường chỉ mất vài giây. Bạn có thể đóng và quay lại sau."
            />
          )}
          {data.status === 'failed' && (
            <Alert
              type="error"
              showIcon
              title="Không xử lý được file này"
              description={data.error}
              action={
                <Button
                  size="small"
                  icon={<ReloadOutlined />}
                  onClick={async () => fresh(await api.reprocess(data.id))}
                >
                  Thử lại
                </Button>
              }
            />
          )}

          <Form form={form} layout="vertical" disabled={!ready} requiredMark={false}>
            <Form.Item
              name="title"
              label="Tiêu đề"
              rules={[{ required: true, message: 'Nhập tiêu đề' }]}
            >
              <Input maxLength={200} />
            </Form.Item>
            <Form.Item name="tags" label="Tags">
              <TagSelect />
            </Form.Item>
            <Form.Item name="description" label="Mô tả">
              <Input.TextArea autoSize={{ minRows: 2, maxRows: 6 }} maxLength={5000} />
            </Form.Item>
          </Form>

          {ready && (
            <CoverPicker
              item={data}
              busy={cover.isPending || coverFile.isPending}
              onPick={(f) => cover.mutate(f)}
              onUpload={(f) => coverFile.mutate(f)}
            />
          )}

          <Descriptions
            title="Thông tin file"
            size="small"
            column={2}
            bordered
            items={[
              { label: 'Tên gốc', children: data.originalName, span: 2 },
              { label: 'Thời lượng', children: formatDuration(data.durationMs) },
              { label: 'Dung lượng', children: formatBytes(data.size) },
              ...(data.kind === 'video'
                ? [
                    { label: 'Độ phân giải', children: `${data.width}×${data.height}` },
                    { label: 'FPS', children: data.fps },
                    { label: 'Codec hình', children: data.videoCodec },
                  ]
                : []),
              { label: 'Codec tiếng', children: data.audioCodec ?? 'Không có tiếng' },
              {
                label: 'Âm thanh',
                children: data.sampleRate
                  ? `${data.sampleRate / 1000} kHz · ${data.channels} kênh`
                  : '',
              },
              {
                label: 'Bitrate',
                children: data.bitrate ? `${Math.round(data.bitrate / 1000)} kbps` : '',
              },
              { label: 'Lượt tải', children: data.downloads },
              { label: 'Tải lên', children: formatDate(data.createdAt) },
              { label: 'Publish', children: formatDate(data.publishedAt) || 'Chưa' },
            ]}
          />
        </Flex>
      )}
    </Drawer>
  );
}

function Preview({ item }: { item: AdminMedia }) {
  const { token } = theme.useToken();
  if (item.status === 'processing') {
    return <Skeleton.Node active style={{ width: '100%', height: 280 }} />;
  }
  if (item.kind === 'audio') {
    return (
      <div
        style={{
          background: token.colorFillTertiary,
          borderRadius: token.borderRadiusLG,
          padding: 16,
          display: 'grid',
          placeItems: 'center',
          gap: 12,
        }}
      >
        {item.waveform && <Waveform peaks={item.waveform} height={72} />}
        {/* biome-ignore lint/a11y/useMediaCaption: user-uploaded sounds have no captions */}
        <audio src={item.previewUrl} controls preload="metadata" style={{ width: '100%' }} />
      </div>
    );
  }
  return (
    // biome-ignore lint/a11y/useMediaCaption: user-uploaded videos have no captions
    <video
      key={item.coverUrl}
      src={item.previewUrl}
      poster={item.coverUrl ?? undefined}
      controls
      preload="metadata"
      style={{
        width: '100%',
        maxHeight: 360,
        background: '#000',
        borderRadius: token.borderRadiusLG,
      }}
    />
  );
}

function CoverPicker({
  item,
  busy,
  onPick,
  onUpload,
}: {
  item: AdminMedia;
  busy: boolean;
  onPick: (frameId: number) => void;
  onUpload: (file: File) => void;
}) {
  const { token } = theme.useToken();
  return (
    <div>
      <Flex justify="space-between" align="center" style={{ marginBottom: 8 }}>
        <Typography.Text strong>Cover</Typography.Text>
        <Upload
          accept="image/*"
          showUploadList={false}
          beforeUpload={(f) => {
            onUpload(f);
            return false;
          }}
        >
          <Button size="small" icon={<UploadOutlined />} loading={busy}>
            Tải ảnh lên
          </Button>
        </Upload>
      </Flex>
      {item.kind === 'video' && item.frames.length > 0 ? (
        <>
          <Typography.Text type="secondary" style={{ fontSize: 12 }}>
            Chọn một khung hình làm cover
          </Typography.Text>
          <div
            style={{
              display: 'grid',
              gridTemplateColumns: 'repeat(4, 1fr)',
              gap: 8,
              marginTop: 8,
            }}
          >
            {item.frames.map((f) => {
              const on = f.id === item.coverFrameId;
              return (
                <button
                  type="button"
                  key={f.id}
                  disabled={busy}
                  onClick={() => onPick(f.id)}
                  title={formatDuration(f.atMs)}
                  style={{
                    position: 'relative',
                    padding: 0,
                    border: `2px solid ${on ? token.colorPrimary : 'transparent'}`,
                    borderRadius: 8,
                    overflow: 'hidden',
                    cursor: 'pointer',
                    aspectRatio: '16 / 9',
                    background: token.colorFillSecondary,
                  }}
                >
                  <img
                    src={f.url}
                    alt=""
                    loading="lazy"
                    style={{ width: '100%', height: '100%', objectFit: 'cover', display: 'block' }}
                  />
                  <span
                    style={{
                      position: 'absolute',
                      left: 4,
                      bottom: 4,
                      background: 'rgba(0,0,0,.6)',
                      color: '#fff',
                      fontSize: 10,
                      padding: '0 4px',
                      borderRadius: 3,
                    }}
                  >
                    {formatDuration(f.atMs)}
                  </span>
                  {on && (
                    <CheckOutlined
                      style={{
                        position: 'absolute',
                        top: 4,
                        right: 4,
                        background: token.colorPrimary,
                        color: '#fff',
                        borderRadius: '50%',
                        padding: 3,
                        fontSize: 10,
                      }}
                    />
                  )}
                </button>
              );
            })}
          </div>
          {item.coverFrameId == null && item.coverUrl && (
            <Typography.Text type="secondary" style={{ fontSize: 12 }}>
              Đang dùng ảnh tải lên.
            </Typography.Text>
          )}
        </>
      ) : item.coverSmallUrl ? (
        <img
          src={item.coverSmallUrl}
          alt=""
          style={{ width: 200, borderRadius: 8, display: 'block' }}
        />
      ) : (
        <Typography.Text type="secondary" style={{ fontSize: 12 }}>
          Chưa có cover. App sẽ hiện waveform của âm thanh.
        </Typography.Text>
      )}
    </div>
  );
}
