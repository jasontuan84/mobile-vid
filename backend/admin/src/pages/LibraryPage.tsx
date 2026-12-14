import {
  AppstoreOutlined,
  CloudUploadOutlined,
  DeleteOutlined,
  EyeInvisibleOutlined,
  SearchOutlined,
  SendOutlined,
  TagsOutlined,
  UnorderedListOutlined,
} from '@ant-design/icons';
import type { AdminMedia, MediaKind, MediaSort, MediaStatus } from '@mobilevid/shared';
import { useInfiniteQuery, useQueryClient } from '@tanstack/react-query';
import {
  Affix,
  App,
  Badge,
  Button,
  Card,
  Empty,
  Flex,
  Input,
  Modal,
  Popconfirm,
  Segmented,
  Select,
  Space,
  Spin,
  Table,
  Tag,
  Typography,
  theme,
} from 'antd';
import { useDeferredValue, useEffect, useMemo, useRef, useState } from 'react';
import { useNavigate } from 'react-router';
import { api } from '../api.ts';
import { statusMeta } from '../brand.ts';
import { MediaCard } from '../components/MediaCard.tsx';
import { MediaDrawer } from '../components/MediaDrawer.tsx';
import { TagSelect } from '../components/TagSelect.tsx';
import { formatBytes, formatDate, formatDuration } from '../format.ts';

export function LibraryPage() {
  const { token } = theme.useToken();
  const { message } = App.useApp();
  const qc = useQueryClient();
  const navigate = useNavigate();
  const [q, setQ] = useState('');
  const search = useDeferredValue(q);
  const [kind, setKind] = useState<MediaKind | 'all'>('all');
  const [status, setStatus] = useState<MediaStatus | undefined>();
  const [tags, setTags] = useState<string[]>([]);
  const [sort, setSort] = useState<MediaSort>('newest');
  const [view, setView] = useState<'grid' | 'table'>(
    () => (localStorage.getItem('mv:view') as 'grid' | 'table') ?? 'grid',
  );
  const [selected, setSelected] = useState<string[]>([]);
  const [open, setOpen] = useState<string | null>(null);
  const [tagging, setTagging] = useState<string[] | null>(null);

  useEffect(() => localStorage.setItem('mv:view', view), [view]);

  const filters = { q: search, kind: kind === 'all' ? undefined : kind, status, tags, sort };
  const list = useInfiniteQuery({
    queryKey: ['library', filters],
    queryFn: ({ pageParam }) => api.media({ ...filters, cursor: pageParam, limit: 40 }),
    initialPageParam: undefined as string | undefined,
    getNextPageParam: (last) => last.nextCursor ?? undefined,
    // While anything is being processed, refresh to show it ready.
    refetchInterval: (query) =>
      query.state.data?.pages.some((p) => p.items.some((i) => i.status === 'processing'))
        ? 3000
        : false,
  });
  const items = useMemo(() => list.data?.pages.flatMap((p) => p.items) ?? [], [list.data]);
  const total = list.data?.pages[0]?.total ?? 0;

  // Loads the next page as the end comes into view.
  const end = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const el = end.current;
    if (!el) return;
    const io = new IntersectionObserver((e) => {
      if (e[0]?.isIntersecting && list.hasNextPage && !list.isFetchingNextPage)
        list.fetchNextPage();
    });
    io.observe(el);
    return () => io.disconnect();
  }, [list]);

  const bulk = async (action: 'publish' | 'unpublish' | 'delete', done: string) => {
    await api.bulk({ action, ids: selected });
    setSelected([]);
    qc.invalidateQueries({ queryKey: ['library'] });
    message.success(done);
  };

  const toggle = (id: string, on: boolean) =>
    setSelected((s) => (on ? [...s, id] : s.filter((x) => x !== id)));

  return (
    <>
      <Flex justify="space-between" align="center" style={{ marginBottom: 16 }}>
        <div>
          <Typography.Title level={3} style={{ margin: 0 }}>
            Thư viện
          </Typography.Title>
          <Typography.Text type="secondary">{total} item</Typography.Text>
        </div>
        <Button type="primary" icon={<CloudUploadOutlined />} onClick={() => navigate('/upload')}>
          Tải lên
        </Button>
      </Flex>

      <Card size="small" style={{ marginBottom: 16 }}>
        <Flex wrap gap={8} align="center">
          <Input
            allowClear
            prefix={<SearchOutlined />}
            placeholder="Tìm theo tên, tag (không cần dấu)"
            value={q}
            onChange={(e) => setQ(e.target.value)}
            style={{ width: 280 }}
          />
          <Segmented
            value={kind}
            onChange={(v) => setKind(v as MediaKind | 'all')}
            options={[
              { value: 'all', label: 'Tất cả' },
              { value: 'video', label: 'Video' },
              { value: 'audio', label: 'Âm thanh' },
            ]}
          />
          <div style={{ width: 220 }}>
            <TagSelect
              mode="multiple"
              bySlug
              value={tags}
              onChange={setTags}
              placeholder="Lọc theo tag"
            />
          </div>
          <Select
            allowClear
            placeholder="Trạng thái"
            value={status}
            onChange={setStatus}
            style={{ width: 140 }}
            options={Object.entries(statusMeta).map(([value, m]) => ({ value, label: m.label }))}
          />
          <Select
            value={sort}
            onChange={setSort}
            style={{ width: 150 }}
            options={[
              { value: 'newest', label: 'Mới nhất' },
              { value: 'popular', label: 'Tải nhiều nhất' },
              { value: 'title', label: 'Theo tên' },
              { value: 'duration', label: 'Ngắn nhất' },
            ]}
          />
          <div style={{ flex: 1 }} />
          <Segmented
            value={view}
            onChange={(v) => setView(v as 'grid' | 'table')}
            options={[
              { value: 'grid', icon: <AppstoreOutlined />, title: 'Lưới' },
              { value: 'table', icon: <UnorderedListOutlined />, title: 'Bảng' },
            ]}
          />
        </Flex>
      </Card>

      {selected.length > 0 && (
        <Affix offsetTop={12}>
          <Card
            size="small"
            style={{ marginBottom: 16, borderColor: token.colorPrimary }}
            styles={{ body: { padding: '8px 12px' } }}
          >
            <Flex align="center" gap={8} wrap>
              <Typography.Text strong>{selected.length} đã chọn</Typography.Text>
              <Button type="link" size="small" onClick={() => setSelected([])}>
                Bỏ chọn
              </Button>
              <div style={{ flex: 1 }} />
              <Button icon={<TagsOutlined />} onClick={() => setTagging([])}>
                Gắn tag
              </Button>
              <Button icon={<SendOutlined />} onClick={() => bulk('publish', 'Đã publish')}>
                Publish
              </Button>
              <Button
                icon={<EyeInvisibleOutlined />}
                onClick={() => bulk('unpublish', 'Đã ẩn khỏi app')}
              >
                Ẩn
              </Button>
              <Popconfirm
                title={`Xóa vĩnh viễn ${selected.length} item?`}
                okText="Xóa"
                okButtonProps={{ danger: true }}
                cancelText="Hủy"
                onConfirm={() => bulk('delete', 'Đã xóa')}
              >
                <Button danger icon={<DeleteOutlined />}>
                  Xóa
                </Button>
              </Popconfirm>
            </Flex>
          </Card>
        </Affix>
      )}

      {list.isLoading ? (
        <Spin style={{ display: 'block', margin: 48 }} />
      ) : items.length === 0 ? (
        <Empty
          style={{ marginTop: 64 }}
          description={
            search || tags.length || status || kind !== 'all'
              ? 'Không có item nào khớp'
              : 'Thư viện còn trống'
          }
        >
          <Button type="primary" icon={<CloudUploadOutlined />} onClick={() => navigate('/upload')}>
            Tải lên file đầu tiên
          </Button>
        </Empty>
      ) : view === 'grid' ? (
        <div
          style={{
            display: 'grid',
            gridTemplateColumns: 'repeat(auto-fill, minmax(220px, 1fr))',
            gap: 16,
          }}
        >
          {items.map((i) => (
            <MediaCard
              key={i.id}
              item={i}
              selected={selected.includes(i.id)}
              onSelect={(on) => toggle(i.id, on)}
              onOpen={() => setOpen(i.id)}
            />
          ))}
        </div>
      ) : (
        <MediaTable items={items} selected={selected} onSelect={setSelected} onOpen={setOpen} />
      )}
      <div ref={end} style={{ height: 1 }} />
      {list.isFetchingNextPage && <Spin style={{ display: 'block', margin: 24 }} />}

      <MediaDrawer id={open} onClose={() => setOpen(null)} />

      <Modal
        open={tagging != null}
        title={`Gắn tag cho ${selected.length} item`}
        okText="Gắn tag"
        cancelText="Hủy"
        okButtonProps={{ disabled: !tagging?.length }}
        onCancel={() => setTagging(null)}
        onOk={async () => {
          await api.bulk({ action: 'addTags', ids: selected, tags: tagging ?? [] });
          setTagging(null);
          setSelected([]);
          qc.invalidateQueries({ queryKey: ['library'] });
          qc.invalidateQueries({ queryKey: ['tags'] });
          message.success('Đã gắn tag');
        }}
        destroyOnHidden
      >
        <TagSelect value={tagging ?? []} onChange={setTagging} />
      </Modal>
    </>
  );
}

function MediaTable({
  items,
  selected,
  onSelect,
  onOpen,
}: {
  items: AdminMedia[];
  selected: string[];
  onSelect: (ids: string[]) => void;
  onOpen: (id: string) => void;
}) {
  return (
    <Table<AdminMedia>
      rowKey="id"
      dataSource={items}
      pagination={false}
      size="middle"
      rowSelection={{ selectedRowKeys: selected, onChange: (k) => onSelect(k as string[]) }}
      onRow={(r) => ({ onClick: () => onOpen(r.id), style: { cursor: 'pointer' } })}
      columns={[
        {
          title: '',
          width: 96,
          render: (_, r) =>
            r.coverSmallUrl ? (
              <img
                src={r.coverSmallUrl}
                alt=""
                style={{ width: 80, aspectRatio: '16/9', objectFit: 'cover', borderRadius: 6 }}
              />
            ) : (
              <Tag>{r.kind === 'audio' ? 'Âm thanh' : 'Video'}</Tag>
            ),
        },
        {
          title: 'Tiêu đề',
          render: (_, r) => (
            <Space orientation="vertical" size={0}>
              <Typography.Text strong>{r.title}</Typography.Text>
              <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                {r.originalName}
              </Typography.Text>
            </Space>
          ),
        },
        {
          title: 'Tags',
          render: (_, r) =>
            r.tags.map((t) => (
              <Tag key={t.id} color={t.color ?? undefined}>
                {t.name}
              </Tag>
            )),
        },
        {
          title: 'Trạng thái',
          width: 130,
          render: (_, r) => (
            <Badge status={statusMeta[r.status].color} text={statusMeta[r.status].label} />
          ),
        },
        { title: 'Thời lượng', width: 100, render: (_, r) => formatDuration(r.durationMs) },
        { title: 'Dung lượng', width: 100, render: (_, r) => formatBytes(r.size) },
        { title: 'Lượt tải', width: 90, dataIndex: 'downloads', align: 'right' },
        { title: 'Tải lên', width: 170, render: (_, r) => formatDate(r.createdAt) },
      ]}
    />
  );
}
